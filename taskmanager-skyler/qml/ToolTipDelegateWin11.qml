/*
    SPDX-FileCopyrightText: 2013 Sebastian Kügler <sebas@kde.org>
    SPDX-FileCopyrightText: 2014 Martin Gräßlin <mgraesslin@kde.org>
    SPDX-FileCopyrightText: 2016 Kai Uwe Broulik <kde@privat.broulik.de>
    SPDX-FileCopyrightText: 2017 Roman Gilg <subdiff@gmail.com>
    SPDX-FileCopyrightText: 2024 Nate Graham <nate@kde.org>
    SPDX-FileCopyrightText: 2024-2026 Jeysef <josimich7@gmail.com>
    SPDX-FileCopyrightText: 2026 SkyShadowHero <a1233456333@163.com>

    SPDX-License-Identifier: GPL-3.0-only

    Windows 11 style window preview cards, ported from KDE-Windows-Modern
    (https://github.com/Jeysef/KDE-Windows-Modern, commit 36ff2b2,
    plasma/applets/org.kde.windowsmodern.icontasks/contents/ui/ToolTipDelegate.qml),
    which is licensed GPL-3.0. The KDE Plasma task manager base of that file is
    LGPL-2.0-or-later. See ATTRIBUTION.md in the repository root for details.
*/

pragma ComponentBehavior: Bound

import QtQml.Models
import QtQuick

import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.private.mpris as Mpris
import org.kde.kirigami as Kirigami

import org.kde.plasma.plasmoid

Loader {
    id: toolTipDelegate

    // Above the thumbnail cards' hover highlight, which sits in the popup's
    // contentItem next to this item (see ToolTipInstanceWin11.qml).
    z: 1

    property Task parentTask
    property /*QModelIndex*/var rootIndex

    property string appName
    property int pidParent
    property bool isGroup

    property /*list<WId> where WId = int|string*/ var windows: []
    readonly property bool isWin: windows.length > 0

    property /*QIcon*/ var icon
    property url launcherUrl
    property bool isLauncher
    property bool isMinimized

    // Needed for generateSubtext()
    property string display
    property string genericName
    property /*list<var>*/ var virtualDesktops: [] // Can't use list<var> because of QTBUG-127600
    property bool isOnAllVirtualDesktops
    property list<string> activities: []

    property bool smartLauncherCountVisible
    property int smartLauncherCount

    property bool blockingUpdates: false
    property rect windowGeometry: Qt.rect(0, 0, 0, 0)

    // main.qml slides the whole popup window between tasks through the shared
    // position anchor. The old preview fades out before the content switches,
    // then the new preview fades in while the window travels, so the content
    // never slides inside the card.
    property real contentOpacity: 1
    property int lastRootRow: -1

    function fadeOutContent(): void {
        contentFadeInAnim.stop();
        contentFadeOutAnim.restart();
    }

    function resetContentOpacity(): void {
        contentFadeOutAnim.stop();
        contentFadeInAnim.stop();
        contentOpacity = 1;
    }

    // True cross-fade between two previews: grab the old card into an image,
    // switch the content underneath it and fade the snapshot out over the new
    // one. Both previews are visible together for the whole transition.
    property var crossfadeResult: null
    property var crossfadeCallback: null
    property int crossfadeToken: 0

    // A grab can fail or be delayed (e.g. the tooltip window is not exposed
    // yet). Never let that strand the tooltip on the previous task: after this
    // timeout the switch runs without the snapshot.
    Timer {
        id: crossfadeTimeout
        interval: 100
        onTriggered: {
            if (crossfadeCallback) {
                crossfadeToken++;
                const callback = crossfadeCallback;
                crossfadeCallback = null;
                callback();
            }
        }
    }

    Image {
        id: crossfadeSnapshot
        anchors.fill: parent
        z: 1000
        visible: false
        opacity: 1
        fillMode: Image.Stretch
        cache: false
        asynchronous: false
    }

    NumberAnimation {
        id: crossfadeSnapshotFade
        target: crossfadeSnapshot
        property: "opacity"
        to: 0.4
        duration: 160 * (toolTipDelegate.parentTask ? toolTipDelegate.parentTask.animMul : 1)
        easing.type: Easing.OutQuad
        onFinished: crossfadeSnapshot.visible = false
    }

    function beginCrossfade(onReady): void {
        crossfadeToken++;
        const token = crossfadeToken;
        crossfadeCallback = onReady;
        crossfadeSnapshotFade.stop();
        crossfadeSnapshot.visible = false;
        crossfadeResult = null;

        const source = toolTipDelegate.item ? toolTipDelegate.item : toolTipDelegate;
        source.grabToImage(function(result) {
            if (token !== crossfadeToken) {
                return;
            }
            crossfadeToken++;
            crossfadeTimeout.stop();
            crossfadeCallback = null;
            if (result) {
                crossfadeResult = result;
                crossfadeSnapshot.source = result.url;
                crossfadeSnapshot.opacity = 1;
                crossfadeSnapshot.visible = true;
            }
            onReady();
        });
        crossfadeTimeout.restart();
    }

    function finishCrossfade(): void {
        if (crossfadeSnapshot.visible) {
            crossfadeSnapshotFade.restart();
        }
    }

    function cancelCrossfade(): void {
        crossfadeToken++;
        crossfadeTimeout.stop();
        crossfadeCallback = null;
        crossfadeSnapshotFade.stop();
        crossfadeSnapshot.visible = false;
        crossfadeResult = null;
    }

    // A pinned -> window switch starts the new preview at 40% opacity; the
    // rootIndex change then fades it in while the popup slides.
    function primeContentFade(): void {
        contentFadeOutAnim.stop();
        contentFadeInAnim.stop();
        contentOpacity = 0.4;
    }

    // When the tooltip itself appears, fade the preview in from 40% instead of
    // from 0 (or popping in at full opacity), so the window preview never
    // starts fully hidden.
    function appearContent(): void {
        primeContentFade();
        contentFadeInAnim.restart();
    }

    onRootIndexChanged: {
        const row = rootIndex !== undefined ? rootIndex.row : -1;
        if (row !== lastRootRow) {
            // primeContentFade() sets contentOpacity before the new delegate is
            // made visible by showToolTip(), so accept that pending fade even
            // while visible is still false.
            if ((visible && Window.visibility !== Window.Hidden) || contentOpacity < 1) {
                // Keep a little of the old preview while the new one fades in,
                // instead of blanking the popup. Force the start at 40% even if
                // the fade-out timer won the race, so the new preview always
                // fades in from 0.4 and never from 1 (or 0).
                contentFadeOutAnim.stop();
                contentOpacity = Math.min(contentOpacity, 0.4);
                contentFadeInAnim.restart();
            } else {
                resetContentOpacity();
            }
        }
        lastRootRow = row;
    }

    NumberAnimation {
        id: contentFadeInAnim
        target: toolTipDelegate
        property: "contentOpacity"
        from: 0.4
        to: 1
        duration: 160 * (toolTipDelegate.parentTask ? toolTipDelegate.parentTask.animMul : 1)
        easing.type: Easing.OutQuad
    }

    NumberAnimation {
        id: contentFadeOutAnim
        target: toolTipDelegate
        property: "contentOpacity"
        to: 0.4
        duration: 80 * (toolTipDelegate.parentTask ? toolTipDelegate.parentTask.animMul : 1)
        easing.type: Easing.InQuad
    }

    opacity: contentOpacity

    readonly property bool isVerticalPanel: Plasmoid.formFactor === PlasmaCore.Types.Vertical
    // Thumbnail cards (Windows 11): one height, the window's width up to 16:9,
    // and the same padding on every side of the hover highlight.
    readonly property int thumbnailHeight: Kirigami.Units.gridUnit * 7
    readonly property int thumbnailMaximumWidth: Math.round(thumbnailHeight * 16 / 9)
    readonly property int thumbnailMinimumWidth: Kirigami.Units.gridUnit * 6   // room for a short title
    // Padding around a card's content inside its hover highlight, the same
    // on all four sides: 9 px, measured on Windows 11 at 100% scale.
    readonly property int cardPadding: Kirigami.Units.smallSpacing * 2 + 1
    // A card's side that touches the popup's edge is lit across the popup
    // frame's margin too (widgets/tooltip.svg: 8 px, of which the 1 px
    // border stays unlit), so that side needs this much less padding.
    readonly property int frameInset: 7
    // Widest card; also the width of text-only tooltips (no thumbnails)
    readonly property int tooltipInstanceMaximumWidth: Plasmoid.configuration.showToolTips
        ? thumbnailMaximumWidth + 2 * cardPadding
        : Kirigami.Units.gridUnit * 13
    // No gap between thumbnail cards: their highlights meet edge to edge,
    // as on Windows 11, and two thumbnails are 2 × cardPadding apart.
    readonly property int tileSpacing: 0

    // These properties are required to make tooltip interactive when there is a player but no window is present.
    readonly property Mpris.PlayerContainer playerData: mpris2Source.playerForLauncherUrl(launcherUrl, pidParent)

    LayoutMirroring.enabled: Application.layoutDirection === Qt.RightToLeft
    LayoutMirroring.childrenInherit: true

    active: !blockingUpdates && rootIndex !== undefined && ((parentTask && parentTask.containsMouse) || Window.visibility !== Window.Hidden)
    // Load synchronously so a switch between this delegate and the pinned text
    // tooltip has the new implicit size before updateSize() runs; an async
    // load left a blank frame and started the resize animation late.
    asynchronous: false

    sourceComponent: isGroup ? groupToolTip : singleTooltip

    Component {
        id: singleTooltip

        ToolTipInstanceWin11 {
            index: 0 // TODO: maybe set to -1, because that's what the component checks against?
            submodelIndex: toolTipDelegate.rootIndex
            appPid: toolTipDelegate.pidParent
            display: toolTipDelegate.display
            isMinimized: toolTipDelegate.isMinimized
            isOnAllVirtualDesktops: toolTipDelegate.isOnAllVirtualDesktops
            virtualDesktops: toolTipDelegate.virtualDesktops
            activities: toolTipDelegate.activities
            windowGeometry: toolTipDelegate.windowGeometry
            model: null
        }
    }

    Component {
        id: groupToolTip

        // Plain Item + ListView instead of a ScrollView: previews must never
        // show a scrollbar, especially while the popup width animates between
        // tasks. The ListView is still flickable and wheel-scrollable.
        Item {
            id: scrollView

            // 2 * Kirigami.Units.smallSpacing is for the margin of tooltipDialog
            readonly property real maximumWidth: Screen.desktopAvailableWidth - 2 * Kirigami.Units.smallSpacing
            readonly property real maximumHeight: Screen.desktopAvailableWidth - 2 * Kirigami.Units.smallSpacing

            implicitWidth: {
                // when vertical, all delegates have the same fixed width, but with an extra
                // gridUnit when thumbnails are disabled to match the default tooltip margins
                let listContentWidth = groupToolTipListView.orientation == ListView.Vertical
                   ? toolTipDelegate.tooltipInstanceMaximumWidth
                   : groupToolTipListView.contentWidth

                // Thumbnail cards follow their window's shape, so the estimate
                // (every card at its widest) is only a stand-in until the
                // cards exist; a floor would leave empty space at the end.
                const width = (groupToolTipListView.orientation == ListView.Horizontal && listContentWidth > 0)
                    ? listContentWidth
                    : Math.max(delegateModel.estimatedWidth, listContentWidth)
                return Math.min(maximumWidth, width)
            }

            implicitHeight: {
                // For a horizontal ListView the delegate's cross-axis size is the
                // view height, so contentHeight would depend on this very binding
                // and clip the cards. Use the current card's implicit height
                // instead (like the ScrollView version did) and fall back to the
                // expected card height until the first delegate exists.
                const cardHeight = toolTipDelegate.thumbnailHeight
                    + 2 * (toolTipDelegate.cardPadding - toolTipDelegate.frameInset)
                    + Kirigami.Units.iconSizes.smallMedium + 2 + Kirigami.Units.smallSpacing
                const listContentHeight = groupToolTipListView.orientation === ListView.Vertical
                    ? groupToolTipListView.contentHeight
                    : (groupToolTipListView.currentItem?.implicitHeight ?? cardHeight)

                return Math.min(maximumHeight, Math.max(delegateModel.estimatedHeight, listContentHeight))
            }

            Kirigami.WheelHandler {
                target: groupToolTipListView
            }

            ListView {
                id: groupToolTipListView

                anchors.fill: parent
                clip: true

                model: delegateModel

                orientation: toolTipDelegate.isVerticalPanel || !Plasmoid.configuration.showToolTips ? ListView.Vertical : ListView.Horizontal
                reuseItems: true

                // Win11: spacing between tiles matches tooltip SVG margin
                spacing: Plasmoid.configuration.showToolTips ? toolTipDelegate.tileSpacing : 0

                // Required to know whether to display the media player buttons on the first window or not
                property bool hasTrackInATitle: {
                    // An empty track (Chromium's idle player) matches every title.
                    const track = toolTipDelegate.playerData?.track ?? ""
                    if (track.length === 0) {
                        return false
                    }
                    var found = false
                    for (var i=0; i<model.items.count && !found; i++) {
                        found = model.items.get(i).model.display.includes(track)
                    }
                    return found
                }

                Component.onCompleted: if (parentTask?.model?.IsActive) {
                    groupToolTipListView.positionViewAtIndex(tasksModel.activeTask.row, ListView.Center)
                }
            }

            DelegateModel {
                id: delegateModel

                // On Wayland, a tooltip has a significant resizing process, so estimate the size first.
                readonly property real estimatedWidth: (toolTipDelegate.isVerticalPanel || !Plasmoid.configuration.showToolTips ? 1 : count) * (toolTipDelegate.tooltipInstanceMaximumWidth + toolTipDelegate.tileSpacing) - toolTipDelegate.tileSpacing
                readonly property real estimatedHeight: (toolTipDelegate.isVerticalPanel || !Plasmoid.configuration.showToolTips ? count : 1) * (Plasmoid.configuration.showToolTips ? (toolTipDelegate.tooltipInstanceMaximumWidth / 2 + toolTipDelegate.tileSpacing) : Kirigami.Units.gridUnit * 2) - toolTipDelegate.tileSpacing

                model: tasksModel

                rootIndex: toolTipDelegate.rootIndex
                onRootIndexChanged: {
                    if (parentTask?.model?.IsActive) {
                            groupToolTipListView.positionViewAtIndex(tasksModel.activeTask.row, ListView.Center)
                    } else {
                        groupToolTipListView.positionViewAtBeginning() // Fix a visual glitch (when the mouse moves from a tooltip with a moved scrollbar to another tooltip without a scrollbar)
                    }
                }

                delegate: ToolTipInstanceWin11 {
                    submodelIndex: tasksModel.makeModelIndex(toolTipDelegate.rootIndex.row, index)
                    appPid: model.AppPid
                    // 'display' is required already
                    isMinimized: model.IsMinimized
                    isOnAllVirtualDesktops: model.IsOnAllVirtualDesktops
                    virtualDesktops: model.VirtualDesktops
                    activities: model.Activities
                    windowGeometry: model.Geometry ?? Qt.rect(0, 0, 0, 0)
                    hasTrackInATitle: groupToolTipListView.hasTrackInATitle
                    orientation: groupToolTipListView.orientation
                }
            }
        }
    }
}
