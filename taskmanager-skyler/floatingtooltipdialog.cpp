/*
    SPDX-FileCopyrightText: 2013 Sebastian Kügler <sebas@kde.org>
    SPDX-FileCopyrightText: 2024-2026 Jeysef <josimich7@gmail.com>
    SPDX-FileCopyrightText: 2026 SkyShadowHero <a1233456333@163.com>
    SPDX-License-Identifier: GPL-3.0-only

    Based on libplasma's ToolTipDialog (GPL-2.0-or-later) and the copy in
    KDE-Windows-Modern (GPL-3.0). See ATTRIBUTION.md.
*/

#include "floatingtooltipdialog.h"

#include <QDebug>
#include <QFile>
#include <QPlatformSurfaceEvent>
#include <QPropertyAnimation>
#include <QQmlComponent>
#include <QQmlEngine>
#include <QQuickItem>

#include <KWindowSystem>
#include <PlasmaQuick/PlasmaShellWaylandIntegration>

FloatingToolTipDialog::FloatingToolTipDialog()
    : PopupPlasmaWindow(QStringLiteral("widgets/tooltip"))
    , m_hideTimeout(-1)
    , m_interactive(false)
    , m_owner(nullptr)
{
    Qt::WindowFlags flags = Qt::WindowDoesNotAcceptFocus | Qt::WindowStaysOnTopHint;
    if (KWindowSystem::isPlatformX11()) {
        flags |= Qt::ToolTip | Qt::BypassWindowManagerHint;
    } else {
        flags |= Qt::FramelessWindowHint;
        // On Wayland the Qt flags above mean nothing to KWin: without a
        // plasma-shell role the tooltip is a normal toplevel, gets activated
        // when shown, and takes the keyboard from the window the user is
        // typing in (#14). Same as libplasma's ToolTipDialog.
        PlasmaShellWaylandIntegration::get(this)->setRole(QtWayland::org_kde_plasma_surface::role_tooltip);
        PlasmaShellWaylandIntegration::get(this)->setTakesFocus(false);
    }
    setFlags(flags);

    // The popup width follows the card width, which differs per window. Animate
    // it so both vertical edges travel to the new edges instead of jumping.
    m_widthAnimation = new QPropertyAnimation(this, "width", this);
    m_widthAnimation->setDuration(200);
    m_widthAnimation->setEasingCurve(QEasingCurve::OutCubic);

    m_heightAnimation = new QPropertyAnimation(this, "height", this);
    m_heightAnimation->setDuration(200);
    m_heightAnimation->setEasingCurve(QEasingCurve::OutCubic);

    m_hideTimer.setSingleShot(true);
    connect(&m_hideTimer, &QTimer::timeout, this, [this]() {
        setVisible(false);
    });

    connect(this, &PlasmaQuick::PlasmaWindow::mainItemChanged, this, [this]() {
        if (m_lastMainItem) {
            disconnect(m_lastMainItem, &QQuickItem::implicitWidthChanged, this, &FloatingToolTipDialog::updateSize);
            disconnect(m_lastMainItem, &QQuickItem::implicitHeightChanged, this, &FloatingToolTipDialog::updateSize);
        }
        m_lastMainItem = mainItem();

        if (!m_lastMainItem) {
            return;
        }
        connect(m_lastMainItem, &QQuickItem::implicitWidthChanged, this, &FloatingToolTipDialog::updateSize);
        connect(m_lastMainItem, &QQuickItem::implicitHeightChanged, this, &FloatingToolTipDialog::updateSize);
        updateSize();
    });
}

FloatingToolTipDialog::~FloatingToolTipDialog() = default;

void FloatingToolTipDialog::updateSize()
{
    QScreen *s = screen();
    if (!s) {
        return;
    }
    // mainItem() is null until the tooltip QML has finished loading.
    QQuickItem *item = mainItem();
    if (!item) {
        return;
    }
    QSize popupSize = QSize(item->implicitWidth(), item->implicitHeight());
    popupSize = popupSize.grownBy(padding());
    popupSize = popupSize.boundedTo(s->geometry().size());
    if (popupSize.isEmpty()) {
        return;
    }

    const int targetWidth = popupSize.width();
    const int targetHeight = popupSize.height();

    // Animate whenever the popup is already on screen, not just on a
    // task-to-task switch: a group tooltip also changes size while it stays
    // open when a window joins or leaves the app, and its edges should travel
    // the same way instead of snapping.
    if (isVisible() && width() > 0 && height() > 0
            && (qAbs(width() - targetWidth) > 1 || qAbs(height() - targetHeight) > 1)) {
        // Both edges and the height travel together between two previews.
        m_widthAnimation->stop();
        m_widthAnimation->setDuration(m_resizeDuration);
        m_widthAnimation->setStartValue(width());
        m_widthAnimation->setEndValue(targetWidth);
        m_widthAnimation->start();

        m_heightAnimation->stop();
        m_heightAnimation->setDuration(m_resizeDuration);
        m_heightAnimation->setStartValue(height());
        m_heightAnimation->setEndValue(targetHeight);
        m_heightAnimation->start();
    } else {
        // First appearance / no animation: stop anything still running and
        // apply the target size immediately.
        m_widthAnimation->stop();
        m_heightAnimation->stop();
        if (width() != targetWidth || height() != targetHeight) {
            resize(targetWidth, targetHeight);
        }
    }
}

QQuickItem *FloatingToolTipDialog::loadDefaultItem(QQmlEngine *engine)
{
    // libplasma 6.8 no longer exports PlasmaQuick::SharedQmlEngine, so load
    // the stock DefaultToolTip with a plain QQmlComponent instead.
    if (!m_defaultItem && engine) {
        QQmlComponent component(engine);
        component.loadFromModule("org.kde.plasma.core", "DefaultToolTip");
        QObject *object = component.create();
        if (!object) {
            qWarning() << "FloatingToolTipDialog: could not create DefaultToolTip:" << component.errorString();
            return nullptr;
        }
        auto *item = qobject_cast<QQuickItem *>(object);
        if (!item) {
            delete object;
            return nullptr;
        }
        QQmlEngine::setObjectOwnership(item, QQmlEngine::CppOwnership);
        item->setParent(this);
        m_defaultItem = item;
    }
    return m_defaultItem.data();
}

void FloatingToolTipDialog::showEvent(QShowEvent *event)
{
    keepalive();
    PlasmaQuick::PopupPlasmaWindow::showEvent(event);
}

void FloatingToolTipDialog::hideEvent(QHideEvent *event)
{
    m_hideTimer.stop();
    PlasmaQuick::PopupPlasmaWindow::hideEvent(event);
}

bool FloatingToolTipDialog::event(QEvent *e)
{
    if (e->type() == QEvent::Enter) {
        if (m_interactive) {
            m_hideTimer.stop();
        }
    } else if (e->type() == QEvent::Leave) {
        dismiss();
    }

    return PopupPlasmaWindow::event(e);
}

QObject *FloatingToolTipDialog::owner() const
{
    return m_owner;
}

void FloatingToolTipDialog::setOwner(QObject *owner)
{
    m_owner = owner;
}

void FloatingToolTipDialog::dismiss()
{
    m_hideTimer.start(200);
}

void FloatingToolTipDialog::reposition()
{
    // queuePositionUpdate() is a protected slot of PopupPlasmaWindow; it makes
    // the next UpdateRequest recompute and re-apply the popup position.
    queuePositionUpdate();
}

void FloatingToolTipDialog::keepalive()
{
    if (m_hideTimeout > 0) {
        m_hideTimer.start(m_hideTimeout);
    } else {
        m_hideTimer.stop();
    }
}

bool FloatingToolTipDialog::interactive()
{
    return m_interactive;
}

void FloatingToolTipDialog::setInteractive(bool interactive)
{
    m_interactive = interactive;
}

void FloatingToolTipDialog::valueChanged(const QVariant &value)
{
    setPosition(value.toPoint());
}

void FloatingToolTipDialog::setHideTimeout(int timeout)
{
    m_hideTimeout = timeout;
}

int FloatingToolTipDialog::hideTimeout() const
{
    return m_hideTimeout;
}

void FloatingToolTipDialog::setAnimateResize(bool animate)
{
    m_animateResize = animate;
}

bool FloatingToolTipDialog::animateResize() const
{
    return m_animateResize;
}

void FloatingToolTipDialog::setResizeDuration(int duration)
{
    m_resizeDuration = qMax(1, duration);
}

int FloatingToolTipDialog::resizeDuration() const
{
    return m_resizeDuration;
}
