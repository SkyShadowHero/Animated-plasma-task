/*
    SPDX-FileCopyrightText: 2013 Sebastian Kügler <sebas@kde.org>
    SPDX-FileCopyrightText: 2024-2026 Jeysef <josimich7@gmail.com>
    SPDX-FileCopyrightText: 2026 SkyShadowHero <a1233456333@163.com>
    SPDX-License-Identifier: GPL-3.0-only

    Based on libplasma's ToolTipDialog (GPL-2.0-or-later) and the copy in
    KDE-Windows-Modern (GPL-3.0). See ATTRIBUTION.md.
*/

#ifndef FLOATINGTOOLTIPDIALOG_H
#define FLOATINGTOOLTIPDIALOG_H

#include <PlasmaQuick/PopupPlasmaWindow>

#include <QPointer>
#include <QQuickWindow>
#include <QTimer>
#include <QVariant>

class QQmlEngine;
class QQuickItem;
class QPropertyAnimation;

class FloatingToolTipDialog : public PlasmaQuick::PopupPlasmaWindow
{
    Q_OBJECT

public:
    explicit FloatingToolTipDialog();
    ~FloatingToolTipDialog() override;

    // Returns the stock DefaultToolTip item, creating it on first use in the
    // given engine (the engine of the applet that requested the tooltip).
    QQuickItem *loadDefaultItem(QQmlEngine *engine);

    void dismiss();
    void keepalive();
    // Re-queues a popup position update, e.g. while the positionAnchor moves.
    void reposition();

    bool interactive();
    void setInteractive(bool interactive);

    int hideTimeout() const;
    void setHideTimeout(int timeout);

    void setAnimateResize(bool animate);
    bool animateResize() const;

    void setResizeDuration(int duration);
    int resizeDuration() const;

    QObject *owner() const;
    void setOwner(QObject *owner);

protected:
    void showEvent(QShowEvent *event) override;
    void hideEvent(QHideEvent *event) override;
    bool event(QEvent *e) override;

private Q_SLOTS:
    void valueChanged(const QVariant &value);

private:
    void updateSize();

    QPointer<QQuickItem> m_lastMainItem;
    QPointer<QQuickItem> m_defaultItem;
    QTimer m_hideTimer;
    QPropertyAnimation *m_widthAnimation = nullptr;
    QPropertyAnimation *m_heightAnimation = nullptr;
    int m_hideTimeout;
    bool m_interactive;
    bool m_animateResize = false;
    int m_resizeDuration = 200;
    QObject *m_owner;
};

#endif
