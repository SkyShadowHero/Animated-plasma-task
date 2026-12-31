/*
    SPDX-FileCopyrightText: 2013 Sebastian Kügler <sebas@kde.org>
    SPDX-FileCopyrightText: 2014 Martin Gräßlin <mgraesslin@kde.org>
    SPDX-FileCopyrightText: 2016 Kai Uwe Broulik <kde@privat.broulik.de>
    SPDX-FileCopyrightText: 2017 Roman Gilg <subdiff@gmail.com>
    SPDX-FileCopyrightText: 2020-2024 Nate Graham <nate@kde.org>
    SPDX-FileCopyrightText: 2024-2026 Jeysef <josimich7@gmail.com>
    SPDX-FileCopyrightText: 2026 SkyShadowHero <a1233456333@163.com>

    SPDX-License-Identifier: GPL-3.0-only

    Windows 11 style window preview card, ported from KDE-Windows-Modern
    (https://github.com/Jeysef/KDE-Windows-Modern, commit 36ff2b2,
    plasma/applets/org.kde.windowsmodern.icontasks/contents/ui/ToolTipInstance.qml),
    which is licensed GPL-3.0. The KDE Plasma task manager base of that file is
    LGPL-2.0-or-later. See ATTRIBUTION.md in the repository root for details.
*/

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Qt5Compat.GraphicalEffects as GE

import org.kde.plasma.plasmoid
import org.kde.plasma.components as PlasmaComponents3
import org.kde.kirigami as Kirigami
import org.kde.kwindowsystem
import org.kde.plasma.private.mpris as Mpris

Item {
    id: root

    required property var model
    required property int index
    required property /*QModelIndex*/ var submodelIndex
    required property int appPid
    required property string display
    required property bool isMinimized
    required property bool isOnAllVirtualDesktops
    required property /*list<var>*/ var virtualDesktops // Can't use list<var> because of QTBUG-127600
    required property list<string> activities
    required property rect windowGeometry

    property bool hasTrackInATitle: false
    property int orientation: ListView.Vertical

    // Windows 11 preview card: every preview shares one height and takes the
    // window's own shape, so a card is as wide as its thumbnail (up to 16:9),
    // and its content has the same padding on all four sides of the hover
    // highlight.
    readonly property int cardPadding: toolTipDelegate.cardPadding
    // Sides that touch the popup's edge: all four for a single card; in a
    // group, the first and last card's outer ends and every card's long sides.
    readonly property var groupView: root.ListView.view
    readonly property bool groupVertical: groupView ? groupView.orientation === ListView.Vertical : false
    readonly property bool groupMirrored: groupView ? groupView.effectiveLayoutDirection === Qt.RightToLeft : false
    readonly property bool isFirst: !groupView || root.index === 0
    readonly property bool isLast: !groupView || root.index === groupView.count - 1
    readonly property bool touchesLeft: !groupView || groupVertical || (groupMirrored ? isLast : isFirst)
    readonly property bool touchesRight: !groupView || groupVertical || (groupMirrored ? isFirst : isLast)
    readonly property bool touchesTop: !groupView || !groupVertical || isFirst
    readonly property bool touchesBottom: !groupView || !groupVertical || isLast
    readonly property int padLeft: cardPadding - (touchesLeft ? toolTipDelegate.frameInset : 0)
    readonly property int padRight: cardPadding - (touchesRight ? toolTipDelegate.frameInset : 0)
    readonly property int padTop: cardPadding - (touchesTop ? toolTipDelegate.frameInset : 0)
    readonly property int padBottom: cardPadding - (touchesBottom ? toolTipDelegate.frameInset : 0)

    // Prefer the live PipeWire stream size, fall back to the window geometry
    // that Task.qml passes in until the stream starts.
    readonly property real thumbnailAspect: {
        const stream = (pipeWireLoader.item as Item)?.streamSize;
        if (stream && stream.width > 0 && stream.height > 0) {
            return stream.width / stream.height;
        }
        if (windowGeometry.width > 0 && windowGeometry.height > 0) {
            return windowGeometry.width / windowGeometry.height;
        }
        return 16 / 9;
    }
    readonly property int thumbnailWidth: Math.round(Math.max(toolTipDelegate.thumbnailMinimumWidth,
        Math.min(toolTipDelegate.thumbnailMaximumWidth, toolTipDelegate.thumbnailHeight * thumbnailAspect)))

    // A player that is merely "Stopped" is the leftover Chromium keeps after
    // a tab played audio; its empty track would show an empty controls row.
    readonly property bool playerAvailable: {
        const player = toolTipDelegate.playerData;
        return player != null && player.playbackStatus !== Mpris.PlaybackStatus.Stopped;
    }

    // MPRIS playback controls overlaid on the preview like the stock Plasma
    // task manager tooltip (see PlayerControllerWin11.qml). Only one card
    // carries them: the window whose title holds the current track, or the
    // first card when no title matches.
    readonly property bool playerControlsVisible: (toolTipDelegate.parentTask?.tooltipControlsEnabled
        && root.playerAvailable
        && ((root.hasTrackInATitle && albumArtImage.available)
            || (!root.hasTrackInATitle && root.index === 0))) ?? false
    // Win11 style hover fade shared by the close button and media overlay.
    readonly property int hoverFadeDuration: 180

    implicitWidth: thumbnailWidth + padLeft + padRight
    implicitHeight: contentColumn.implicitHeight + padTop + padBottom

    ListView.onPooled: width = height = 0
    ListView.onReused: width = height = undefined

    readonly property string title: {
        let text = display;
        if (toolTipDelegate.isGroup && text === "") {
            return "";
        }

        // Normally the window title will always have " — [app name]" at the end of
        // the window-provided title. But if it doesn't, this is intentional 100%
        // of the time because the developer or user has deliberately removed that
        // part, so just display it with no more fancy processing.
        if (!text.match(/\s+(—|-|–)/)) {
            return text;
        }

        // KWin appends increasing integers in between pointy brackets to otherwise equal window titles.
        // In this case save <#number> as counter and delete it at the end of text.
        text = `${(text.match(/.*(?=\s+(—|-|–))/) || [""])[0]}${(text.match(/<\d+>/) || [""]).pop()}`;

        // In case the window title had only redundant information (i.e. appName), text is now empty.
        // Add a hyphen to indicate that and avoid empty space.
        if (text === "") {
            text = "—";
        }
        return text;
    }

    // Chromium keeps a "Stopped" MPRIS player after any tab played audio, with
    // no track title and its own logo as album art. "".includes() is true for
    // every title, so that logo covered every Chromium thumbnail. Require a
    // real track on a player that is not stopped.
    readonly property bool titleIncludesTrack: {
        const player = toolTipDelegate.playerData;
        const track = player?.track ?? "";
        return player !== null && player.playbackStatus !== Mpris.PlaybackStatus.Stopped
            && track.length > 0 && title.includes(track);
    }

    // Tile-wide hover tracker — passive (no button grabbing), so the existing
    // ToolTipWindowMouseArea clicks/hover pass through untouched. Drives the
    // close button visibility and the card highlight.
    HoverHandler { id: tileHover }

    // The preview under the pointer is lit as a whole card, title included,
    // and, as on Windows 11, right up to the popup's edge: where the card
    // meets the popup's frame, the frame's margin is lit too, with the
    // popup's own rounded corners (no ring of popup background around it).
    // Cards side by side meet edge to edge. It lives in the popup's
    // contentItem, above the frame and below the cards (the tooltip delegate
    // has z: 1), so the group's scroll view does not clip it.
    Loader {
        id: cardHighlightLoader

        sourceComponent: Rectangle {
            id: cardHighlight

            readonly property var popup: root.Window.window
            // widgets/tooltip.svg: 8 px corners and a 1 px border, kept visible.
            readonly property int frameBorder: 1
            readonly property int cornerRadius: 8 - frameBorder
            readonly property bool pressed: (hoverHandler.item as MouseArea)?.containsPress ?? false
            readonly property rect area: {
                // Recomputed whenever the card moves, scrolls or is hovered.
                const view = root.ListView.view;
                const deps = [root.x, root.y, root.width, root.height, tileHover.hovered,
                              view?.contentX, view?.contentY, popup?.width, popup?.height];
                if (!popup || !popup.contentItem) {
                    return Qt.rect(0, 0, root.width, root.height);
                }
                const p = root.mapToItem(popup.contentItem, 0, 0);
                const w = popup.width, h = popup.height;
                let l = p.x, t = p.y, r = p.x + root.width, b = p.y + root.height;
                if (l <= popup.leftPadding + 1) l = frameBorder;
                if (t <= popup.topPadding + 1) t = frameBorder;
                if (r >= w - popup.rightPadding - 1) r = w - frameBorder;
                if (b >= h - popup.bottomPadding - 1) b = h - frameBorder;
                l = Math.max(l, frameBorder); t = Math.max(t, frameBorder);
                r = Math.min(r, w - frameBorder); b = Math.min(b, h - frameBorder);
                return Qt.rect(l, t, Math.max(0, r - l), Math.max(0, b - t));
            }

            parent: popup?.contentItem ?? root
            z: 0.5
            x: area.x
            y: area.y
            width: area.width
            height: area.height
            visible: root.visible && root.width > 0
            opacity: tileHover.hovered || edgeHover.hovered ? 1 : 0
            // Windows 11's hovered card is only slightly lighter than the popup.
            color: Qt.alpha(Kirigami.Theme.textColor, pressed ? 0.03 : 0.04)

            readonly property bool atLeft: popup ? area.x <= frameBorder : false
            readonly property bool atTop: popup ? area.y <= frameBorder : false
            readonly property bool atRight: popup ? area.x + area.width >= popup.width - frameBorder : false
            readonly property bool atBottom: popup ? area.y + area.height >= popup.height - frameBorder : false
            topLeftRadius: atLeft && atTop ? cornerRadius : 0
            topRightRadius: atRight && atTop ? cornerRadius : 0
            bottomLeftRadius: atLeft && atBottom ? cornerRadius : 0
            bottomRightRadius: atRight && atBottom ? cornerRadius : 0

            // The lit frame margin counts as part of the card, as on Windows 11.
            HoverHandler { id: edgeHover }
        }
    }

    ColumnLayout {
        id: contentColumn
        anchors.fill: parent
        anchors.leftMargin: root.padLeft
        anchors.rightMargin: root.padRight
        anchors.topMargin: root.padTop
        anchors.bottomMargin: root.padBottom
        spacing: Kirigami.Units.smallSpacing

        // ── Header: title spans full width, icon/close buttons positioned inside it ──
        RowLayout {
            id: headerItem
            Layout.fillWidth: true
            Layout.maximumWidth: toolTipDelegate.tooltipInstanceMaximumWidth
            Layout.alignment: Qt.AlignVCenter
            // Windows 11 at 100%: the thumbnail starts 38 px below the popup's edge.
            Layout.bottomMargin: 2
            Layout.minimumHeight: Kirigami.Units.iconSizes.smallMedium
            spacing: Kirigami.Units.smallSpacing

            // App icon — shown in thumbnail mode
            Kirigami.Icon {
                id: appIcon
                source: toolTipDelegate.icon
                Layout.preferredWidth: Kirigami.Units.iconSizes.small
                Layout.preferredHeight: Kirigami.Units.iconSizes.small
                Layout.alignment: Qt.AlignVCenter
            }

            // Full-width text wrapper: title spans the whole available width;
            // the close button is anchored on top of it.
            Item {
                id: textWrapper
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.alignment: Qt.AlignVCenter
                implicitHeight: winTitle.implicitHeight

                // Space kept free at the right of the title for the close
                // button; animated so the title shifts over smoothly instead
                // of the button sliding in.
                property real closeButtonReserve: tileHover.hovered
                    ? closeButton.width + Kirigami.Units.smallSpacing
                    : 0
                Behavior on closeButtonReserve {
                    NumberAnimation { duration: Kirigami.Units.shortDuration; easing.type: Easing.OutQuad }
                }

                PlasmaComponents3.Label {
                    id: winTitle
                    anchors {
                        left: parent.left
                        right: parent.right
                        verticalCenter: parent.verticalCenter
                        rightMargin: textWrapper.closeButtonReserve
                    }
                    maximumLineCount: 1
                    wrapMode: Text.NoWrap
                    elide: Text.ElideRight
                    verticalAlignment: Text.AlignVCenter
                    horizontalAlignment: Text.AlignLeft
                    font.pointSize: Kirigami.Theme.defaultFont.pointSize
                    text: root.title
                    color: Kirigami.Theme.textColor
                    font.bold: {
                        if (!toolTipDelegate.isGroup || !toolTipDelegate.parentTask)
                            return false
                        const taskModel = toolTipDelegate.parentTask.model
                        if (!taskModel || !taskModel.IsActive)
                            return false
                        const activeTask = tasksModel.activeTask
                        return !!activeTask && root.index === activeTask.row
                    }
                    textFormat: Text.PlainText
                }

                // Win11 close button: always sits at its final spot and only
                // fades in place on tile hover — no sliding in from the right.
                // Background transparent by default, subtle mask on hover,
                // stronger on press.
                Item {
                    id: closeButton
                    anchors {
                        right: parent.right
                        verticalCenter: parent.verticalCenter
                    }
                    width: Kirigami.Units.iconSizes.smallMedium
                    height: Kirigami.Units.iconSizes.smallMedium
                    visible: tileHover.hovered || opacity > 0
                    opacity: tileHover.hovered ? 1 : 0
                    enabled: tileHover.hovered

                    Behavior on opacity {
                        NumberAnimation { duration: root.hoverFadeDuration; easing.type: Easing.OutCubic }
                    }

                    property bool hovered: closeMouseArea.containsMouse
                    property bool pressed: closeMouseArea.containsPress

                    MouseArea {
                        id: closeMouseArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.ArrowCursor
                        onClicked: {
                            tasks.cancelHighlightWindows();
                            tasksModel.requestClose(root.submodelIndex);
                        }
                        PlasmaComponents3.ToolTip.text: i18nc("@info:tooltip Close this window", "Close window")
                        PlasmaComponents3.ToolTip.visible: closeMouseArea.containsMouse
                        PlasmaComponents3.ToolTip.delay: Kirigami.Units.toolTipDelay
                    }

                    Rectangle {
                        anchors.fill: parent
                        radius: Kirigami.Units.smallSpacing
                        // Subtle theme-adaptive mask instead of the Windows red:
                        // white-ish on dark schemes, grey on light ones.
                        color: closeButton.pressed
                            ? Qt.alpha(Kirigami.Theme.textColor, 0.16)
                            : closeButton.hovered
                                ? Qt.alpha(Kirigami.Theme.textColor, 0.08)
                                : "transparent"
                        Behavior on color { ColorAnimation { duration: 150 } }
                    }

                    Kirigami.Icon {
                        anchors.centerIn: parent
                        width: Kirigami.Units.iconSizes.small
                        height: Kirigami.Units.iconSizes.small
                        source: "window-close"
                        color: Kirigami.Theme.textColor
                    }
                }
            }
        }

        // ── Thumbnail container ──
        Item {
            id: thumbnailSourceItem

            // Window-shaped. All previews share one height (a group's row
            // stays even); a window wider than 16:9 is letterboxed.
            Layout.preferredWidth: root.thumbnailWidth
            Layout.preferredHeight: toolTipDelegate.thumbnailHeight
            Layout.alignment: Qt.AlignHCenter

            clip: true
            visible: true

            readonly property /*undefined|WId where WId = int|string*/ var winId:
                toolTipDelegate.isWin ? toolTipDelegate.windows[root.index] : undefined

            Loader {
                id: pipeWireLoader
                anchors.fill: hoverHandler
                anchors.margins: 0

                // Do not gate on root.visible: the delegate loads as soon as
                // the task is hovered so the screencast can start during the
                // tooltip's show delay and the preview is ready when the popup
                // appears.
                active: root.width > 0 && root.height > 0
                    && Plasmoid.configuration.showToolTips
                    && !toolTipDelegate.isLauncher
                    && thumbnailSourceItem.winId !== undefined
                    && thumbnailSourceItem.winId !== ""
                    && !albumArtImage.visible
                    && root.index !== -1
                asynchronous: true
                //In a loader since we might not have PipeWire available yet (WITH_PIPEWIRE could be undefined in plasma-workspace/libtaskmanager/declarative/taskmanagerplugin.cpp)
                source: "PipeWireThumbnail.qml"
            }

            Loader {
                active: albumArtImage.visible
                    && albumArtImage.status === Image.Ready
                    && root.index !== -1
                asynchronous: true
                visible: active
                anchors.centerIn: hoverHandler

                sourceComponent: ShaderEffect {
                    id: albumArtBackground
                    readonly property Image source: albumArtImage

                    // Manual implementation of Image.PreserveAspectCrop
                    readonly property real scaleFactor: Math.max(hoverHandler.width / source.paintedWidth, hoverHandler.height / source.paintedHeight)
                    width: Math.round(source.paintedWidth * scaleFactor)
                    height: Math.round(source.paintedHeight * scaleFactor)
                    layer.enabled: true
                    opacity: 0.25
                    layer.effect: GE.FastBlur {
                        source: albumArtBackground
                        anchors.fill: source
                        radius: 30
                    }
                }
            }

            Image {
                id: albumArtImage
                // also Image.Loading to prevent loading thumbnails just because the album art takes a split second to load
                // if this is a group tooltip, we check if window title and track match, to allow distinguishing the different windows
                // if this app is a browser, we also check the title, so album art is not shown when the user is on some other tab
                // in all other cases we can safely show the album art without checking the title
                readonly property bool available: (status === Image.Ready || status === Image.Loading)
                    && (!(toolTipDelegate.isGroup || backend.applicationCategories(launcherUrl).includes("WebBrowser")) || root.titleIncludesTrack)

                anchors.fill: hoverHandler
                // Indent by one pixel to make sure we never cover up the entire highlight
                anchors.margins: 1
                sourceSize: Qt.size(parent.width, parent.height)

                asynchronous: true
                retainWhileLoading: true
                source: toolTipDelegate.playerData?.artUrl ?? ""
                fillMode: Image.PreserveAspectFit
                visible: available
            }

            // hoverHandler has to be unloaded after the instance is pooled in order to avoid getting the old containsMouse status when the same instance is reused, so put it in a Loader.
            Loader {
                id: hoverHandler
                active: root.index !== -1
                anchors.fill: parent
                sourceComponent: ToolTipWindowMouseArea {
                    rootTask: toolTipDelegate.parentTask
                    modelIndex: root.submodelIndex
                    winId: thumbnailSourceItem.winId
                    // Highlighting is driven by previewHover below, which
                    // stays hovered over the media controls.
                    trackHover: false
                }
            }

            // Track the whole preview surface for the "hide other windows"
            // highlight. HoverHandler is passive, so it keeps reporting hover
            // while the pointer is over the media controls that sit on top of
            // the click area; the click MouseArea above would lose hover there
            // and cancel the highlight.
            HoverHandler {
                id: previewHover
                enabled: thumbnailSourceItem.winId !== undefined && thumbnailSourceItem.winId !== ""

                onHoveredChanged: {
                    if (enabled) {
                        tasks.windowsHovered([String(thumbnailSourceItem.winId)], hovered);
                    }
                }
                onEnabledChanged: {
                    if (!enabled && hovered) {
                        tasks.windowsHovered([String(thumbnailSourceItem.winId)], false);
                    }
                }
            }

            // Win11 media controls: centered over the lower part of the preview
            // and fading in on hover, so the card height never changes.
            Loader {
                id: playerController
                anchors.fill: parent
                active: root.playerControlsVisible
                source: "PlayerControllerWin11.qml"
                visible: opacity > 0
                enabled: root.playerControlsVisible && tileHover.hovered
                opacity: (root.playerControlsVisible && tileHover.hovered) ? 1 : 0

                Behavior on opacity {
                    NumberAnimation { duration: root.hoverFadeDuration; easing.type: Easing.OutCubic }
                }
            }
        }
    }
}
