/*
    SPDX-FileCopyrightText: 2011 Martin Gräßlin <mgraesslin@kde.org>
    SPDX-FileCopyrightText: 2012 Gregor Taetzner <gregor@freenet.de>
    SPDX-FileCopyrightText: 2012 Marco Martin <mart@kde.org>
    SPDX-FileCopyrightText: 2013 David Edmundson <davidedmundson@kde.org>
    SPDX-FileCopyrightText: 2015 Eike Hein <hein@kde.org>
    SPDX-FileCopyrightText: 2021 Mikel Johnson <mikel5764@gmail.com>
    SPDX-FileCopyrightText: 2021 Noah Davis <noahadvs@gmail.com>

    SPDX-License-Identifier: GPL-2.0-or-later
*/

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.ksvg as KSvg
import org.kde.plasma.components as PC3
import org.kde.plasma.private.kicker as Kicker
import org.kde.kirigami as Kirigami

import "code/tools.js" as Tools

PlasmoidItem {
    id: kickoff

    // The popup uses the theme's own dialog background — the "menu background"
    // itself — as its one and only surface. Fluent mode used to paint a card on
    // top of it, which is exactly what made the popup look like two stacked
    // layers (the card, plus whatever the heading frames drew over it). Only
    // the decorations drawn *inside* the surface are restyled.
    //
    // On a panel this property does double duty: the containment also paints the
    // applet background frame ("widgets/background") behind the compact icon
    // whenever the hints allow it — the same reason kdeconnect guards with
    // `inPanel ? NoBackground : DefaultBackground`. That frame is a KDE theme
    // SVG, so keeping it on left a theme card behind the launcher icon even
    // after "Use KDE theme decorations" was switched off. Fluent used to
    // short-circuit this to DefaultBackground (for the popup surface), which is
    // what kept the stray frame alive. The popup is a PlasmaWindow/AppletPopup
    // that paints its own "dialogs/background" frame and never reads this hint,
    // so on a panel the hint only ever produced that background.
    Plasmoid.backgroundHints: {
        if (inPanel) {
            return PlasmaCore.Types.NoBackground;
        }
        if (Plasmoid.configuration.useFluentStyle) {
            return PlasmaCore.Types.DefaultBackground;
        }
        return Plasmoid.configuration.useThemeDecorations
            ? PlasmaCore.Types.DefaultBackground
            : PlasmaCore.Types.NoBackground;
    }

    width: Kirigami.Units.iconSizes.huge
    height: Kirigami.Units.iconSizes.huge

    switchWidth: fullRepresentationItem ? fullRepresentationItem.Layout.minimumWidth : Kirigami.Units.iconSizes.huge * 10
    switchHeight: fullRepresentationItem ? fullRepresentationItem.Layout.minimumHeight : Kirigami.Units.iconSizes.huge * 10

    // The properties are defined here instead of the singleton because each
    // instance of Kickoff requires different instances of these properties

    readonly property bool inPanel: [
        PlasmaCore.Types.TopEdge,
        PlasmaCore.Types.RightEdge,
        PlasmaCore.Types.BottomEdge,
        PlasmaCore.Types.LeftEdge,
    ].includes(Plasmoid.location)
    readonly property bool vertical: Plasmoid.formFactor === PlasmaCore.Types.Vertical

    // The Windows 11 layout is shown in its own popup window so it can be
    // positioned independently of the shell's applet popup (e.g. centred on
    // the screen edge). The classic layout keeps using Plasmoid.expanded.
    readonly property bool separateWin11Menu:
        (Plasmoid.configuration?.useWin11Menu ?? false)
        && (Plasmoid.configuration?.useFluentStyle ?? false)
    property bool win11MenuOpen: false
    // When the popup hides because it lost focus (e.g. the launcher button was
    // pressed), the click that follows must not immediately reopen it.
    property double win11MenuClosedAt: 0
    property bool win11MenuSized: false
    property var win11ResizeOverlay: null
    // One "is a menu open?" state for every shared component (delegates,
    // lists, footer...), so the classic and Win11 layouts can stay separate.
    readonly property bool menuOpen: separateWin11Menu ? win11MenuOpen : expanded

    onSeparateWin11MenuChanged: {
        // The global shortcut (Super) emits Plasmoid.activated(). By default
        // Plasma turns that into an `expanded` toggle, which would pop the
        // shell's (empty) AppletPopup in this mode. Disable that auto-toggle
        // and handle the shortcut ourselves in onActivated below. Classic mode
        // keeps Plasma's native expanded toggling.
        // NOTE: expanded / activationTogglesExpanded are properties of the
        // PlasmoidItem root (kickoff), not of the Plasmoid attached property.
        kickoff.activationTogglesExpanded = !separateWin11Menu;
        if (separateWin11Menu) {
            // The shell's AppletPopup and the separate window are exclusive.
            expanded = false;
        } else {
            win11MenuOpen = false;
        }
    }

    onWin11MenuOpenChanged: {
        if (win11MenuOpen && separateWin11Menu) {
            // Size before the popup is shown; otherwise the first frame is the
            // default 0 x 0 window.
            applyWin11MenuSize();
        }
        win11MenuWindow.visible = win11MenuOpen && separateWin11Menu;
    }

    function openMenu(): void {
        if (separateWin11Menu) {
            if (Date.now() - win11MenuClosedAt < 250) {
                return;
            }
            updateWin11MenuAnchor();
            win11MenuOpen = true;
        } else {
            expanded = true;
        }
    }

    function closeMenu(): void {
        if (separateWin11Menu) {
            win11MenuOpen = false;
        } else {
            expanded = false;
        }
    }

    // The popup is attached to the panel on one side; that side must not offer
    // a resize grip. Everything else (edges and corners) is resizable.
    function win11ResizeEdgesAllowed(edges): bool {
        switch (Plasmoid.location) {
        case PlasmaCore.Types.BottomEdge:
            return !(edges & Qt.BottomEdge);
        case PlasmaCore.Types.TopEdge:
            return !(edges & Qt.TopEdge);
        case PlasmaCore.Types.LeftEdge:
            return !(edges & Qt.LeftEdge);
        case PlasmaCore.Types.RightEdge:
            return !(edges & Qt.RightEdge);
        default:
            return true;
        }
    }

    // Restore the remembered size (if any), otherwise apply the menu's design
    // size once and remember that.
    function applyWin11MenuSize(): void {
        const rememberedWidth = Plasmoid.configuration.win11MenuWidth;
        const rememberedHeight = Plasmoid.configuration.win11MenuHeight;
        if (rememberedWidth > 0 && rememberedHeight > 0) {
            win11MenuWindow.width = rememberedWidth;
            win11MenuWindow.height = rememberedHeight;
            win11MenuSized = true;
            return;
        }
        if (win11MenuSized) {
            return;
        }
        // The Loader's implicit width and height arrive separately; if the
        // height is still 0 the padding alone used to produce a 16 px high
        // window (the "thin line" launcher). Fall back to the menu's design
        // size instead of trusting a half-initialised implicit size.
        const iw = win11MenuContainer.implicitWidth;
        const ih = win11MenuContainer.implicitHeight;
        const w = (iw > 0 ? iw : Kirigami.Units.gridUnit * 34)
            + win11MenuWindow.leftPadding + win11MenuWindow.rightPadding;
        const h = (ih > 0 ? ih : Kirigami.Units.gridUnit * 37)
            + win11MenuWindow.topPadding + win11MenuWindow.bottomPadding;
        win11MenuWindow.width = w;
        win11MenuWindow.height = h;
        win11MenuSized = true;
        Plasmoid.configuration.win11MenuWidth = w;
        Plasmoid.configuration.win11MenuHeight = h;
    }

    function scheduleWin11MenuSizeSave(): void {
        if (win11MenuSized) {
            win11MenuSizeSaveTimer.restart();
        }
    }

    function saveWin11MenuSizeNow(): void {
        if (!win11MenuSized) {
            return;
        }
        const w = Math.round(win11MenuWindow.width);
        const h = Math.round(win11MenuWindow.height);
        if (w <= 0 || h <= 0) {
            return;
        }
        if (Plasmoid.configuration.win11MenuWidth !== w) {
            Plasmoid.configuration.win11MenuWidth = w;
        }
        if (Plasmoid.configuration.win11MenuHeight !== h) {
            Plasmoid.configuration.win11MenuHeight = h;
        }
    }

    function resetWin11MenuSize(): void {
        Plasmoid.configuration.win11MenuWidth = 0;
        Plasmoid.configuration.win11MenuHeight = 0;
        win11MenuSized = false;
        applyWin11MenuSize();
    }

    // Place the centre anchor of the separate window at the middle of the
    // panel edge (screen centre for a full-width panel). The window is
    // positioned relative to this item, exactly like the task previews.
    function updateWin11MenuAnchor(): void {
        const host = kickoff.compactRepresentationItem;
        if (!host) {
            return;
        }
        const anchor = host.win11MenuAnchorItem;
        if (!anchor) {
            return;
        }
        const win = host.Window.window;
        if (!win) {
            return;
        }
        const origin = host.mapToItem(null, 0, 0);
        if (kickoff.vertical) {
            anchor.x = 0;
            anchor.y = Math.round(win.height / 2 - origin.y);
        } else {
            anchor.x = Math.round(win.width / 2 - origin.x);
            anchor.y = 0;
        }
        anchor.width = 1;
        anchor.height = 1;
    }

    // Same light/dark source as the taskbar, so both pick the same opacity.
    readonly property bool darkTheme: Kirigami.Theme.backgroundColor.hsvValue < 0.5

    // Same five-speed multiplier as the task manager, from the same Enum
    // layout in main.xml, so the launcher highlight never runs at a different
    // pace from the taskbar highlight sitting next to it.
    readonly property real animMul: Tools.animationMultiplier(Plasmoid.configuration.animationSpeed)

    // The desktop shell paints a "widgets/tabbar" active-tab frame at an
    // applet's position in two independent places, and neither of them looks at
    // the applet's own decoration settings:
    //
    //  - CompactApplet.qml draws `expandedItem` (z: -100) behind the applet
    //    while the popup is expanded;
    //  - Panel.qml draws its "Panel Focus Indicator" at whichever applet holds
    //    focus, which is exactly what happens right after the icon is clicked.
    //
    // In the Win11OS theme both render as the blue bar on the panel edge plus
    // the light rounded plate behind the icon, so switching off "Use KDE theme
    // decorations" still left that plate in place. `Plasmoid.backgroundHints`
    // does not influence either of them. Gate both on the setting, leaving the
    // shell's own visibility/opacity animations intact so that with decorations
    // enabled the panel behaves exactly as upstream.

    // The container is the shell's own wrapper: the instantiated representation
    // is reparented straight into it, so the closest matching ancestor is
    // necessarily ours.
    function findAppletContainer(selfItem) {
        const containerName = "org.kde.desktop-CompactApplet";
        let item = selfItem;
        while (item) {
            if (item.objectName === containerName) {
                return item;
            }
            item = item.parent;
        }
        return null;
    }

    // Every tabbar frame drawn on top of this applet, wherever it comes from.
    // Geometry is taken from the container, which is exactly the applet's area.
    // `exceptFrame` is the container's expanded item, handled through `visible`
    // instead so its expand animation keeps working.
    function gateAppletTabbarFrames(container, exceptFrame) {
        const win = kickoff.Window.window;
        if (!win || !win.contentItem) {
            return;
        }
        const content = win.contentItem;
        const origin = container.mapToItem(content, 0, 0);
        const left = origin.x;
        const top = origin.y;
        const bottom = top + container.height;
        // The theme adds shadow margins around the tab frame, so compare with a
        // tolerance instead of demanding identical geometry.
        const tolerance = 16;

        const stack = [content];
        while (stack.length) {
            const node = stack.pop();
            let imagePath = "";
            try {
                imagePath = node.imagePath;
            } catch (e) {
                imagePath = "";
            }
            if (imagePath === "widgets/tabbar"
                    && node !== exceptFrame
                    && node.parent !== container) {
                const nodeOrigin = node.mapToItem(content, 0, 0);
                const overlapsVertically = nodeOrigin.y < bottom
                    && nodeOrigin.y + node.height > top;
                const sameColumn = Math.abs(nodeOrigin.x - left) < tolerance
                    && Math.abs(node.width - container.width) < tolerance;
                if (overlapsVertically && sameColumn) {
                    // Opacity rather than visible: the panel indicator owns a
                    // `visible` binding of its own that must keep working.
                    node.opacity = Qt.binding(function () {
                        return Plasmoid.configuration.useThemeDecorations ? 1 : 0;
                    });
                }
            }
            const kids = node.children;
            for (let i = 0; i < kids.length; ++i) {
                stack.push(kids[i]);
            }
        }
    }

    function syncShellExpandedFrame(selfItem) {
        const container = findAppletContainer(selfItem);
        if (!container) {
            return;
        }
        if (container.expandedFeedback) {
            const frame = container.expandedFeedback;
            frame.visible = Qt.binding(function () {
                return Plasmoid.configuration.useThemeDecorations && frame.opacity > 0;
            });
        }
        gateAppletTabbarFrames(container, container.expandedFeedback);
    }

    // Used to prevent the width from changing frequently when the scrollbar appears or disappears
    readonly property bool mayHaveGridWithScrollBar: Plasmoid.configuration.applicationsDisplay === 0
        || (Plasmoid.configuration.favoritesDisplay === 0 && kickoff.rootModel.favoritesModel.count > minimumGridRowCount * minimumGridRowCount)

    //BEGIN Models
    readonly property Kicker.RootModel rootModel: Kicker.RootModel {
        autoPopulate: false

        // TODO: appletInterface property now can be ported to "applet" and have the real Applet* assigned directly
        appletInterface: kickoff

        appNameFormat: Plasmoid.configuration.appNameFormat
        flat: true // have categories, but no subcategories
        sorted: Plasmoid.configuration.alphaSort
        showSeparators: !sorted && Plasmoid.configuration.applicationsDisplay != 0
        showTopLevelItems: true

        showAllApps: true
        showAllAppsCategorized: false
        showRecentApps: false
        showRecentDocs: false
        showPowerSession: false
        showFavoritesPlaceholder: true
        highlightNewlyInstalledApps: Plasmoid.configuration.highlightNewlyInstalledApps

        Component.onCompleted: {
            favoritesModel.initForClient("org.kde.plasma.kickoff.favorites.instance-" + Plasmoid.id)

            if (!Plasmoid.configuration.favoritesPortedToKAstats) {
                if (favoritesModel.count < 1) {
                    favoritesModel.portOldFavorites(Plasmoid.configuration.favorites);
                }
                Plasmoid.configuration.favoritesPortedToKAstats = true;
            }
        }
    }

    readonly property Kicker.RunnerModel runnerModel: Kicker.RunnerModel {
        query: kickoff.searchField ? kickoff.searchField.text : ""
        onRequestUpdateQuery: query => {
            if (kickoff.searchField) {
                kickoff.searchField.text = query;
            }
        }
        appletInterface: kickoff
        mergeResults: true
        favoritesModel: kickoff.rootModel.favoritesModel
    }

    readonly property Kicker.ComputerModel computerModel: Kicker.ComputerModel {
        appletInterface: kickoff
        favoritesModel: kickoff.rootModel.favoritesModel
        systemApplications: Plasmoid.configuration.systemApplications
        Component.onCompleted: {
            //systemApplications = Plasmoid.configuration.systemApplications;
        }
    }

    readonly property alias recentUsageModel: recentUsageModel
    Kicker.RecentUsageModel {
        id: recentUsageModel
        favoritesModel: kickoff.rootModel.favoritesModel
    }

    readonly property alias frequentUsageModel: frequentUsageModel
    Kicker.RecentUsageModel {
        id: frequentUsageModel
        favoritesModel: kickoff.rootModel.favoritesModel
        ordering: 1 // Popular / Frequently Used
    }
    //END

    //BEGIN UI elements
    // Set in FullRepresentation.qml
    property Item header: null

    // Set in Header.qml
    // QTBUG Using PC3.TextField as type makes assignment fail
    // "Cannot assign QObject* to TextField_QMLTYPE_8*"
    property Item searchField: null

    // Set in FullRepresentation.qml, ApplicationPage.qml, PlacesPage.qml
    property Item sideBar: null // is null when searching
    property Item contentArea: null // is searchView when searching

    // Set in NormalPage.qml
    property Item footer: null

    // True when central pane (and header) LayoutMirroring diverges from global
    // LayoutMirroring, in order to achieve the desired sidebar position
    readonly property bool paneSwap: Plasmoid.configuration.paneSwap
    readonly property bool sideBarOnRight: (Application.layoutDirection == Qt.RightToLeft) != paneSwap
    // References to items according to their focus chain order
    readonly property Item firstHeaderItem: header ? (paneSwap ? header.pinButton : header.avatar) : null
    readonly property Item lastHeaderItem: header ? (paneSwap ? header.avatar : header.pinButton) : null
    readonly property Item firstCentralPane: paneSwap ? contentArea : sideBar
    readonly property Item lastCentralPane: paneSwap ? sideBar : contentArea

    readonly property Item dragSource: Item {
        id: dragSource // BUG 449426
        property Item sourceItem
        Drag.dragType: Drag.Automatic
        Drag.supportedActions: Qt.CopyAction | Qt.LinkAction | Qt.MoveAction
    }
    //END

    //BEGIN Metrics
    readonly property KSvg.FrameSvgItem backgroundMetrics: KSvg.FrameSvgItem {
        // Inset defaults to a negative value when not set by margin hints
        readonly property real leftPadding: Math.round(margins.left - Math.max(inset.left, 0))
        readonly property real rightPadding: Math.round(margins.right - Math.max(inset.right, 0))
        readonly property real topPadding: Math.round(margins.top - Math.max(inset.top, 0))
        readonly property real bottomPadding: Math.round(margins.bottom - Math.max(inset.bottom, 0))
        readonly property real spacing: Math.round(leftPadding)
        visible: false
        imagePath: Plasmoid.formFactor === PlasmaCore.Types.Planar ? "widgets/background" : "dialogs/background"
    }

    // This is here rather than in the singleton with the other metrics items
    // because the list delegate's height depends on a configuration setting
    // and the singleton can't access those
    readonly property real listDelegateHeight: listDelegate.height
    KickoffListDelegate {
        id: listDelegate
        visible: false
        enabled: false
        model: null
        index: -1
        text: "asdf"
        url: ""
        decoration: "start-here-kde"
        description: "asdf"
        action: null
        indicator: null
    }

    // Used to show smaller Kickoff on small screens
    readonly property int minimumGridRowCount: Math.min(Screen.desktopAvailableWidth, Screen.desktopAvailableHeight) * Screen.devicePixelRatio < KickoffSingleton.gridCellSize * 4 + (fullRepresentationItem && fullRepresentationItem.normalPage ? fullRepresentationItem.normalPage.preferredSideBarWidth : KickoffSingleton.gridCellSize * 2) ? 2 : 4
    //END

    Plasmoid.icon: Plasmoid.configuration.icon

    preferredRepresentation: compactRepresentation

    // Two complete representations share this one entry point. A Loader keeps
    // both code paths isolated: the classic Kickoff layout is untouched, and
    // the Win11 Start menu is a self-contained page. The forwarded properties
    // below preserve the API the classic delegates and the sizing logic read
    // off `fullRepresentationItem`, so switching layouts cannot strand a
    // binding on a null item.
    fullRepresentation: Loader {
        id: representationLoader

        readonly property Item contentItem: item && item.contentItem ? item.contentItem : null
        readonly property bool blockingHoverFocus: item ? (item.blockingHoverFocus ?? false) : false
        readonly property Item normalPage: item ? (item.normalPage ?? null) : null

        Layout.minimumWidth: item ? (item.Layout.minimumWidth ?? 0) : (Kirigami.Units.iconSizes.huge * 10)
        Layout.minimumHeight: item ? (item.Layout.minimumHeight ?? 0) : (Kirigami.Units.iconSizes.huge * 10)

        sourceComponent: kickoff.separateWin11Menu
            ? emptyRepresentationComponent
            : ((Plasmoid.configuration?.useWin11Menu ?? false)
                && (Plasmoid.configuration?.useFluentStyle ?? false)
                ? win11RepresentationComponent
                : classicRepresentationComponent)
    }

    Component {
        id: classicRepresentationComponent
        FullRepresentation { focus: true }
    }
    Component {
        id: win11RepresentationComponent
        Win11StartMenu { focus: true }
    }
    // The shell's popup is unused in separator mode; keep it tiny so it never
    // draws a second launcher if something still expands the applet.
    Component {
        id: emptyRepresentationComponent
        Item {}
    }

    Item {
        id: win11MenuContainer
        focus: true
        implicitWidth: win11MenuLoader.implicitWidth
        implicitHeight: win11MenuLoader.implicitHeight

        Keys.onEscapePressed: kickoff.closeMenu()

        Loader {
            id: win11MenuLoader
            anchors.fill: parent
            active: kickoff.separateWin11Menu
            sourceComponent: win11RepresentationComponent
        }

    }

    Connections {
        target: win11MenuContainer
        function onImplicitWidthChanged() {
            kickoff.applyWin11MenuSize();
        }
        function onImplicitHeightChanged() {
            kickoff.applyWin11MenuSize();
        }
    }

    Timer {
        id: win11MenuSizeSaveTimer
        interval: 250
        repeat: false
        onTriggered: kickoff.saveWin11MenuSizeNow()
    }

    // Separate launcher popup. PopupPlasmaWindow positions itself relative to
    // visualParent, so the same anchor technique as the task previews can put
    // it at the screen edge's centre (or over the button when centring is off).
    PlasmaCore.PopupPlasmaWindow {
        id: win11MenuWindow

        mainItem: win11MenuContainer
        visualParent: (Plasmoid.configuration?.win11CenterPopup ?? false)
            ? kickoff.compactRepresentationItem?.win11MenuAnchorItem
            : kickoff.compactRepresentationItem

        // Never let the resize grip/system resize collapse the menu to a line.
        minimumWidth: Kirigami.Units.gridUnit * 20
        minimumHeight: Kirigami.Units.gridUnit * 16

        popupDirection: switch (Plasmoid.location) {
            case PlasmaCore.Types.TopEdge:
                return Qt.BottomEdge
            case PlasmaCore.Types.LeftEdge:
                return Qt.RightEdge
            case PlasmaCore.Types.RightEdge:
                return Qt.LeftEdge
            default:
                return Qt.TopEdge
        }
        margin: (Plasmoid.containmentDisplayHints & PlasmaCore.Types.ContainmentPrefersFloatingApplets) ? Kirigami.Units.largeSpacing : 0
        floating: Plasmoid.location === PlasmaCore.Types.Floating
        // Keep the theme frame's border and shadow all the way around, like the
        // floating tooltip window. AtPanelEdges used to cut the edge that faces
        // the panel, which made the launcher look flatter than the previews.
        hideOnWindowDeactivate: kickoff.hideOnWindowDeactivate
        animated: true

        onWidthChanged: kickoff.scheduleWin11MenuSizeSave()
        onHeightChanged: kickoff.scheduleWin11MenuSizeSave()

        onVisibleChanged: {
            if (visible) {
                kickoff.applyWin11MenuSize();
                // The menu can be instantiated before the applet's root model
                // has finished populating; refresh again on every open so the
                // All apps list is there (autoPopulate is false).
                kickoff.rootModel.refresh();
                kickoff.updateWin11MenuAnchor();
                requestActivate();
                win11MenuContainer.forceActiveFocus();
                // Keyboard input (type-to-search, Escape, arrows) belongs to
                // the menu page, not to this wrapper.
                Qt.callLater(() => {
                    const menu = win11MenuLoader.item;
                    if (menu) {
                        menu.forceActiveFocus(Qt.OtherFocusReason);
                    }
                });
            } else {
                win11MenuSizeSaveTimer.stop();
                kickoff.saveWin11MenuSizeNow();
                kickoff.win11MenuClosedAt = Date.now();
                kickoff.win11MenuOpen = false;
            }
        }
        onActiveChanged: {
            if (!active && visible) {
                kickoff.win11MenuOpen = false;
            }
        }
    }

    // The resize grips must live in the window root, not in the inset
    // mainItem: that way they hit-test at the real frame edge and only cover
    // the padding, leaving the menu content (and its scrollbar) untouched.
    Component {
        id: win11ResizeOverlayComponent

        Item {
            anchors.fill: parent
            z: 1000

            MouseArea {
                anchors { left: parent.left; right: parent.right; top: parent.top }
                height: Math.max(4, win11MenuWindow.topPadding)
                visible: kickoff.win11ResizeEdgesAllowed(Qt.TopEdge)
                cursorShape: Qt.SizeVerCursor
                onPressed: win11MenuWindow.startSystemResize(Qt.TopEdge)
            }
            MouseArea {
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                height: Math.max(4, win11MenuWindow.bottomPadding)
                visible: kickoff.win11ResizeEdgesAllowed(Qt.BottomEdge)
                cursorShape: Qt.SizeVerCursor
                onPressed: win11MenuWindow.startSystemResize(Qt.BottomEdge)
            }
            MouseArea {
                anchors { left: parent.left; top: parent.top; bottom: parent.bottom }
                width: Math.max(4, win11MenuWindow.leftPadding)
                visible: kickoff.win11ResizeEdgesAllowed(Qt.LeftEdge)
                cursorShape: Qt.SizeHorCursor
                onPressed: win11MenuWindow.startSystemResize(Qt.LeftEdge)
            }
            MouseArea {
                anchors { right: parent.right; top: parent.top; bottom: parent.bottom }
                width: Math.max(4, win11MenuWindow.rightPadding)
                visible: kickoff.win11ResizeEdgesAllowed(Qt.RightEdge)
                cursorShape: Qt.SizeHorCursor
                onPressed: win11MenuWindow.startSystemResize(Qt.RightEdge)
            }

            MouseArea {
                anchors { left: parent.left; top: parent.top }
                width: Math.max(4, win11MenuWindow.leftPadding)
                height: Math.max(4, win11MenuWindow.topPadding)
                visible: kickoff.win11ResizeEdgesAllowed(Qt.TopEdge | Qt.LeftEdge)
                cursorShape: Qt.SizeFDiagCursor
                onPressed: win11MenuWindow.startSystemResize(Qt.TopEdge | Qt.LeftEdge)
                onDoubleClicked: kickoff.resetWin11MenuSize()
            }
            MouseArea {
                anchors { right: parent.right; top: parent.top }
                width: Math.max(4, win11MenuWindow.rightPadding)
                height: Math.max(4, win11MenuWindow.topPadding)
                visible: kickoff.win11ResizeEdgesAllowed(Qt.TopEdge | Qt.RightEdge)
                cursorShape: Qt.SizeBDiagCursor
                onPressed: win11MenuWindow.startSystemResize(Qt.TopEdge | Qt.RightEdge)
                onDoubleClicked: kickoff.resetWin11MenuSize()
            }
            MouseArea {
                anchors { left: parent.left; bottom: parent.bottom }
                width: Math.max(4, win11MenuWindow.leftPadding)
                height: Math.max(4, win11MenuWindow.bottomPadding)
                visible: kickoff.win11ResizeEdgesAllowed(Qt.BottomEdge | Qt.LeftEdge)
                cursorShape: Qt.SizeBDiagCursor
                onPressed: win11MenuWindow.startSystemResize(Qt.BottomEdge | Qt.LeftEdge)
                onDoubleClicked: kickoff.resetWin11MenuSize()
            }
            MouseArea {
                anchors { right: parent.right; bottom: parent.bottom }
                width: Math.max(4, win11MenuWindow.rightPadding)
                height: Math.max(4, win11MenuWindow.bottomPadding)
                visible: kickoff.win11ResizeEdgesAllowed(Qt.BottomEdge | Qt.RightEdge)
                cursorShape: Qt.SizeFDiagCursor
                onPressed: win11MenuWindow.startSystemResize(Qt.BottomEdge | Qt.RightEdge)
                onDoubleClicked: kickoff.resetWin11MenuSize()
            }
        }
    }

    // Only exists because the default CompactRepresentation doesn't:
    // - open on drag
    // - allow defining a custom drop handler
    // - expose the ability to show text below or beside the icon
    // TODO remove once it gains those features
    compactRepresentation: Item {
        id: compactRep

        implicitWidth: compactRoot.iconSize
        implicitHeight: compactRoot.iconSize
        Layout.preferredWidth: compactRoot.sizing.preferredWidth
        Layout.preferredHeight: compactRoot.sizing.preferredHeight
        Layout.minimumWidth: Layout.preferredWidth
        Layout.minimumHeight: Layout.preferredHeight

        // Centre anchor for the separate Win11 launcher window. It lives in
        // the compact representation's window (the panel), so the window can
        // be positioned relative to it.
        readonly property Item win11MenuAnchorItem: win11MenuAnchor
        Item {
            id: win11MenuAnchor
            // Transparent/input-less, but stays in the panel window so the
            // popup can be positioned relative to it.
            visible: true
            opacity: 0
            enabled: false
            width: 1
            height: 1
        }

        // The shell reparents this item into its own applet container, so the
        // container only exists from the moment the parent changes.
        onParentChanged: kickoff.syncShellExpandedFrame(compactRep)
        Component.onCompleted: kickoff.syncShellExpandedFrame(compactRep)

        MouseArea {
            id: compactRoot
            anchors.fill: compactRep

            // Taken from DigitalClock to ensure uniform sizing when next to each other
            readonly property bool tooSmall: Plasmoid.formFactor === PlasmaCore.Types.Horizontal && Math.round(2 * (compactRoot.height / 5)) <= Kirigami.Theme.smallFont.pixelSize

        readonly property bool shouldHaveIcon: Plasmoid.formFactor === PlasmaCore.Types.Vertical || Plasmoid.icon !== ""
        readonly property bool shouldHaveLabel: Plasmoid.formFactor !== PlasmaCore.Types.Vertical && Plasmoid.configuration.menuLabel !== ""

        readonly property int iconSize: Kirigami.Units.iconSizes.large

        readonly property var sizing: {
            const displayedIcon = imageFallback.visible ? imageFallback : (buttonIcon.valid ? buttonIcon : buttonIconFallback);

            let impWidth = 0;
            if (shouldHaveIcon) {
                impWidth += displayedIcon.width;
            }
            if (shouldHaveLabel) {
                impWidth += labelTextField.contentWidth + labelTextField.Layout.leftMargin + labelTextField.Layout.rightMargin;
            }
            const impHeight = displayedIcon.height > 0 ? displayedIcon.height : iconSize

            // at least square, but can be wider/taller
            if (kickoff.inPanel) {
                if (kickoff.vertical) {
                    return {
                        preferredWidth: iconSize,
                        preferredHeight: impHeight
                    };
                } else { // horizontal
                    return {
                        preferredWidth: impWidth,
                        preferredHeight: iconSize
                    };
                }
            } else {
                return {
                    preferredWidth: impWidth,
                    preferredHeight: Kirigami.Units.iconSizes.small,
                };
            }
        }

        hoverEnabled: true

        // Same press depth as the taskbar icons (Task.qml pressDownAnim):
        // 0.85 on the way down, 1.0 on the way back. The old Fluent-only 0.96
        // made the launcher dip far less than the tasks beside it.
        readonly property real pressScaleTarget: 0.85

        transform: [
            Scale {
                id: pressScale
                origin.x: compactRoot.width / 2
                origin.y: compactRoot.height / 2
            },
            Translate {
                y: (Plasmoid.configuration.hoverEffect && compactRoot.containsMouse) ? -3 : 0
                Behavior on y {
                    NumberAnimation { duration: 120; easing.type: Easing.OutQuad }
                }
            }
        ]

        property bool wasExpanded

        Accessible.name: Plasmoid.title
        Accessible.role: Accessible.Button

         onPressed: {
            wasExpanded = kickoff.menuOpen;
            pressDown.start();
         }
         onReleased: pressUp.start()
         onCanceled: pressUp.start()
         onClicked: {
            if (wasExpanded) {
                kickoff.closeMenu();
            } else {
                kickoff.openMenu();
            }
        }

        ParallelAnimation {
            id: pressDown
            NumberAnimation { target: pressScale; property: "xScale"; to: compactRoot.pressScaleTarget; duration: 80 * kickoff.animMul; easing.type: Easing.OutQuad }
            NumberAnimation { target: pressScale; property: "yScale"; to: compactRoot.pressScaleTarget; duration: 80 * kickoff.animMul; easing.type: Easing.OutQuad }
        }
        ParallelAnimation {
            id: pressUp
            NumberAnimation { target: pressScale; property: "xScale"; to: 1.0; duration: 250 * kickoff.animMul; easing.type: Easing.OutBack }
            NumberAnimation { target: pressScale; property: "yScale"; to: 1.0; duration: 250 * kickoff.animMul; easing.type: Easing.OutBack }
        }

        DropArea {
            id: compactDragArea
            anchors.fill: parent
            onEntered: drag => {
                if (drag.hasUrls) {
                    expandOnDragTimer.start()
                }
            }
            onExited: expandOnDragTimer.stop()
        }

        Timer {
            id: expandOnDragTimer
            // this is an interaction and not an animation, so we want it as a constant
            interval: 250
            onTriggered: kickoff.openMenu()
        }

        RowLayout {
            id: iconLabelRow
            anchors.fill: parent
            spacing: 0

             Kirigami.Icon {
                id: buttonIcon

                Layout.fillWidth: kickoff.vertical
                Layout.fillHeight: !kickoff.vertical
                Layout.preferredWidth: kickoff.vertical ? -1 : height / (implicitHeight / implicitWidth)
                Layout.preferredHeight: !kickoff.vertical ? -1 : width * (implicitHeight / implicitWidth)
                Layout.maximumHeight: Kirigami.Units.iconSizes.huge
                Layout.maximumWidth: Kirigami.Units.iconSizes.huge
                Layout.alignment: Qt.AlignVCenter | Qt.AlignHCenter
                source: Tools.iconOrDefault(Plasmoid.formFactor, Plasmoid.icon)
                active: Plasmoid.configuration.useThemeDecorations && (compactRoot.containsMouse || compactDragArea.containsDrag)
                roundToIconSize: implicitHeight === implicitWidth
                visible: valid && !imageFallback.visible
            }

            Kirigami.Icon {
                id: buttonIconFallback
                // fallback is assumed to be square
                Layout.fillWidth: kickoff.vertical
                Layout.fillHeight: !kickoff.vertical
                Layout.preferredWidth: kickoff.vertical ? -1 : height
                Layout.preferredHeight: !kickoff.vertical ? -1 : width
                Layout.alignment: Qt.AlignVCenter | Qt.AlignHCenter

                source: buttonIcon.valid ? null : Tools.defaultIconName
                active: Plasmoid.configuration.useThemeDecorations && (compactRoot.containsMouse || compactDragArea.containsDrag)
                visible: !buttonIcon.valid && Plasmoid.icon !== "" && !imageFallback.visible
            }

            Image {
                id: imageFallback

                readonly property bool nonSquareImage: sourceSize.width != sourceSize.height

                visible: nonSquareImage && status == Image.Ready
                source: Plasmoid.icon.startsWith("/") ? "file:" + Plasmoid.icon.split("/").map(encodeURIComponent).join("/") : ""

                Layout.fillWidth: kickoff.vertical
                Layout.fillHeight: !kickoff.vertical
                Layout.preferredWidth: kickoff.vertical ? -1 : height / (implicitHeight / implicitWidth)
                Layout.preferredHeight: !kickoff.vertical ? -1 : width * (implicitHeight / implicitWidth)
                Layout.maximumHeight: kickoff.vertical ? -1 : Kirigami.Units.iconSizes.huge
                Layout.maximumWidth: kickoff.vertical ? Kirigami.Units.iconSizes.huge : -1
                Layout.alignment: Qt.AlignVCenter | Qt.AlignHCenter
                fillMode: Image.PreserveAspectFit
                mipmap: true
            }

            PC3.Label {
                id: labelTextField

                Layout.fillHeight: true
                Layout.leftMargin: Kirigami.Units.smallSpacing
                Layout.rightMargin: Kirigami.Units.smallSpacing

                text: Plasmoid.configuration.menuLabel
                textFormat: Text.StyledText
                horizontalAlignment: Text.AlignLeft
                verticalAlignment: Text.AlignVCenter
                wrapMode: Text.NoWrap
                fontSizeMode: Text.VerticalFit
                font.pixelSize: compactRoot.tooSmall ? Kirigami.Theme.defaultFont.pixelSize : Kirigami.Units.iconSizes.roundedIconSize(Kirigami.Units.gridUnit * 2)
                minimumPointSize: Kirigami.Theme.smallFont.pointSize
                visible: compactRoot.shouldHaveLabel
            }
        }
        }

        // Custom highlight background (declared AFTER compactRoot so its
        // width/height bindings resolve reliably; does not inherit the
        // icon's hover/press transforms).
        Rectangle {
            id: launcherHighlight
            z: -1
            anchors.centerIn: compactRep
            // Match the taskbar masks exactly, not just in proportion: both are
            // a square scaled from the panel thickness by the same
            // `highlightScale` ratio (Tools.highlightRatio). The old base was
            // min(compactRep.width, height) = Kirigami's large icon size, so on
            // a taller panel the launcher mask came out visibly smaller than
            // the task mask beside it. Using the panel-thickness edge fixes
            // that. Whole-block highlight (icon + menu label) is not relevant
            // here: the launcher has no resizable task label to cover.
            readonly property real panelThickness: kickoff.vertical ? compactRep.width : compactRep.height
            width: panelThickness * Tools.highlightRatio(Plasmoid.configuration.highlightScale)
            height: width
            visible: Plasmoid.configuration.useCustomDecorations && Plasmoid.configuration.useHighlight
            readonly property real maskOpacity: Tools.highlightOpacity(
                kickoff.darkTheme,
                Plasmoid.configuration.highlightOpacityDark,
                Plasmoid.configuration.highlightOpacityLight)
            color: "white"
            radius: {
                switch (Plasmoid.configuration.highlightShape) {
                case 1: return 0; // Rectangle
                case 2: return width / 2; // Circle
                default: return Kirigami.Units.smallSpacing; // Rounded Rectangle
                }
            }
            layer.enabled: true
            layer.effect: MultiEffect {
                shadowEnabled: true
                shadowColor: "black"
                shadowOpacity: 0.15
                shadowBlur: 0.15
                shadowVerticalOffset: 1
                shadowHorizontalOffset: 0
            }
            // Same recipe as the taskbar mask: the whole Rectangle (fill and
            // shadow) fades to the configured opacity, not just the fill alpha.
            opacity: (compactRoot.containsMouse || kickoff.menuOpen) ? maskOpacity : 0
            Behavior on opacity {
                NumberAnimation { duration: 80 * kickoff.animMul; easing.type: Easing.OutQuad }
            }
        }
    }

    Kicker.ProcessRunner {
        id: processRunner
    }

    // Global shortcuts (Super / Alt+F1) emit Plasmoid.activated(). In the
    // separate Win11 window mode the shell's AppletPopup is deliberately empty
    // (see emptyRepresentationComponent), so we disabled Plasma's automatic
    // expanded toggle there (see onSeparateWin11MenuChanged) and drive the real
    // menu window straight from this signal. Classic mode keeps Plasma's native
    // behaviour, so skip it here.
    // The global shortcut emits Plasmoid.activated() (a Plasma::Applet signal),
    // so this Connections must target the Plasmoid attached property.
    Connections {
        target: Plasmoid
        function onActivated(): void {
            if (!kickoff.separateWin11Menu) {
                return;
            }
            if (kickoff.menuOpen) {
                kickoff.closeMenu();
            } else {
                kickoff.openMenu();
            }
        }
    }

    // `expanded` lives on the PlasmoidItem root (kickoff), not on Plasmoid.
    // Whatever toggles it (framework default on global shortcut, stale state),
    // the shell AppletPopup is an empty Item in this mode and must never show —
    // otherwise it steals focus and the real window auto-closes on deactivate.
    Connections {
        target: kickoff
        function onExpandedChanged(): void {
            if (kickoff.separateWin11Menu && kickoff.expanded) {
                kickoff.expanded = false;
            }
        }
    }

    Plasmoid.contextualActions: [
        PlasmaCore.Action {
            text: i18nc("@action:inmenu launches kmenuedit", "Edit Applications…") // qmllint disable unqualified
            icon.name: "kmenuedit"
            visible: Plasmoid.immutability !== PlasmaCore.Types.SystemImmutable
            onTriggered: processRunner.runMenuEditor()
        }
    ]

    Component.onCompleted: {
        kickoff.activationTogglesExpanded = !kickoff.separateWin11Menu
        // Clear any stale expanded/empty-popup state left over from a previous
        // setup so the shell popup can't shadow the real Win11 window.
        if (separateWin11Menu) {
            kickoff.expanded = false;
        }
        win11ResizeOverlay = win11ResizeOverlayComponent.createObject(win11MenuWindow.contentItem)
    }
} // root
