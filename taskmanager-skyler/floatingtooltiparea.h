/*
    SPDX-FileCopyrightText: 2011 Marco Martin <mart@kde.org>
    SPDX-FileCopyrightText: 2011 Artur Duque de Souza <asouza@kde.org>
    SPDX-FileCopyrightText: 2013 Sebastian Kügler <sebas@kde.org>
    SPDX-FileCopyrightText: 2024-2026 Jeysef <josimich7@gmail.com>
    SPDX-FileCopyrightText: 2026 SkyShadowHero <a1233456333@163.com>
    SPDX-License-Identifier: GPL-3.0-only

    Based on libplasma's ToolTipArea (GPL-2.0-or-later) and the copy in
    KDE-Windows-Modern (GPL-3.0). The positionAnchor property is local: it lets
    the preview popup follow an item that is animated between tasks. See
    ATTRIBUTION.md.
*/

#ifndef FLOATINGTOOLTIPAREA_H
#define FLOATINGTOOLTIPAREA_H

#include <Plasma/Plasma>

#include <QPointer>
#include <QQuickItem>
#include <QTimer>
#include <QVariant>

#include <KConfigWatcher>

class QQuickItem;
class FloatingToolTipDialog;

class FloatingToolTipArea : public QQuickItem
{
    Q_OBJECT
    QML_ELEMENT

    Q_PROPERTY(QQuickItem *mainItem READ mainItem WRITE setMainItem NOTIFY mainItemChanged)
    Q_PROPERTY(QString mainText READ mainText WRITE setMainText NOTIFY mainTextChanged)
    Q_PROPERTY(QString subText READ subText WRITE setSubText NOTIFY subTextChanged)
    Q_PROPERTY(int textFormat READ textFormat WRITE setTextFormat NOTIFY textFormatChanged)
    Q_PROPERTY(QVariant icon READ icon WRITE setIcon NOTIFY iconChanged)
    Q_PROPERTY(bool containsMouse READ containsMouse NOTIFY containsMouseChanged)
    Q_PROPERTY(Plasma::Types::Location location READ location WRITE setLocation NOTIFY locationChanged)
    Q_PROPERTY(QVariant image READ image WRITE setImage NOTIFY imageChanged)
    Q_PROPERTY(bool active MEMBER m_active WRITE setActive NOTIFY activeChanged)
    Q_PROPERTY(bool interactive MEMBER m_interactive WRITE setInteractive NOTIFY interactiveChanged)
    Q_PROPERTY(int timeout MEMBER m_timeout WRITE setTimeout)

    Q_PROPERTY(int margin READ margin WRITE setMargin NOTIFY marginChanged)
    // Kept for QML compatibility; the popup animates every size change while
    // it is visible (task switches, previews and group window count changes).
    Q_PROPERTY(bool animateResize MEMBER m_animateResize WRITE setAnimateResize)
    // Duration of that width animation, scaled by the applet's 5-speed setting.
    Q_PROPERTY(int resizeDuration MEMBER m_resizeDuration WRITE setResizeDuration)
    // Item the popup is anchored to. Defaults to this area; the task manager
    // points every task at one shared item so it can slide the popup between
    // tasks without moving the task buttons.
    Q_PROPERTY(QQuickItem *positionAnchor READ positionAnchor WRITE setPositionAnchor NOTIFY positionAnchorChanged)

public:
    explicit FloatingToolTipArea(QQuickItem *parent = nullptr);
    ~FloatingToolTipArea() override;

    QQuickItem *mainItem() const;
    void setMainItem(QQuickItem *mainItem);

    QString mainText() const;
    void setMainText(const QString &mainText);

    QString subText() const;
    void setSubText(const QString &subText);

    int textFormat() const;
    void setTextFormat(int format);

    QVariant icon() const;
    void setIcon(const QVariant &icon);

    QVariant image() const;
    void setImage(const QVariant &image);

    Plasma::Types::Location location() const;
    void setLocation(Plasma::Types::Location location);

    bool containsMouse() const;
    void setContainsMouse(bool contains);

    void setActive(bool active);
    void setInteractive(bool interactive);
    void setTimeout(int timeout);
    void setAnimateResize(bool animate);
    void setResizeDuration(int duration);

    int margin() const;
    void setMargin(int margin);

    QQuickItem *positionAnchor() const;
    void setPositionAnchor(QQuickItem *item);

public Q_SLOTS:
    void showToolTip();
    void hideToolTip();
    void hideImmediately();

protected:
    bool childMouseEventFilter(QQuickItem *item, QEvent *event) override;
    void hoverEnterEvent(QHoverEvent *event) override;
    void hoverLeaveEvent(QHoverEvent *event) override;

    FloatingToolTipDialog *tooltipDialogInstance();

Q_SIGNALS:
    void mainItemChanged();
    void mainTextChanged();
    void subTextChanged();
    void textFormatChanged();
    void iconChanged();
    void imageChanged();
    void containsMouseChanged();
    void locationChanged();
    void activeChanged();
    void interactiveChanged();
    void marginChanged();
    void positionAnchorChanged();
    void aboutToShow();
    void toolTipVisibleChanged(bool toolTipVisible);

private Q_SLOTS:
    void settingsChanged(const KConfigGroup &group, const QByteArrayList &names);
    void syncPosition();

private:
    bool isValid() const;
    void loadSettings(const KConfigGroup &cfg);

    bool m_tooltipsEnabledGlobally;
    bool m_containsMouse;
    Plasma::Types::Location m_location;
    QPointer<QQuickItem> m_mainItem;
    QTimer m_showTimer;
    QString m_mainText;
    QString m_subText;
    int m_textFormat;
    QVariant m_image;
    QVariant m_icon;
    bool m_active;
    bool m_interactive;
    int m_interval;
    int m_timeout;
    int m_margin;
    bool m_animateResize = false;
    int m_resizeDuration = 200;
    QPointer<QQuickItem> m_positionAnchor;

    bool m_usingDialog : 1;
    static FloatingToolTipDialog *s_dialog;
    static int s_dialogUsers;

    KConfigWatcher::Ptr m_plasmarcWatcher;
};

#endif
