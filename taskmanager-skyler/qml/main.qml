/*
    SPDX-FileCopyrightText: 2012-2016 Eike Hein <hein@kde.org>

    SPDX-License-Identifier: GPL-2.0-or-later
*/
pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Effects

import org.kde.plasma.plasmoid
import org.kde.plasma.components as PlasmaComponents3
import org.kde.plasma.core as PlasmaCore
import org.kde.ksvg as KSvg
import org.kde.plasma.private.mpris as Mpris
import org.kde.kirigami as Kirigami

import org.kde.plasma.workspace.trianglemousefilter

import org.kde.taskmanager as TaskManager
import plasma.applet.org.kde.plasma.taskmanager.skyler as TaskManagerApplet
import org.kde.plasma.workspace.dbus as DBus

PlasmoidItem {
    id: tasks

    clip: false

    // For making a bottom to top layout since qml flow can't do that.
    // We just hang the task manager upside down to achieve that.
    // This mirrors the tasks and group dialog as well, so we un-rotate them
    // to fix that (see Task.qml and GroupDialog.qml).
    rotation: Plasmoid.configuration.reverseMode && Plasmoid.formFactor === PlasmaCore.Types.Vertical ? 180 : 0

    readonly property bool shouldShrinkToZero: tasksModel.count === 0
    readonly property bool vertical: Plasmoid.formFactor === PlasmaCore.Types.Vertical
    readonly property bool iconsOnly: Plasmoid.pluginName === "org.kde.plasma.icontasks.skyler"

    property Task toolTipOpenedByClick
    property Task toolTipAreaItem
    // Shared state for the preview popup: whether any task tooltip is open,
    // which task's content is currently in it, and whether that content is a
    // Win11 window preview (only window-to-window switches animate).
    property bool toolTipVisible: false
    property Task lastToolTipTask: null
    property bool lastToolTipWasPreview: false

    readonly property Component contextMenuComponent: Qt.createComponent("ContextMenu.qml")
    readonly property Component pulseAudioComponent: Qt.createComponent("PulseAudio.qml")

    property alias taskList: taskList
    // Anchor the Win11 preview popup follows; moved (and animated) to the
    // hovered task so the whole popup slides between tasks.
    property alias tooltipPositionAnchor: tooltipAnchor

    preferredRepresentation: fullRepresentation

    Plasmoid.constraintHints: Plasmoid.CanFillArea

    Plasmoid.onUserConfiguringChanged: {
        if (Plasmoid.userConfiguring && groupDialog !== null) {
            groupDialog.visible = false;
        }
    }

    Layout.fillWidth: vertical ? true : Plasmoid.configuration.fill
    Layout.fillHeight: !vertical ? true : Plasmoid.configuration.fill
    Layout.minimumWidth: {
        if (shouldShrinkToZero) {
            return Kirigami.Units.gridUnit; // For edit mode
        }
        return vertical ? 0 : TaskManagerApplet.LayoutMetrics.preferredMinWidth();
    }
    Layout.minimumHeight: {
        if (shouldShrinkToZero) {
            return Kirigami.Units.gridUnit; // For edit mode
        }
        return !vertical ? 0 : TaskManagerApplet.LayoutMetrics.preferredMinHeight();
    }

//BEGIN TODO: this is not precise enough: launchers are smaller than full tasks
    Layout.preferredWidth: {
        if (shouldShrinkToZero) {
            return 0.01;
        }
        if (vertical) {
            return Kirigami.Units.gridUnit * 10;
        }
        return taskList.Layout.maximumWidth
    }
    Layout.preferredHeight: {
        if (shouldShrinkToZero) {
            return 0.01;
        }
        if (vertical) {
            return taskList.Layout.maximumHeight
        }
        return Kirigami.Units.gridUnit * 2;
    }
//END TODO

    property Item dragSource
    // Ported from plasma-desktop f579c260: remember the highlighted window set so
    // a late hover-leave cannot cancel a newer hover's highlight.
    property var hoveredWinIds

    signal requestLayout

    onDragSourceChanged: {
        if (dragSource === null) {
            tasksModel.syncLaunchers();
        }
    }

    function windowsHovered(winIds: var, hovered: bool): DBus.DBusPendingReply {
        if (!Plasmoid.configuration.highlightWindows) {
            return;
        }
        // Ported from plasma-desktop f579c260: if the leave event arrives after
        // something else was already hovered, don't cancel the new highlight.
        if (!hovered && !(winIds.every(winId => hoveredWinIds?.includes(winId) ?? false) &&
                          (hoveredWinIds?.length ?? 0) === winIds.length)) {
            return;
        }
        hoveredWinIds = winIds

        return DBus.SessionBus.asyncCall({service: "org.kde.KWin.HighlightWindow", path: "/org/kde/KWin/HighlightWindow", iface: "org.kde.KWin.HighlightWindow", member: "highlightWindows", arguments: [hovered ? winIds : []], signature: "(as)"});
    }

    function cancelHighlightWindows(): DBus.DBusPendingReply {
        return DBus.SessionBus.asyncCall({service: "org.kde.KWin.HighlightWindow", path: "/org/kde/KWin/HighlightWindow", iface: "org.kde.KWin.HighlightWindow", member: "highlightWindows", arguments: [[]], signature: "(as)"});
    }

    function activateWindowView(winIds: var): DBus.DBusPendingReply {
        if (!effectWatcher.registered) {
            return;
        }
        cancelHighlightWindows();
        return DBus.SessionBus.asyncCall({service: "org.kde.KWin.Effect.WindowView1", path: "/org/kde/KWin/Effect/WindowView1", iface: "org.kde.KWin.Effect.WindowView1", member: "activate", arguments: [winIds.map(s => String(s))], signature: "(as)"});
    }

    function publishIconGeometries(taskItems: /*list<Item>*/var): void {
        if (TaskManagerApplet.TaskTools.taskManagerInstanceCount >= 2) {
            return;
        }
        for (let i = 0; i < taskItems.length - 1; ++i) {
            const task = taskItems[i];

            if (!task.model.IsLauncher && !task.model.IsStartup) {
                tasksModel.requestPublishDelegateGeometry(tasksModel.makeModelIndex(task.index),
                    backend.globalRect(task), task);
            }
        }
    }

    // Move the anchor the Win11 preview popup follows. With a preview already
    // open the anchor (and therefore the popup) slides to the new task;
    // otherwise it is placed there directly.
    function moveTooltipAnchor(task: Task, animate: bool): void {
        if (!task) {
            return;
        }
        const p = task.mapToItem(tooltipContentRoot, 0, 0);
        tooltipAnchor.height = task.height;
        tooltipAnchorAnim.stop();
        tooltipAnchorYAnim.stop();
        tooltipAnchorWidthAnim.stop();
        if (!animate) {
            // Pinned apps, the first preview, and anything without a window
            // just appear at the new task; only window-to-window previews slide.
            tooltipAnchor.x = p.x;
            tooltipAnchor.y = p.y;
            tooltipAnchor.width = task.width;
        } else {
            // Animate both edges (x + width) and the vertical position. The
            // center (x + width/2), the popup width and y move with the same
            // curve, so the window travels with the task.
            tooltipAnchorAnim.to = p.x;
            tooltipAnchorAnim.start();
            tooltipAnchorYAnim.to = p.y;
            tooltipAnchorYAnim.start();
            tooltipAnchorWidthAnim.to = task.width;
            tooltipAnchorWidthAnim.start();
        }
    }

    // Animation speed multiplier (shared with Task.qml via TaskTools.js)
    readonly property real animMul: TaskManagerApplet.TaskTools.animationMultiplier(Plasmoid.configuration.animationSpeed)

    readonly property TaskManager.TasksModel tasksModel: TaskManager.TasksModel {
        id: tasksModel

        readonly property int logicalLauncherCount: {
            if (Plasmoid.configuration.separateLaunchers) {
                return launcherCount;
            }

            let startupsWithLaunchers = 0;

            for (let i = 0; i < taskRepeater.count; ++i) {
                const item = taskRepeater.itemAt(i) as Task;

                // During destruction required properties such as item.model can go null for a while,
                // so in paths that can trigger on those moments, they need to be guarded
                if (item?.model?.IsStartup && item.model.HasLauncher) {
                    ++startupsWithLaunchers;
                }
            }

            return launcherCount + startupsWithLaunchers;
        }

        screenGeometry: Plasmoid.containment.screenGeometry
        activity: activityInfo.currentActivity

        filterByScreen: Plasmoid.configuration.showOnlyCurrentScreen
        filterByActivity: Plasmoid.configuration.showOnlyCurrentActivity
        filterNotMinimized: Plasmoid.configuration.showOnlyMinimized

        hideActivatedLaunchers: tasks.iconsOnly || Plasmoid.configuration.hideLauncherOnStart
        sortMode: sortModeEnumValue(Plasmoid.configuration.sortingStrategy)
        launchInPlace: tasks.iconsOnly && Plasmoid.configuration.sortingStrategy === 1
        separateLaunchers: {
            if (!tasks.iconsOnly && !Plasmoid.configuration.separateLaunchers
                && Plasmoid.configuration.sortingStrategy === 1) {
                return false;
            }

            return true;
        }

        groupMode: groupModeEnumValue(Plasmoid.configuration.groupingStrategy)
        groupInline: !Plasmoid.configuration.groupPopups && !tasks.iconsOnly
        groupingWindowTasksThreshold: (Plasmoid.configuration.onlyGroupWhenFull && !tasks.iconsOnly
            ? TaskManagerApplet.LayoutMetrics.optimumCapacity(tasks.width, tasks.height) + 1 : -1)

        onLauncherListChanged: {
            Plasmoid.configuration.launchers = launcherList;
        }

        onGroupingAppIdBlacklistChanged: {
            Plasmoid.configuration.groupingAppIdBlacklist = groupingAppIdBlacklist;
        }

        onGroupingLauncherUrlBlacklistChanged: {
            Plasmoid.configuration.groupingLauncherUrlBlacklist = groupingLauncherUrlBlacklist;
        }

        function sortModeEnumValue(index: int): /*TaskManager.TasksModel.SortMode*/ int {
            switch (index) {
            case 0:
                return TaskManager.TasksModel.SortDisabled;
            case 1:
                return TaskManager.TasksModel.SortManual;
            case 2:
                return TaskManager.TasksModel.SortAlpha;
            case 3:
                return TaskManager.TasksModel.SortVirtualDesktop;
            case 4:
                return TaskManager.TasksModel.SortActivity;
            // 5 is SortLastActivated, skipped
            case 6:
                return TaskManager.TasksModel.SortWindowPositionHorizontal;
            default:
                return TaskManager.TasksModel.SortDisabled;
            }
        }

        function groupModeEnumValue(index: int): /*TaskManager.TasksModel.GroupMode*/ int {
            switch (index) {
            case 0:
                return TaskManager.TasksModel.GroupDisabled;
            case 1:
                return TaskManager.TasksModel.GroupApplications;
            }
        }

        Component.onCompleted: {
            launcherList = Plasmoid.configuration.launchers;
            groupingAppIdBlacklist = Plasmoid.configuration.groupingAppIdBlacklist;
            groupingLauncherUrlBlacklist = Plasmoid.configuration.groupingLauncherUrlBlacklist;

            // Only hook up view only after the above churn is done.
            taskRepeater.model = tasksModel;
        }
    }

    readonly property TaskManagerApplet.Backend backend: TaskManagerApplet.Backend {
        // Distinct id: reusing the property name as the object id makes the
        // identifier ambiguous when passed to createObject() as an initial
        // property, which then fails with "Could not set initial property
        // backend" and leaves every context menu without a backend.
        id: backendInstance

        onAddLauncher: url => {
            tasks.addLauncher(url);
        }
    }

    DBus.DBusServiceWatcher {
        id: effectWatcher
        busType: DBus.BusType.Session
        watchedService: "org.kde.KWin.Effect.WindowView1"
    }

    readonly property Component taskInitComponent: Component {
        Timer {
            interval: 200
            running: true

            onTriggered: {
                const task = parent as Task;
                if (task) {
                    tasks.tasksModel.requestPublishDelegateGeometry(task.modelIndex(), tasks.backend.globalRect(task), task);
                }
                destroy();
            }
        }
    }

    Connections {
        target: Plasmoid

        function onLocationChanged(): void {
            if (TaskManagerApplet.TaskTools.taskManagerInstanceCount >= 2) {
                return;
            }
            // This is on a timer because the panel may not have
            // settled into position yet when the location prop-
            // erty updates.
            iconGeometryTimer.start();
        }
    }

    Connections {
        target: Plasmoid.containment

        function onScreenGeometryChanged(): void {
            iconGeometryTimer.start();
        }
    }

    // Intercept model row removals BEFORE the Repeater destroys the delegate,
    // so we can create ghost exit animations that outlive the Task delegate.
    // This is the primary mechanism for:
    //   - Non-pinned last-window-close → exit animation (slide + fade, 500ms)
    //   - Pinned last-window-close     → exit animation, then launcher reappears
    // Grouped entry removals happen in TaskGroupingProxyModel::sourceRowsAboutToBeRemoved,
    // which directly calls beginRemoveRows without a prior ChildCount dataChanged.
    Connections {
        target: tasksModel

        function onRowsAboutToBeRemoved(parent: var, first: int, last: int): void {
            // Ignore removals of group children (parent.valid == true);
            // those keep the parent delegate alive and ChildCount fires instead.
            if (parent && parent.valid) {
                return;
            }

            for (var i = first; i <= last; i++) {
                var task = taskRepeater.itemAt(i);
                // Skip launcher window removals — the delegate gets recreated
                // and launcherReappearAnim handles the visual.
                // use HasLauncher (not IsLauncher) — the row has a running window
                // so IsLauncher is false even for pinned launcher windows.
                if (task && task.model && task.model.IsWindow && !task.model.HasLauncher) {
                    // Use task.closingDecoration (stored QVariant) instead of
                    // model.decoration which is unreliable during removal.
                    tasks.createClosingAnimation(
                        task.closingDecoration, task, task.width, task.height
                    );
                }
            }
        }
    }

    Mpris.Mpris2Model {
        id: mpris2Source
    }

    Item {
        id: tooltipContentRoot
        anchors.fill: parent

        // Hidden anchor for the preview popup. PopupPlasmaWindow only reads
        // its scene geometry, so animating x moves the whole popup.
        Item {
            id: tooltipAnchor
            // Transparent and input-less, but stays in the window so
            // PopupPlasmaWindow can map it to scene coordinates.
            visible: true
            opacity: 0
            enabled: false
            width: 0
            height: 0
        }

        NumberAnimation {
            id: tooltipAnchorAnim
            target: tooltipAnchor
            property: "x"
            duration: 200 * tasks.animMul
            easing.type: Easing.OutCubic
        }

        NumberAnimation {
            id: tooltipAnchorYAnim
            target: tooltipAnchor
            property: "y"
            duration: 200 * tasks.animMul
            easing.type: Easing.OutCubic
        }

        NumberAnimation {
            id: tooltipAnchorWidthAnim
            target: tooltipAnchor
            property: "width"
            duration: 200 * tasks.animMul
            easing.type: Easing.OutCubic
        }

        TaskManager.VirtualDesktopInfo {
            id: virtualDesktopInfo
        }

        TaskManager.ActivityInfo {
            id: activityInfo
            readonly property string nullUuid: "00000000-0000-0000-0000-000000000000"
        }

        Loader {
            id: pulseAudio
            sourceComponent: tasks.pulseAudioComponent
            active: tasks.pulseAudioComponent.status === Component.Ready
        }

        Timer {
            id: iconGeometryTimer

            interval: 500
            repeat: false

            onTriggered: {
                tasks.publishIconGeometries(taskList.children, tasks);
            }
        }

        Binding {
            target: Plasmoid
            property: "status"
            value: (tasksModel.anyTaskDemandsAttention && Plasmoid.configuration.unhideOnAttention
                ? PlasmaCore.Types.NeedsAttentionStatus : PlasmaCore.Types.PassiveStatus)
            restoreMode: Binding.RestoreBinding
        }

        Connections {
            target: Plasmoid.configuration

            function onLaunchersChanged(): void {
                tasksModel.launcherList = Plasmoid.configuration.launchers
            }
            function onGroupingAppIdBlacklistChanged(): void {
                tasksModel.groupingAppIdBlacklist = Plasmoid.configuration.groupingAppIdBlacklist;
            }
            function onGroupingLauncherUrlBlacklistChanged(): void {
                tasksModel.groupingLauncherUrlBlacklist = Plasmoid.configuration.groupingLauncherUrlBlacklist;
            }
        }

        Component {
            id: busyIndicator
            PlasmaComponents3.BusyIndicator {}
        }
        Item {
            id: dragHelper

            Drag.dragType: Drag.Automatic
            Drag.supportedActions: Qt.CopyAction | Qt.MoveAction | Qt.LinkAction
            Drag.onDragFinished: dropAction => {
                tasks.dragSource = null;
            }
        }

        KSvg.FrameSvgItem {
            id: taskFrame

            visible: false

            imagePath: "widgets/tasks"
            prefix: TaskManagerApplet.TaskTools.taskPrefix("normal", Plasmoid.location)
        }

        MouseHandler {
            id: mouseHandler

            anchors.fill: parent

            target: taskList

            onUrlsDropped: (urls, position) => {
                // If all dropped URLs point to application desktop files, we'll add a launcher for each of them.
                const createLaunchers = urls.every(item => tasks.backend.isApplication(item));

                if (createLaunchers) {
                    // Drop several files in a row, each after the previous one.
                    // With no hovered task (-1) keep appending at the end.
                    let i = 0;
                    urls.forEach(item => addLauncher(item, position >= 0 ? position + i++ : -1));
                    return;
                }

                if (!hoveredItem) {
                    return;
                }

                // Otherwise we'll just start a new instance of the application with the URLs as argument,
                // as you probably don't expect some of your files to open in the app and others to spawn launchers.
                tasksModel.requestOpenUrls((hoveredItem as Task).modelIndex(), urls);
            }
        }

        ToolTipDelegate {
            id: openWindowToolTipDelegate
            visible: false
        }

        ToolTipDelegate {
            id: pinnedAppToolTipDelegate
            visible: false
        }

        // Windows 11 style preview cards, used instead of openWindowToolTipDelegate
        // when the `win11PreviewCards` option is enabled. Kept as a separate
        // delegate so the stock tooltip stays untouched when the option is off.
        ToolTipDelegateWin11 {
            id: win11ToolTipDelegate
            visible: false
        }

        TriangleMouseFilter {
            id: tmf
            filterTimeOut: 300
            active: tasks.toolTipAreaItem && tasks.toolTipAreaItem.toolTipOpen
            blockFirstEnter: false

            edge: {
                switch (Plasmoid.location) {
                case PlasmaCore.Types.BottomEdge:
                    return Qt.TopEdge;
                case PlasmaCore.Types.TopEdge:
                    return Qt.BottomEdge;
                case PlasmaCore.Types.LeftEdge:
                    return Qt.RightEdge;
                case PlasmaCore.Types.RightEdge:
                    return Qt.LeftEdge;
                default:
                    return Qt.TopEdge;
                }
            }

            LayoutMirroring.enabled: tasks.shouldBeMirrored(Plasmoid.configuration.reverseMode, Application.layoutDirection, tasks.vertical)
            anchors {
                left: parent.left
                top: parent.top
            }

            height: taskList.height
            width: taskList.width

            TaskList {
                id: taskList

                LayoutMirroring.enabled: tasks.shouldBeMirrored(Plasmoid.configuration.reverseMode, Application.layoutDirection, tasks.vertical)
                anchors {
                    left: parent.left
                    top: parent.top
                }

                count: tasksModel.count

                readonly property real widthOccupation: taskRepeater.count / columns
                readonly property real heightOccupation: taskRepeater.count / rows

                Layout.maximumWidth: {
                    const totalMaxWidth = children.reduce((accumulator, child) => {
                            if (!isFinite(child.Layout.maximumWidth)) {
                                return accumulator;
                            }
                            return accumulator + child.Layout.maximumWidth
                        }, 0);
                    return Math.round(totalMaxWidth / widthOccupation);
                }
                Layout.maximumHeight: {
                    const totalMaxHeight = children.reduce((accumulator, child) => {
                            if (!isFinite(child.Layout.maximumHeight)) {
                                return accumulator;
                            }
                            return accumulator + child.Layout.maximumHeight
                        }, 0);
                    return Math.round(totalMaxHeight / heightOccupation);
                }
                width: {
                    if (tasks.shouldShrinkToZero) {
                        return 0;
                    }
                    if (tasks.vertical) {
                        return tasks.width * Math.min(1, widthOccupation);
                    } else {
                        return Math.min(tasks.width, Layout.maximumWidth);
                    }
                }
                height: {
                    if (tasks.shouldShrinkToZero) {
                        return 0;
                    }
                    if (tasks.vertical) {
                        return Math.min(tasks.height, Layout.maximumHeight);
                    } else {
                        return tasks.height * Math.min(1, heightOccupation);
                    }
                }

                flow: {
                    if (tasks.vertical) {
                        return Plasmoid.configuration.forceStripes ? Grid.LeftToRight : Grid.TopToBottom
                    }
                    return Plasmoid.configuration.forceStripes ? Grid.TopToBottom : Grid.LeftToRight
                }

                onAnimatingChanged: {
                    if (!animating) {
                        tasks.publishIconGeometries(children, tasks);
                    }
                }

                Repeater {
                    id: taskRepeater

                    delegate: Task {
                        tasksRoot: tasks
                    }
                }

            }

            // Overlay for window-close exit animations (ghost icons that outlive delegates)
            Item {
                id: _exitAnimationLayer
                anchors.fill: parent
                visible: true
                z: 999
            }
        }
    }

    // Component for creating temporary animation ghost icons.
    // Uses an Item wrapper with iconValue so the QVariant(QIcon) from
    // model.decoration can be passed through a QML property binding
    // (Kirigami.Icon handles QIcon correctly when set through bindings).
    Component {
        id: ghostComponent
        Item {
            property var iconValue: null
            // Matches the visual scale applied to the live icon in Task.qml
            // (iconScale config × hover enlargement), so the ghost does not
            // appear larger/smaller than the icon it replaces.
            property real iconScaleMul: 1.0
            Kirigami.Icon {
                anchors.fill: parent
                source: parent.iconValue
                active: true
                enabled: true
                opacity: 1.0
                z: 999
            }
            transform: Scale {
                origin.x: width / 2
                origin.y: height / 2
                xScale: iconScaleMul
                yScale: iconScaleMul
            }
        }
    }

    // Pre-defined exit animation template — uses properties to avoid
    // Qt.createQmlObject scope issues with JS local variables.
    // speedMul scales durations to match the user's animation speed setting.
    Component {
        id: ghostExitAnimComponent
        SequentialAnimation {
            id: ghostExitAnim
            // Configured dynamically via createObject() properties.
            property Item targetItem: null
            property real targetStartY: 0
            property real targetSlide: 50
            property real speedMul: 1.0

            ParallelAnimation {
                NumberAnimation {
                    target: ghostExitAnim.targetItem
                    property: "opacity"
                    to: 0
                    duration: 150 * ghostExitAnim.speedMul
                    easing.type: Easing.InQuad
                }
                NumberAnimation {
                    target: ghostExitAnim.targetItem
                    property: "y"
                    to: ghostExitAnim.targetStartY + ghostExitAnim.targetSlide
                    duration: 150 * ghostExitAnim.speedMul
                    easing.type: Easing.InQuad
                }
            }
            ScriptAction {
                script: {
                    if (ghostExitAnim.targetItem) {
                        ghostExitAnim.targetItem.destroy();
                    }
                }
            }
        }
    }

    // Launcher bounce ghost component: clean single bounce, no opacity fade.
    // Total duration matches exitAnim (200ms base) so rate setting scales consistently.
    Component {
        id: ghostBounceAnimComponent
        SequentialAnimation {
            id: ghostBounceAnim
            property Item targetItem: null
            property real speedMul: 1.0

            ParallelAnimation {
                NumberAnimation {
                    target: ghostBounceAnim.targetItem
                    property: "y"
                    to: 6
                    duration: 80 * ghostBounceAnim.speedMul
                    easing.type: Easing.InQuad
                }
            }
            ParallelAnimation {
                NumberAnimation {
                    target: ghostBounceAnim.targetItem
                    property: "y"
                    to: 0
                    duration: 120 * ghostBounceAnim.speedMul
                    easing.type: Easing.OutQuad
                }
            }
            ScriptAction {
                script: {
                    if (ghostBounceAnim.targetItem) {
                        ghostBounceAnim.targetItem.destroy();
                    }
                }
            }
        }
    }

    // Creates a temporary ghost icon that plays the exit animation independently.
    // originItem: the Task delegate calling this function (for coordinate mapping).
    // iconSource should be task.closingDecoration (a stored QVariant/QIcon).
    function createClosingAnimation(iconSource: var, originItem: Item, ghostW: real, ghostH: real): void {
        if (!originItem) {
            return;
        }
        var isLauncher = originItem && originItem.closingIsLauncher;
        // Use iconBox's real geometry when available (Task.qml exposes it);
        // otherwise fall back to the delegate size passed by the caller.
        var localX = originItem.closingX !== undefined ? originItem.closingX : 0;
        var localY = originItem.closingY !== undefined ? originItem.closingY : 0;
        var w = originItem.closingWidth !== undefined ? originItem.closingWidth : ghostW;
        var h = originItem.closingHeight !== undefined ? originItem.closingHeight : ghostH;
        var pos = originItem.mapToItem(_exitAnimationLayer, localX, localY);
        // Reproduce the live icon's visual scale so the ghost matches its size.
        var iconScaleMul = Plasmoid.configuration.iconScale / 100.0;
        if (Plasmoid.configuration.hoverEffect && originItem && originItem.containsMouse) {
            iconScaleMul *= 1.10;
        }
        // Pass iconSource as iconValue to the ghost Item; the internal
        // Kirigami.Icon uses source: parent.iconValue binding to resolve it.
        var ghost = ghostComponent.createObject(_exitAnimationLayer, {
            iconValue: iconSource,
            x: pos.x,
            y: pos.y,
            width: w,
            height: h,
            iconScaleMul: iconScaleMul
        });

        if (isLauncher) {
            // Launcher: bounce ghost (no opacity fade), launcherReappearAnim handles the
            // re-entry bounce. This replaces the generic slide+fade ghost.
            var bounce = ghostBounceAnimComponent.createObject(ghost, {
                targetItem: ghost,
                speedMul: originItem.animMul || 1.0
            });
            bounce.start();
        } else {
            // Normal: slide + fade ghost (existing behavior).
            var anim = ghostExitAnimComponent.createObject(ghost, {
                targetItem: ghost,
                targetStartY: ghost.y,
                targetSlide: 50,
                speedMul: originItem.animMul || 1.0
            });
            anim.start();
        }
    }

    readonly property Component groupDialogComponent: Qt.createComponent("GroupDialog.qml")
    property GroupDialog groupDialog

    readonly property bool supportsLaunchers: true

    function hasLauncher(url: url): bool {
        return tasksModel.launcherPosition(url) !== -1;
    }

    // Ported from plasma-desktop MR !4259 (Christoph Wolk, GPL-2.0-or-later):
    // when a launcher is dropped on the taskbar, pin it at the drop position.
    function addLauncher(url: url, position = -1): void {
        if (Plasmoid.immutability === PlasmaCore.Types.SystemImmutable) {
            return;
        }

        const result = tasksModel.requestAddLauncher(url);
        if (!result) {
            return; // could not be added for some reason
        }
        if (position >= 0) {
            let newLauncherPosition = tasksModel.launcherPosition(url);
            if (newLauncherPosition === -1) {
                // The URL may have been rewritten (symlinks), so it landed at
                // the end instead. launcherList, not launcherCount!
                newLauncherPosition = tasksModel.launcherList.length - 1;
            }
            tasksModel.move(newLauncherPosition, position);
            tasksModel.syncLaunchers();
        }
    }

    function removeLauncher(url: url): void {
        if (Plasmoid.immutability !== PlasmaCore.Types.SystemImmutable) {
            tasksModel.requestRemoveLauncher(url);
        }
    }

    // This is called by plasmashell in response to a Meta+number shortcut.
    // TODO: Change type to int
    function activateTaskAtIndex(index: var): void {
        if (typeof index !== "number") {
            return;
        }

        const task = taskRepeater.itemAt(index) as Task;
        if (task) {
            TaskManagerApplet.TaskTools.activateTask(task.modelIndex(), task.model, null, task, Plasmoid, this, effectWatcher.registered);
        }
    }

    function createContextMenu(rootTask, modelIndex, args = {}) {
        // `backend` is deliberately NOT passed as an initial property: doing
        // so intermittently fails to apply ("Could not set initial property
        // backend"), and because it is a required property that makes the
        // whole createObject() return null. Assign it after creation instead.
        const initialArgs = Object.assign(args, {
            visualParent: rootTask,
            modelIndex,
            mpris2Source,
        });
        const menu = contextMenuComponent.createObject(rootTask, initialArgs);
        if (menu) {
            menu.backend = backendInstance;
        }
        return menu;
    }

    function shouldBeMirrored(reverseMode, layoutDirection, vertical): bool {
        // LayoutMirroring is only horizontal
        if (vertical) {
            return layoutDirection === Qt.RightToLeft;
        }

        if (layoutDirection === Qt.LeftToRight) {
            return reverseMode;
        }
        return !reverseMode;
    }

    Component.onCompleted: {
        TaskManagerApplet.TaskTools.taskManagerInstanceCount += 1;
        requestLayout.connect(iconGeometryTimer.restart);
    }

    Component.onDestruction: {
        TaskManagerApplet.TaskTools.taskManagerInstanceCount -= 1;
    }
}
