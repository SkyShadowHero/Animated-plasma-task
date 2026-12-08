/*
    SPDX-FileCopyrightText: 2012-2013 Eike Hein <hein@kde.org>
    SPDX-FileCopyrightText: 2024 Nate Graham <nate@kde.org>

    SPDX-License-Identifier: GPL-2.0-or-later
*/

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Effects

import org.kde.plasma.core as PlasmaCore
import org.kde.ksvg as KSvg
import org.kde.plasma.extras as PlasmaExtras
import org.kde.plasma.components as PlasmaComponents3
import org.kde.kirigami as Kirigami
import plasma.applet.org.kde.plasma.taskmanager.skyler as TaskManagerApplet
import org.kde.plasma.plasmoid

import org.kde.taskmanager as TaskManager

FloatingToolTipArea {
    id: task

    activeFocusOnTab: true

    // To achieve a bottom-to-top layout on vertical panels, the task manager
    // is rotated by 180 degrees(see main.qml). This makes the tasks rotated,
    // so un-rotate them here to fix that.
    rotation: Plasmoid.configuration.reverseMode && Plasmoid.formFactor === PlasmaCore.Types.Vertical ? 180 : 0

    implicitHeight: inPopup
                    ? TaskManagerApplet.LayoutMetrics.preferredHeightInPopup()
                    : (tasksRoot.vertical
                        ? TaskManagerApplet.LayoutMetrics.preferredMinHeight()
                        : Math.max(tasksRoot.height / Plasmoid.configuration.maxStripes,
                             TaskManagerApplet.LayoutMetrics.preferredMinHeight()))
    implicitWidth: tasksRoot.vertical
        ? Math.max(TaskManagerApplet.LayoutMetrics.preferredMinWidth(), Math.min(TaskManagerApplet.LayoutMetrics.preferredMaxWidth(), tasksRoot.width / Plasmoid.configuration.maxStripes))
        : 0

    Layout.fillWidth: true
    Layout.fillHeight: !inPopup
    Layout.maximumWidth: tasksRoot.vertical
        ? -1
        : ((model.IsLauncher && !tasksRoot.iconsOnly) ? tasksRoot.height / taskList.rows : TaskManagerApplet.LayoutMetrics.preferredMaxWidth())
    Layout.maximumHeight: tasksRoot.vertical ? TaskManagerApplet.LayoutMetrics.preferredMaxHeight() : -1

    required property var model
    required property int index
    required property /*main.qml*/ Item tasksRoot

    readonly property int pid: model.AppPid
    readonly property string appName: model.AppName
    readonly property string appId: model.AppId.replace(/\.desktop/, '')
    readonly property bool isIcon: tasksRoot.iconsOnly || model.IsLauncher
    property bool toolTipOpen: false
    property bool inPopup: false
    property bool isWindow: model.IsWindow
    // A launcher/startup row can have IsWindow set with an empty WinIdList;
    // asking PipeWire for a thumbnail of that produced the
    // kpipewire_logging "unknown resource / target not found" errors.
    readonly property bool hasWindowPreview: model.IsWindow
        && (model.WinIdList?.length ?? 0) > 0
    property int childCount: model.ChildCount
    property int previousChildCount: 0
    property alias labelText: label.text
    property QtObject contextMenu: null
    readonly property bool smartLauncherEnabled: !inPopup
    property QtObject smartLauncherItem: null

    property Item audioStreamIcon: null
    property var audioStreams: []
    // Exposed to the taskbar-level shared hover highlight (main.qml)
    property Item iconBoxItem: iconBox
    property bool delayAudioStreamIndicator: false
    property bool completed: false
    // Store decoration QVariant for ghost icon creation (model.decoration
    // becomes unreliable during rowsAboutToBeRemoved).
    property var closingDecoration: null
    // Store IsLauncher for ghost creation (model becomes unreliable during removal).
    property bool closingIsLauncher: false
    // Expose iconBox's real geometry so the closing ghost matches the icon
    // exactly (iconBox includes margins and is centered in the delegate).
    readonly property real closingX: iconBox.x
    readonly property real closingY: iconBox.y
    readonly property real closingWidth: iconBox.width
    readonly property real closingHeight: iconBox.height
    // Track WinIdList length to detect child window removals from a group.
    property var winIdList: model.WinIdList
    property int lastWinCount: winIdList ? winIdList.length : 0
    // Window title changes when an already-running app navigates to another
    // internal page (e.g. Input Method Settings opening inside an existing,
    // minimized System Settings window), without creating a new window.
    property string currentTitle: model ? model.display : ""
    // Some apps request attention instead of (or in addition to) changing the
    // title when they are opened into an existing background window.
    property bool currentAttention: model ? model.IsDemandingAttention : false

    // Animation speed multiplier. The mapping lives in TaskTools.js so this
    // file and main.qml (ghost icons) always agree on what each step means.
    readonly property real animMul: TaskManagerApplet.TaskTools.animationMultiplier(Plasmoid.configuration.animationSpeed)

    // Icons are drawn at `iconScale` percent, so pixel offsets next to them
    // have to follow: 5px is a gentle lift under a 100% icon and a shove
    // under a 20% one.
    readonly property real iconScaleFactor: Plasmoid.configuration.iconScale / 100.0
    readonly property real hoverLift: Math.round(5 * iconScaleFactor)
    // Relative hover zoom. The iconScale transform below multiplies on top of
    // this, so the two compose instead of double-applying: 100% + hover = 1.10.
    readonly property real hoverScale: 1.10

    // Whether the system colour scheme is dark, used by the "Automatic"
    // highlight colour. Kirigami.Theme.backgroundColor is the app palette's
    // window colour, i.e. kdeglobals [Colors:Window] BackgroundNormal, so it
    // flips when the user switches scheme. (Kirigami.Theme.highlightColor, by
    // contrast, is NOT wired to the Plasma accent — see Backend::accentColor.)
    readonly property bool darkTheme: Kirigami.Theme.backgroundColor.hsvValue < 0.5
    readonly property bool highlightUsesWhite: TaskManagerApplet.TaskTools.highlightUsesWhite(Plasmoid.configuration.highlightColor, darkTheme)

    // Mask size relative to the icon box, from the `highlightScale` setting
    // (percent, 50-200). One property so the active and the hover mask can
    // never end up at different sizes.
    readonly property real highlightRatio: TaskManagerApplet.TaskTools.highlightRatio(Plasmoid.configuration.highlightScale)

    // Whether the plasma theme's "Widgets/Tasks" frame decoration is used.
    // Null-safe: reading Plasmoid.configuration lazily inside
    // State/PropertyChanges can hit an undefined applet context when a state
    // is entered (TypeError: Cannot read property 'useThemeDecorations' of
    // undefined); the ternary guards that and keeps following config changes.
    property bool useThemeDecorations: Plasmoid.configuration ? Plasmoid.configuration.useThemeDecorations : false

    // Suppress minimise animation for newly-appeared tasks
    // (e.g. virtual-desktop switch where IsMinimized arrives set).
    // Scaled with the speed setting: a slower entry animation has to be
    // covered by a longer window, or the task bounces in the middle of it.
    Timer { id: entryCooldown; interval: 300 * task.animMul }
    // Progressive title updates can arrive in quick succession; keep the
    // background page-change feedback to one double bounce per burst.
    Timer { id: titleBounceCooldown; interval: 900 * task.animMul }

    readonly property bool audioIndicatorsEnabled: Plasmoid.configuration.indicateAudioStreams
    readonly property bool tooltipControlsEnabled: Plasmoid.configuration.tooltipControls
    readonly property bool hasAudioStream: audioStreams.length > 0
    readonly property bool playingAudio: hasAudioStream && audioStreams.some(item => !item.corked)
    readonly property bool muted: hasAudioStream && audioStreams.every(item => item.muted)

    readonly property bool highlighted: (inPopup && activeFocus) || (!inPopup && containsMouse)
        || (task.contextMenu && task.contextMenu.status === PlasmaExtras.Menu.Open)
        || (!!tasksRoot.groupDialog && tasksRoot.groupDialog.visualParent === task)

    active: !inPopup && !tasksRoot.groupDialog && task.contextMenu?.status !== PlasmaExtras.Menu.Open
    interactive: model.IsWindow || mainItem.playerData
    location: Plasmoid.location
    // Shared item animated between task buttons; the popup follows it, so the
    // whole tooltip slides instead of the preview content moving inside it.
    positionAnchor: tasksRoot.tooltipPositionAnchor
    margin: (Plasmoid.containmentDisplayHints & PlasmaCore.Types.ContainmentPrefersFloatingApplets) ? Kirigami.Units.largeSpacing : 0
    // The popup width animation follows the same 5-speed setting as the
    // taskbar animations.
    resizeDuration: Math.round(200 * task.animMul)
    // Windows 11 style preview cards are opt-in; pinned apps (no window) always
    // keep the compact text tooltip.
    mainItem: !Plasmoid.configuration.showToolTips || !task.hasWindowPreview
        ? pinnedAppToolTipDelegate
        : (Plasmoid.configuration.win11PreviewCards ? win11ToolTipDelegate : openWindowToolTipDelegate)

    SequentialAnimation {
        id: entryAnim
        ParallelAnimation {
            NumberAnimation { target: icon; property: "opacity"; from: 0.0; to: 1.0; duration: 200 * task.animMul; easing.type: Easing.OutQuad }
            NumberAnimation { target: entrySlide; property: "y"; from: 30; to: 0; duration: 200 * task.animMul; easing.type: Easing.OutBack }
        }
    }
    SequentialAnimation {
        id: minimizeAnim
        PauseAnimation { duration: 50 * task.animMul }
        ParallelAnimation {
            NumberAnimation { target: icon; property: "opacity"; to: 0.5; duration: 80 * task.animMul; easing.type: Easing.InQuad }
            NumberAnimation { target: minimizeBounce; property: "y"; to: 10; duration: 80 * task.animMul; easing.type: Easing.InQuad }
        }
        ParallelAnimation {
            NumberAnimation { target: icon; property: "opacity"; to: 1.0; duration: 120 * task.animMul; easing.type: Easing.OutQuad }
            NumberAnimation { target: minimizeBounce; property: "y"; to: 0; duration: 120 * task.animMul; easing.type: Easing.OutQuad }
        }
    }

    function triggerMinimizePulse(): void {
        minimizeAnim.start();
    }

    NumberAnimation {
        id: pressDownAnim
        target: icon
        property: "scale"
        to: 0.85
        duration: 80 * task.animMul
        easing.type: Easing.OutQuad
    }
    NumberAnimation {
        id: pressUpAnim
        target: icon
        property: "scale"
        to: 1.0
        duration: 250 * task.animMul
        easing.type: Easing.OutBack
    }

    // Exit animation: bounce down (y only). Total duration matches entryAnim (200ms base).
    // For multi-window close: exit → reappearAnim (see onFinished).
    SequentialAnimation {
        id: exitAnim
        ParallelAnimation {
            NumberAnimation { target: minimizeBounce; property: "y"; to: 6; duration: 80 * task.animMul; easing.type: Easing.InQuad }
        }
        ParallelAnimation {
            NumberAnimation { target: minimizeBounce; property: "y"; to: 0; duration: 120 * task.animMul; easing.type: Easing.OutQuad }
        }
        onFinished: {
            if (model) {
                var remaining = model.ChildCount;
                if (model.IsLauncher) {
                    // Pinned launcher: exitAnim leaves zero side-effects (no opacity/scale change).
                    // Component.onCompleted triggers launcherReappearAnim.
                    // Do nothing here — let onCompleted handle the reappear.
                } else if (remaining > 0 || !model.IsGroupParent) {
                    // remaining > 0: other windows remain in the group.
                    // !IsGroupParent: group dissolved (2→1), delegate now a single window.
                    // But if all remaining windows are minimized, the minimize state
                    // will handle the visual — don't fight it with reappearAnim.
                    if (model.IsMinimized) {
                        // Just undo exitAnim's side effects silently.
                        minimizeBounce.y = 0;
                    } else {
                        reappearAnim.start();
                    }
                }
                // remaining == 0 && IsGroupParent → group was removed by model (ghost handles exit)
            }
        }
    }

    // Reappear: exitAnim already did the bounce, just reset instantly.
    SequentialAnimation {
        id: reappearAnim
        PropertyAction { target: minimizeBounce; property: "y"; value: 0 }
    }

    // Launcher reappear animation: clean single bounce (y only). Total ~200ms base.
    SequentialAnimation {
        id: launcherReappearAnim
        PauseAnimation { duration: 50 * task.animMul }
        ParallelAnimation {
            NumberAnimation { target: minimizeBounce; property: "y"; to: 6; duration: 60 * task.animMul; easing.type: Easing.InQuad }
        }
        ParallelAnimation {
            NumberAnimation { target: minimizeBounce; property: "y"; to: 0; duration: 90 * task.animMul; easing.type: Easing.OutQuad }
        }
    }

    // Bump animation: when a new window joins an existing group, briefly pop up.
    SequentialAnimation {
        id: bumpAnim
        ParallelAnimation {
            NumberAnimation { target: entrySlide; property: "y"; to: -4; duration: 80 * task.animMul; easing.type: Easing.OutQuad }
        }
        ParallelAnimation {
            NumberAnimation { target: entrySlide; property: "y"; to: 0; duration: 120 * task.animMul; easing.type: Easing.OutBounce }
        }
    }

    // Two small hops for a background window whose title changes while it is
    // minimized: the app switched internal pages without raising its window.
    // Amplitude follows iconScale like the hover lift does.
    SequentialAnimation {
        id: titleBounceAnim
        ParallelAnimation {
            NumberAnimation { target: entrySlide; property: "y"; to: -4 * task.iconScaleFactor; duration: 60 * task.animMul; easing.type: Easing.OutQuad }
        }
        ParallelAnimation {
            NumberAnimation { target: entrySlide; property: "y"; to: 0; duration: 90 * task.animMul; easing.type: Easing.OutQuad }
        }
        PauseAnimation { duration: 50 * task.animMul }
        ParallelAnimation {
            NumberAnimation { target: entrySlide; property: "y"; to: -3 * task.iconScaleFactor; duration: 60 * task.animMul; easing.type: Easing.OutQuad }
        }
        ParallelAnimation {
            NumberAnimation { target: entrySlide; property: "y"; to: 0; duration: 90 * task.animMul; easing.type: Easing.OutQuad }
        }
    }

    // Move animation: smooth transition when task buttons are reordered via drag
    property real oldX: -1
    property real oldY: -1

    onXChanged: {
        if (!completed) {
            return;
        }
        if (oldX < 0) {
            oldX = x;
            return;
        }
        moveAnim.x = oldX - x + translateTransform.x;
        moveAnim.y = translateTransform.y;
        oldX = x;
        moveAnim.restart();
    }
    onYChanged: {
        if (!completed) {
            return;
        }
        if (oldY < 0) {
            oldY = y;
            return;
        }
        moveAnim.y = oldY - y + translateTransform.y;
        moveAnim.x = translateTransform.x;
        oldY = y;
        moveAnim.restart();
    }
    SequentialAnimation {
        id: moveAnim
        property real x
        property real y
        onRunningChanged: {
            if (running) {
                ++task.parent.animationsRunning;
            } else {
                --task.parent.animationsRunning;
            }
        }
        ParallelAnimation {
            NumberAnimation {
                target: translateTransform
                properties: "x"
                from: moveAnim.x
                to: 0
                easing.type: Easing.OutQuad
                duration: Kirigami.Units.longDuration * task.animMul
            }
            NumberAnimation {
                target: translateTransform
                properties: "y"
                from: moveAnim.y
                to: 0
                easing.type: Easing.OutQuad
                duration: Kirigami.Units.longDuration * task.animMul
            }
        }
    }
    transform: Translate {
        id: translateTransform
    }

    Accessible.name: model.display
    Accessible.description: {
        if (!model.display) {
            return "";
        }

        if (model.IsLauncher) {
            return i18nc("@info:usagetip %1 application name", "Launch %1", model.display)
        }

        let smartLauncherDescription = "";
        if (iconBox.active) {
            smartLauncherDescription += i18ncp("@info:tooltip", "There is %1 new message.", "There are %1 new messages.", task.smartLauncherItem.count);
        }

        if (model.IsGroupParent) {
            switch (Plasmoid.configuration.groupedTaskVisualization) {
            case 0:
                break; // Use the default description
            case 1: {
                return `${i18nc("@info:usagetip %1 task name", "Show Task tooltip for %1", model.display)}; ${smartLauncherDescription}`;
            }
            case 2: {
                if (effectWatcher.registered) {
                    return `${i18nc("@info:usagetip %1 task name", "Show windows side by side for %1", model.display)}; ${smartLauncherDescription}`;
                }
                // fallthrough
            }
            default:
                return `${i18nc("@info:usagetip %1 task name", "Open textual list of windows for %1", model.display)}; ${smartLauncherDescription}`;
            }
        }

        return `${i18nc("@info:usagetip %1 task name", "Activate %1", model.display)}; ${smartLauncherDescription}`;
    }
    Accessible.role: Accessible.Button
    Accessible.onPressAction: leftTapHandler.leftClick()

    onToolTipVisibleChanged: toolTipVisible => {
        task.toolTipOpen = toolTipVisible;
        tasksRoot.toolTipVisible = toolTipVisible;
        if (!toolTipVisible) {
            tasksRoot.toolTipOpenedByClick = null;
        } else {
            tasksRoot.toolTipAreaItem = task;
            if (task.mainItem === win11ToolTipDelegate) {
                win11ToolTipDelegate.resetContentOpacity();
            }
        }
    }

    onContainsMouseChanged: {
        if (containsMouse) {
            task.forceActiveFocus(Qt.MouseFocusReason);

            // Any switch while a tooltip is open gets the popup animation:
            // window-to-window additionally cross-fades the preview content,
            // pinned/no-window just slides/resizes the popup.
            const tooltipSwitch = tasksRoot.toolTipVisible
                && tasksRoot.lastToolTipTask !== null
                && tasksRoot.lastToolTipTask !== task;
            const previewSwitch = tooltipSwitch
                && tasksRoot.lastToolTipWasPreview
                && task.mainItem === win11ToolTipDelegate;
            task.animateResize = tooltipSwitch;

            if (previewSwitch) {
                // Snapshot the old card first; once it is ready, switch the
                // content underneath and fade the snapshot out over it. The
                // two previews overlap for the whole move instead of leaving
                // a blank frame in between.
                win11ToolTipDelegate.beginCrossfade(function() {
                    // The token inside beginCrossfade already discarded this
                    // call if the user moved to another task. Do not cancel on
                    // containsMouse: moving the pointer into the open popup
                    // clears it too, and must still complete the switch.
                    tasksRoot.moveTooltipAnchor(task, true);
                    task.updateMainItemBindings();
                    win11ToolTipDelegate.finishCrossfade();
                });
            } else if (tooltipSwitch) {
                // A pending snapshot from a preview switch must not fire into
                // a text tooltip.
                win11ToolTipDelegate.cancelCrossfade();
                // Stop any preview stream the previous window preview may
                // still hold before the shared window switches delegates.
                if (task.mainItem !== win11ToolTipDelegate) {
                    win11ToolTipDelegate.parentTask = null;
                    win11ToolTipDelegate.rootIndex = undefined;
                    win11ToolTipDelegate.visible = false;
                    win11ToolTipDelegate.resetContentOpacity();
                } else {
                    // Coming from a text tooltip, the new preview fades in
                    // from 40% while the window starts moving.
                    win11ToolTipDelegate.primeContentFade();
                }
                tasksRoot.moveTooltipAnchor(task, true);
                task.updateMainItemBindings();
            } else {
                // First appearance: no slide.
                win11ToolTipDelegate.cancelCrossfade();
                if (task.mainItem !== win11ToolTipDelegate) {
                    win11ToolTipDelegate.parentTask = null;
                    win11ToolTipDelegate.rootIndex = undefined;
                    win11ToolTipDelegate.visible = false;
                    win11ToolTipDelegate.resetContentOpacity();
                }
                tasksRoot.moveTooltipAnchor(task, false);
                task.updateMainItemBindings();
                if (task.mainItem === win11ToolTipDelegate) {
                    win11ToolTipDelegate.resetContentOpacity();
                }
            }
        } else {
            tasksRoot.toolTipOpenedByClick = null;
        }
    }

    onHighlightedChanged: {
        // ensure it doesn't get stuck with a window highlighted
        tasksRoot.cancelHighlightWindows();
    }

    onPidChanged: updateAudioStreams({delay: false})
    onAppNameChanged: updateAudioStreams({delay: false})

    onIsWindowChanged: {
        if (model.IsWindow) {
            taskInitComponent.createObject(task);
            updateAudioStreams({delay: false});
        }
    }

    onChildCountChanged: {
        // Only keep the original geometry-publish logic.
        if (TaskManagerApplet.TaskTools.taskManagerInstanceCount < 2 && childCount > previousChildCount) {
            tasksModel.requestPublishDelegateGeometry(modelIndex(), backend.globalRect(task), task);
        }

        previousChildCount = childCount;
    }

    // Detect child window additions/removals from the group by tracking WinIdList length.
    // When a window closes: list shrinks → exit+reappear animation.
    // When a new window joins an existing group: list grows → bump animation.
    onWinIdListChanged: {
        var newLen = task.winIdList ? task.winIdList.length : 0;
        if (newLen < task.lastWinCount && newLen > 0) {
            // Guard: exitAnim may not be ready if the signal fires during construction
            if (exitAnim) {
                exitAnim.start();
            }
            // exitAnim.onFinished triggers reappearAnim (see exitAnim definition)
        } else if (newLen > task.lastWinCount && task.lastWinCount > 0) {
            // New window joined existing group → bump up
            if (bumpAnim) {
                bumpAnim.start();
            }
        }
        task.lastWinCount = newLen;
    }

    function maybeTitleBounce(): void {
        // Only meaningful for an existing, minimized, non-active window:
        // the app navigated to another page without popping up.
        if (!completed || inPopup || !model || !model.IsWindow
                || !model.IsMinimized || model.IsActive) {
            return;
        }
        if (titleBounceCooldown.running || entryAnim.running
                || bumpAnim.running || titleBounceAnim.running
                || indicatorFlashAnim.running) {
            return;
        }
        titleBounceCooldown.start();
        titleBounceAnim.start();
        indicatorFlashAnim.start();
    }

    onCurrentTitleChanged: maybeTitleBounce()
    onCurrentAttentionChanged: {
        if (currentAttention) {
            maybeTitleBounce();
        }
    }

    onIndexChanged: {
        hideToolTip();

        if (!inPopup && !tasksRoot.vertical
                && !Plasmoid.configuration.separateLaunchers) {
            tasksRoot.requestLayout();
        }
    }

    onSmartLauncherEnabledChanged: {
        if (smartLauncherEnabled && !smartLauncherItem) {
            const component = Qt.createComponent("plasma.applet.org.kde.plasma.taskmanager.skyler", "SmartLauncherItem");
            const smartLauncher = component.createObject(task);
            component.destroy();

            smartLauncher.launcherUrl = Qt.binding(() => model.LauncherUrlWithoutIcon);

            smartLauncherItem = smartLauncher;
        }
    }

    onHasAudioStreamChanged: {
        const audioStreamIconActive = hasAudioStream && audioIndicatorsEnabled;
        if (!audioStreamIconActive) {
            if (audioStreamIcon !== null) {
                audioStreamIcon.destroy();
                audioStreamIcon = null;
            }
            return;
        }
        // Create item on demand instead of using Loader to reduce memory consumption,
        // because only a few applications have audio streams.
        const component = Qt.createComponent("AudioStream.qml");
        audioStreamIcon = component.createObject(task);
        component.destroy();
    }
    onAudioIndicatorsEnabledChanged: task.hasAudioStreamChanged()

    Keys.onMenuPressed: event => contextMenuTimer.start()
    Keys.onReturnPressed: event => TaskManagerApplet.TaskTools.activateTask(modelIndex(), model, event.modifiers, task, Plasmoid, tasksRoot, effectWatcher.registered)
    Keys.onEnterPressed: event => Keys.returnPressed(event);
    Keys.onSpacePressed: event => Keys.returnPressed(event);
    Keys.onUpPressed: event => Keys.leftPressed(event)
    Keys.onDownPressed: event => Keys.rightPressed(event)
    Keys.onLeftPressed: event => {
        if (!inPopup && (event.modifiers & Qt.ControlModifier) && (event.modifiers & Qt.ShiftModifier)) {
            tasksModel.move(task.index, task.index - 1);
        } else {
            event.accepted = false;
        }
    }
    Keys.onRightPressed: event => {
        if (!inPopup && (event.modifiers & Qt.ControlModifier) && (event.modifiers & Qt.ShiftModifier)) {
            tasksModel.move(task.index, task.index + 1);
        } else {
            event.accepted = false;
        }
    }

    function modelIndex(): /*QModelIndex*/ var {
        return inPopup
            ? tasksModel.makeModelIndex(groupDialog.visualParent.index, index)
            : tasksModel.makeModelIndex(index);
    }

    function showContextMenu(args: var): void {
        task.hideImmediately();
        contextMenu = tasksRoot.createContextMenu(task, modelIndex(), args) as ContextMenu;
        if (contextMenu) {
            contextMenu.show();
        }
    }

    function updateAudioStreams(args: var): void {
        if (args) {
            // When the task just appeared (e.g. virtual desktop switch), show the audio indicator
            // right away. Only when audio streams change during the lifetime of this task, delay
            // showing that to avoid distraction.
            delayAudioStreamIndicator = !!args.delay;
        }

        var pa = pulseAudio.item;
        if (!pa || !task.isWindow) {
            task.audioStreams = [];
            return;
        }

        // Check appid first for app using portal
        // https://docs.pipewire.org/page_portal.html
        var streams = pa.streamsForAppId(task.appId);
        if (!streams.length) {
            streams = pa.streamsForPid(model.AppPid);
            if (streams.length) {
                pa.registerPidMatch(model.AppName);
            } else {
                // We only want to fall back to appName matching if we never managed to map
                // a PID to an audio stream window. Otherwise if you have two instances of
                // an application, one playing and the other not, it will look up appName
                // for the non-playing instance and erroneously show an indicator on both.
                if (!pa.hasPidMatch(model.AppName)) {
                    streams = pa.streamsForAppName(model.AppName);
                }
            }
        }

        task.audioStreams = streams;
    }

    function toggleMuted(): void {
        if (muted) {
            task.audioStreams.forEach(item => item.unmute());
        } else {
            task.audioStreams.forEach(item => item.mute());
        }
    }

    // Will also be called in activateTaskAtIndex(index)
    function updateMainItemBindings(): void {
        if ((mainItem.parentTask === this && mainItem.rootIndex.row === index)
            || (tasksRoot.toolTipOpenedByClick === null && !active)
            || (tasksRoot.toolTipOpenedByClick !== null && tasksRoot.toolTipOpenedByClick !== this)) {
            return;
        }

        mainItem.blockingUpdates = (mainItem.isGroup !== model.IsGroupParent); // BUG 464597 Force unload the previous component

        mainItem.parentTask = this;
        mainItem.rootIndex = tasksModel.makeModelIndex(index, -1);

        mainItem.appName = Qt.binding(() => model.AppName);
        mainItem.pidParent = Qt.binding(() => model.AppPid);
        mainItem.windows = Qt.binding(() => model.WinIdList);
        mainItem.isGroup = Qt.binding(() => model.IsGroupParent);
        mainItem.icon = Qt.binding(() => model.decoration);
        mainItem.launcherUrl = Qt.binding(() => model.LauncherUrlWithoutIcon);
        mainItem.isLauncher = Qt.binding(() => model.IsLauncher);
        mainItem.isMinimized = Qt.binding(() => model.IsMinimized);
        mainItem.display = Qt.binding(() => model.display);
        mainItem.genericName = Qt.binding(() => model.GenericName);
        mainItem.virtualDesktops = Qt.binding(() => model.VirtualDesktops);
        mainItem.isOnAllVirtualDesktops = Qt.binding(() => model.IsOnAllVirtualDesktops);
        mainItem.activities = Qt.binding(() => model.Activities);
        // Window geometry lets the Win11 preview card keep the window's aspect
        // ratio before its PipeWire stream starts; the stock tooltip ignores it.
        mainItem.windowGeometry = Qt.binding(() => model.Geometry ?? Qt.rect(0, 0, 0, 0));

        mainItem.smartLauncherCountVisible = Qt.binding(() => smartLauncherItem?.countVisible ?? false);
        mainItem.smartLauncherCount = Qt.binding(() => mainItem.smartLauncherCountVisible ? (smartLauncherItem?.count ?? 0) : 0);

        mainItem.blockingUpdates = false;
        tasksRoot.toolTipAreaItem = this;
        tasksRoot.lastToolTipTask = task;
        tasksRoot.lastToolTipWasPreview = (mainItem === win11ToolTipDelegate);
    }

    Connections {
        target: pulseAudio.item
        ignoreUnknownSignals: true // Plasma-PA might not be available
        function onStreamsChanged(): void {
            task.updateAudioStreams({delay: true})
        }
    }

    TapHandler {
        id: menuTapHandler
        acceptedButtons: Qt.LeftButton
        acceptedDevices: PointerDevice.TouchScreen | PointerDevice.Stylus
        gesturePolicy: TapHandler.ReleaseWithinBounds
        onLongPressed: {
            // When we're a launcher, there's no window controls, so we can show all
            // places without the menu getting super huge.
            if (task.model.IsLauncher) {
                task.showContextMenu({showAllPlaces: true})
            } else {
                task.showContextMenu();
            }
        }
    }

    TapHandler {
        acceptedButtons: Qt.RightButton
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad | PointerDevice.Stylus
        // Ported from plasma-desktop b1ae0e1f: WithinBounds kept the mouse grab
        // after the menu appeared, so the menu could not take pointer input.
        onPressedChanged: if (pressed) contextMenuTimer.start()
    }

    Timer {
        id: contextMenuTimer
        interval: 0
        onTriggered: menuTapHandler.longPressed()
    }

    TapHandler {
        id: leftTapHandler
        acceptedButtons: Qt.LeftButton
        onTapped: (eventPoint, button) => leftClick()

        function leftClick(): void {
            if (task.active) {
                task.hideToolTip();
            }
            TaskManagerApplet.TaskTools.activateTask(modelIndex(), model, point.modifiers, task, Plasmoid, tasksRoot, effectWatcher.registered);
        }

        onPressedChanged: {
            if (pressed) {
                pressDownAnim.start();
            } else {
                pressUpAnim.start();
            }
        }
    }

    TapHandler {
        acceptedButtons: Qt.MiddleButton | Qt.BackButton | Qt.ForwardButton
        onTapped: (eventPoint, button) => {
            if (button === Qt.MiddleButton) {
                if (Plasmoid.configuration.middleClickAction === TaskManagerApplet.Backend.NewInstance) {
                    tasksModel.requestNewInstance(modelIndex());
                } else if (Plasmoid.configuration.middleClickAction === TaskManagerApplet.Backend.Close) {
                    tasksModel.requestClose(modelIndex());
                } else if (Plasmoid.configuration.middleClickAction === TaskManagerApplet.Backend.ToggleMinimized) {
                    tasksModel.requestToggleMinimized(modelIndex());
                } else if (Plasmoid.configuration.middleClickAction === TaskManagerApplet.Backend.ToggleGrouping) {
                    tasksModel.requestToggleGrouping(modelIndex());
                } else if (Plasmoid.configuration.middleClickAction === TaskManagerApplet.Backend.BringToCurrentDesktop) {
                    TaskManagerApplet.TaskTools.foreachChildTask((childIndex) => {
                        tasksModel.requestVirtualDesktops(childIndex, [virtualDesktopInfo.currentDesktopByScreenGeometry(tasksModel.data(childIndex, TaskManager.AbstractTasksModel.ScreenGeometry))]);
                    }, modelIndex(), tasksModel);
                }
            } else if (button === Qt.BackButton || button === Qt.ForwardButton) {
                const playerData = mpris2Source.playerForLauncherUrl(task.model.LauncherUrlWithoutIcon, task.model.AppPid);
                if (playerData) {
                    if (button === Qt.BackButton) {
                        playerData.Previous();
                    } else {
                        playerData.Next();
                    }
                } else {
                    eventPoint.accepted = false;
                }
            }

            task.tasksRoot.cancelHighlightWindows();
        }
    }

    KSvg.FrameSvgItem {
        id: frame

        anchors {
            fill: parent

            topMargin: (!task.tasksRoot.vertical && taskList.rows > 1) ? TaskManagerApplet.LayoutMetrics.iconMargin : 0
            bottomMargin: (!task.tasksRoot.vertical && taskList.rows > 1) ? TaskManagerApplet.LayoutMetrics.iconMargin : 0
            leftMargin: ((task.inPopup || task.tasksRoot.vertical) && taskList.columns > 1) ? TaskManagerApplet.LayoutMetrics.iconMargin : 0
            rightMargin: ((task.inPopup || task.tasksRoot.vertical) && taskList.columns > 1) ? TaskManagerApplet.LayoutMetrics.iconMargin : 0
        }

        imagePath: "widgets/tasks"
        property bool isHovered: task.highlighted && Plasmoid.configuration.taskHoverEffect && task.useThemeDecorations
        property string basePrefix: task.useThemeDecorations ? "normal" : ""
        prefix: isHovered ? TaskManagerApplet.TaskTools.taskPrefixHovered(basePrefix, Plasmoid.location) : TaskManagerApplet.TaskTools.taskPrefix(basePrefix, Plasmoid.location)

        // Avoid repositioning delegate item after dragFinished
        DragHandler {
            id: dragHandler
            grabPermissions: PointerHandler.CanTakeOverFromHandlersOfDifferentType

            function setRequestedInhibitDnd(value: bool): void {
                // This is modifying the value in the panel containment that
                // inhibits accepting drag and drop, so that we don't accidentally
                // drop the task on this panel.
                let item = this;
                while (item.parent) {
                    item = item.parent;
                    if (item.appletRequestsInhibitDnD !== undefined) {
                        item.appletRequestsInhibitDnD = value
                    }
                }
            }

            onActiveChanged: {
                if (active) {
                    icon.grabToImage(result => {
                        if (!dragHandler.active) {
                            // BUG 466675 grabToImage is async, so avoid updating dragSource when active is false
                            return;
                        }
                        setRequestedInhibitDnd(true);
                        tasksRoot.dragSource = task;
                        dragHelper.Drag.imageSource = result.url;
                        dragHelper.Drag.mimeData = {
                            "text/x-orgkdeplasmataskmanager_taskurl": backend.tryDecodeApplicationsUrl(model.LauncherUrlWithoutIcon).toString(),
                            [model.MimeType]: model.MimeData,
                            "application/x-orgkdeplasmataskmanager_taskbuttonitem": model.MimeData,
                        };
                        dragHelper.Drag.active = dragHandler.active;
                    });
                } else {
                    setRequestedInhibitDnd(false);
                    dragHelper.Drag.active = false;
                    dragHelper.Drag.imageSource = "";
                }
            }
        }
    }

    Loader {
        id: taskProgressOverlayLoader

        anchors.fill: frame
        asynchronous: true
        active: task.smartLauncherItem && task.smartLauncherItem.progressVisible

        source: "TaskProgressOverlay.qml"
    }


    Loader {
        id: iconBox

        anchors {
            left: parent.left
            leftMargin: adjustMargin(true, parent.width, taskFrame.margins.left)
            top: parent.top
            topMargin: adjustMargin(false, parent.height, taskFrame.margins.top)
        }

        width: task.inPopup ? Math.max(Kirigami.Units.iconSizes.sizeForLabels, Kirigami.Units.iconSizes.medium) : Math.min(task.parent?.minimumWidth ?? 0, task.height)
        height: task.inPopup ? width : (parent.height - adjustMargin(false, parent.height, taskFrame.margins.top)
                 - adjustMargin(false, parent.height, taskFrame.margins.bottom))

        asynchronous: true
        active: height >= Kirigami.Units.iconSizes.small
                && task.smartLauncherItem && task.smartLauncherItem.countVisible
        source: "TaskBadgeOverlay.qml"

        transform: [
            Translate { id: entrySlide; y: 0 },
            Translate { id: minimizeBounce; y: 0 },
            Translate {
                // Hover lift: direction from config (0=Up, 1=Down, 2=Left, 3=Right)
                readonly property int dir: Plasmoid.configuration.hoverDirection
                readonly property bool hovering: Plasmoid.configuration.hoverEffect && task.containsMouse
                x: (hovering && (dir === 2 || dir === 3)) ? (dir === 2 ? -task.hoverLift : task.hoverLift) : 0
                y: (hovering && (dir === 0 || dir === 1)) ? (dir === 0 ? -task.hoverLift : task.hoverLift) : 0
                Behavior on x {
                    NumberAnimation { duration: 120 * task.animMul; easing.type: Easing.OutQuad }
                }
                Behavior on y {
                    NumberAnimation { duration: 120 * task.animMul; easing.type: Easing.OutQuad }
                }
            },
            Scale {
                origin.x: iconBox.width / 2
                origin.y: iconBox.height / 2
                readonly property bool hovering: Plasmoid.configuration.hoverEffect && task.containsMouse
                xScale: hovering ? task.hoverScale : 1.0
                yScale: hovering ? task.hoverScale : 1.0
                Behavior on xScale {
                    NumberAnimation { duration: 120 * task.animMul; easing.type: Easing.OutQuad }
                }
                Behavior on yScale {
                    NumberAnimation { duration: 120 * task.animMul; easing.type: Easing.OutQuad }
                }
            },
            Scale {
                origin.x: iconBox.width / 2
                origin.y: iconBox.height / 2
                xScale: task.iconScaleFactor
                yScale: task.iconScaleFactor
            }
        ]

        function adjustMargin(isVertical: bool, size: real, margin: real): real {
            if (!size) {
                return margin;
            }

            var margins = isVertical ? TaskManagerApplet.LayoutMetrics.horizontalMargins() : TaskManagerApplet.LayoutMetrics.verticalMargins();

            if ((size - margins) < Kirigami.Units.iconSizes.small) {
                return Math.ceil((margin * (Kirigami.Units.iconSizes.small / size)) / 2);
            }

            return margin;
        }

        Kirigami.Icon {
            id: icon

            anchors.fill: parent

            active: task.highlighted && task.useThemeDecorations
            enabled: true

            source: task.model.decoration
        }

        states: [
            // Using a state transition avoids a binding loop between label.visible and
            // the text label margin, which derives from the icon width.
            State {
                name: "standalone"
                when: !label.visible && task.parent

                AnchorChanges {
                    target: iconBox
                    anchors.left: undefined
                }

                PropertyChanges {
                    // Center via an explicit x binding instead of
                    // anchors.horizontalCenter: readers of iconBox.x (the
                    // indicator) get the exact layout value with no anchor
                    // chain lag.
                    iconBox.x: (iconBox.parent.width - iconBox.width) / 2
                    iconBox.anchors.leftMargin: 0
                    iconBox.width: Math.min(task.parent.minimumWidth, tasksRoot.height)
                        - iconBox.adjustMargin(true, task.width, taskFrame.margins.left)
                        - iconBox.adjustMargin(true, task.width, taskFrame.margins.right)
                }
            }
        ]

        Loader {
            anchors.centerIn: parent
            width: Math.min(parent.width, parent.height)
            height: width
            active: task.model.IsStartup
            sourceComponent: busyIndicator
        }
    }

    // ── Highlight mask behind the icon (per-task): the one mask for both the
    //    hover and the active state, so the two can never blink past each
    //    other. Anchored to iconBox so it tracks the icon layout without
    //    inheriting its hover transforms. ──
    Rectangle {
        id: highlightBg
        // z:-1 so it renders behind the icon (it is declared after iconBox
        // because anchors.fill: iconBox needs the target to already exist)
        z: -1
        // Visibility is switch-controlled only; hover and active are both
        // expressed through opacity so the mask can fade between them instead
        // of handing over from one item to another.
        visible: Plasmoid.configuration.useCustomDecorations && Plasmoid.configuration.useHighlight
            && !task.inPopup
        // Icon-only: the mask is a square scaled from the icon box. Icon+text:
        // the block spans icon + text and is scaled from that block, so 100%
        // reproduces the old full-block width and anything below it shrinks
        // around the same centre. Both modes scale uniformly and stay
        // centred, so changing `highlightScale` never shifts the mask sideways.
        // Anchored to layout geometry (not to the icon's transforms), so the
        // hover / entry / minimize / press animations never move it.
        readonly property bool wholeHighlight: !task.tasksRoot.iconsOnly
        readonly property real contentW: task.width - taskFrame.margins.left - taskFrame.margins.right
        readonly property real contentH: task.height - taskFrame.margins.top - taskFrame.margins.bottom
        x: wholeHighlight ? taskFrame.margins.left + (contentW - width) / 2 : iconBox.x + (iconBox.width - width) / 2
        y: wholeHighlight ? taskFrame.margins.top + (contentH - height) / 2 : iconBox.y + (iconBox.height - height) / 2
        width: (wholeHighlight ? contentW : iconBox.width) * task.highlightRatio
        height: (wholeHighlight ? contentH : iconBox.height) * task.highlightRatio
        // Soft shadow like the Windows taskbar highlight
        layer.enabled: true
        layer.effect: MultiEffect {
            shadowEnabled: true
            shadowColor: "black"
            shadowOpacity: 0.15
            shadowBlur: 0.15
            shadowVerticalOffset: 1
            shadowHorizontalOffset: 0
        }
        radius: {
            switch (Plasmoid.configuration.highlightShape) {
            case 1: return 0; // Rectangle
            case 2: return width / 2; // Circle
            default: return Kirigami.Units.smallSpacing; // Rounded Rectangle
            }
        }

        // The fill is opaque and the state alpha rides on `opacity`, so hover
        // and active share one item and one animation: going from one to the
        // other is a 5% step rather than a cross-fade. Active is the more
        // opaque variant; the White/Black/Automatic choice is resolved once
        // on the task (task.highlightUsesWhite).
        color: task.highlightUsesWhite ? "white" : "black"
        readonly property real activeAlpha: TaskManagerApplet.TaskTools.highlightAlpha(
            Plasmoid.configuration.highlightColor, task.darkTheme, true)
        readonly property real hoverAlpha: TaskManagerApplet.TaskTools.highlightAlpha(
            Plasmoid.configuration.highlightColor, task.darkTheme, false)

        // Hover is the slightly stronger variant, so an active task stays at
        // the active alpha while the pointer is over it — activating a window
        // under the cursor must not dim the mask.
        opacity: task.model.IsActive ? activeAlpha : (task.containsMouse ? hoverAlpha : 0)
        Behavior on opacity {
            NumberAnimation { duration: 80 * task.animMul; easing.type: Easing.OutQuad }
        }
    }

    // ── Custom indicator bar (Task level) ──
    // Positioned by deriving its center from highlightBg (which is anchored
    // to the icon center via anchors.centerIn), so the bar and the highlight
    // share the exact same center — no manual iconBox.x reading, no drift.
    Rectangle {
        id: customIndicator
            // Only show for actual windows (not for pinned launchers without an open window)
            visible: Plasmoid.configuration.useCustomDecorations && Plasmoid.configuration.useCustomIndicator && !task.inPopup && task.model.IsWindow
            z: 5
            // Fixed colors: accent color when hovered/active, gray otherwise.
            // The backend resolves the accent from kdeglobals — [General]
            // AccentColor for a custom accent, otherwise the active color
            // scheme's [Colors:Selection] BackgroundNormal. Kirigami.Theme is
            // deliberately not used as a fallback: inside a plasmoid it is not
            // bound to the Plasma color scheme and resolves to black.
            readonly property color accent: {
                const c = tasksRoot.backend.accentColor;
                return c.a > 0 ? c : "#3daee9"; // Breeze's default accent
            }
            // Flash level is driven by indicatorFlashAnim (0 normal, 1 flashed).
            // Keeping the base colour in a binding means the normal
            // active/hover colours still work after the flash finishes.
            property real flashLevel: 0.0
            // Mix channels directly: Qt.tint only takes two arguments here.
            function mixColor(base: color, target: color, amount: real): color {
                return Qt.rgba(base.r * (1 - amount) + target.r * amount,
                               base.g * (1 - amount) + target.g * amount,
                               base.b * (1 - amount) + target.b * amount,
                               base.a)
            }
            // Normal state: gray (or accent while active/hovered). The flash
            // pulses to the theme accent colour and settles back to gray.
            readonly property color baseIndicatorColor: (task.model.IsActive || task.containsMouse) ? accent : "#888888"
            color: mixColor(baseIndicatorColor, accent, flashLevel)

            // Two colour flashes matching titleBounceAnim's two hops.
            SequentialAnimation {
                id: indicatorFlashAnim
                NumberAnimation { target: customIndicator; property: "flashLevel"; to: 1.0; duration: 60 * task.animMul; easing.type: Easing.OutQuad }
                NumberAnimation { target: customIndicator; property: "flashLevel"; to: 0.0; duration: 90 * task.animMul; easing.type: Easing.OutQuad }
                PauseAnimation { duration: 50 * task.animMul }
                NumberAnimation { target: customIndicator; property: "flashLevel"; to: 1.0; duration: 60 * task.animMul; easing.type: Easing.OutQuad }
                NumberAnimation { target: customIndicator; property: "flashLevel"; to: 0.0; duration: 90 * task.animMul; easing.type: Easing.OutQuad }
            }

            // Horizontal bar (bottom/top): width animates
            // Vertical bar (left/right): height animates
            readonly property bool isVertical: Plasmoid.configuration.indicatorPosition >= 2
            readonly property bool isHighlighted: task.model.IsActive || task.containsMouse
            // Constant thickness: hovering only recolours the bar, it never
            // grows. Only the length changes (short when inactive, long when
            // active), and that one keeps its bounce.
            readonly property real barThickness: 3
            readonly property real shortExtent: Math.max(6, (isVertical ? iconBox.height : iconBox.width) * 0.2)
            readonly property real longExtent: (isVertical ? iconBox.height : iconBox.width) * (task.model.IsGroupParent ? 0.3 : 0.4)

            // Set both dims; one stays fixed (thickness), the other animates
            width: isVertical ? barThickness : (task.model.IsActive ? longExtent : shortExtent)
            height: isVertical ? (task.model.IsActive ? longExtent : shortExtent) : barThickness
            radius: Math.min(width, height) / 2

            // Dot presence shortens the bar just a little and shifts the combo to be centered
            readonly property bool hasDot: task.model.IsGroupParent
            // Dot is a small circle matching the bar's thickness, so the
            // bar+dot combo centering stays stable at all times.
            readonly property real dotExtent: barThickness
            readonly property real dotHeight: barThickness
            readonly property real dotSpacing: 2
            // Actual extra width the dot occupies (used for precise centering)
            readonly property real comboExtent: hasDot ? dotExtent + dotSpacing : 0

            // Only the length changes (inactive short -> active long); that
            // one keeps the OutBack bounce. The thickness dimension is fixed,
            // so its Behavior never fires and simply guards against jitter.
            Behavior on width {
                NumberAnimation { duration: 250 * task.animMul; easing.type: customIndicator.isVertical ? Easing.OutQuad : Easing.OutBack }
            }
            Behavior on height {
                NumberAnimation { duration: 250 * task.animMul; easing.type: customIndicator.isVertical ? Easing.OutBack : Easing.OutQuad }
            }

            // Position: 0 bottom, 1 top, 2 left, 3 right (inside the icon area)
            // Offset relative to the container (which is centered on the icon),
            // so the bar's center stays at a fixed distance from the chosen edge
            // and it thickens symmetrically (not upward-only).
            readonly property int pos: Plasmoid.configuration.indicatorPosition
            // Center is derived from iconBox directly, so the bar always stays
            // centered under the icon — even when the highlight background is
            // enlarged to cover the whole icon+text button.
            x: pos === 2 ? iconBox.x + 2.5 - width / 2
             : pos === 3 ? iconBox.x + iconBox.width - 2.5 - width / 2
             // When a dot is present, shift the bar left so the bar+dot
             // combo (not just the bar) is visually centered on the icon.
             : iconBox.x + iconBox.width / 2 - (width + (hasDot ? comboExtent : 0)) / 2
            y: pos === 0 ? iconBox.y + iconBox.height - 2.5 - height / 2
             : pos === 1 ? iconBox.y + 2.5 - height / 2
             // Vertical bars: same combo-centering when the dot is present.
             : iconBox.y + iconBox.height / 2 - (height + (hasDot ? comboExtent : 0)) / 2

            // Dot for multi-window groups (at the end of the bar)
            Rectangle {
                id: groupDot
                visible: customIndicator.hasDot
                width: customIndicator.dotExtent
                height: customIndicator.dotHeight
                radius: Math.min(width, height) / 2
                color: customIndicator.color
                x: customIndicator.isVertical
                    ? (customIndicator.width - width) / 2
                    : customIndicator.width + customIndicator.dotSpacing
                y: customIndicator.isVertical
                    ? customIndicator.height + customIndicator.dotSpacing
                    : (customIndicator.height - height) / 2
            }
        }

    PlasmaComponents3.Label {
        id: label

        visible: (task.inPopup || !task.tasksRoot.iconsOnly && !task.model.IsLauncher
            && (parent.width - iconBox.height - Kirigami.Units.smallSpacing) >= TaskManagerApplet.LayoutMetrics.spaceRequiredToShowText())

        anchors {
            fill: parent
            leftMargin: taskFrame.margins.left + iconBox.width + TaskManagerApplet.LayoutMetrics.labelMargin
            topMargin: taskFrame.margins.top
            rightMargin: taskFrame.margins.right + (task.audioStreamIcon !== null && task.audioStreamIcon.visible ? (task.audioStreamIcon.width + TaskManagerApplet.LayoutMetrics.labelMargin) : 0)
            bottomMargin: taskFrame.margins.bottom
        }

        wrapMode: (maximumLineCount === 1) ? Text.NoWrap : Text.Wrap
        elide: Text.ElideRight
        textFormat: Text.PlainText
        verticalAlignment: Text.AlignVCenter
        maximumLineCount: Plasmoid.configuration.maxTextLines || undefined

        // The accessible item of this element is only used for debugging
        // purposes, and it will never gain focus (thus it won't interfere
        // with screenreaders).
        Accessible.ignored: !visible
        Accessible.name: parent.Accessible.name + "-labelhint"

        // use State to avoid unnecessary re-evaluation when the label is invisible
        states: State {
            name: "labelVisible"
            when: label.visible

            PropertyChanges {
                label.text: task.model.display
            }
        }
    }

    states: [
        State {
            name: "launcher"
            when: task.model.IsLauncher

            PropertyChanges {
                frame.basePrefix: ""
            }
        },
        State {
            name: "attention"
            when: task.model.IsDemandingAttention || (task.smartLauncherItem && task.smartLauncherItem.urgent)

            PropertyChanges {
                frame.basePrefix: task.useThemeDecorations ? "attention" : ""
            }
        },
        State {
            name: "minimized"
            when: task.model.IsMinimized

            PropertyChanges {
                frame.basePrefix: task.useThemeDecorations ? "minimized" : ""
            }
            StateChangeScript {
                script: {
                    if (entryCooldown.running) return;
                    minimizeAnim.start();
                }
            }
        },
        State {
            name: "active"
            when: task.model.IsActive

            PropertyChanges {
                frame.basePrefix: task.useThemeDecorations ? "focus" : ""
            }
        }
    ]

    // Timer removed — minimizeAnim is now started directly from StateChangeScript.

    Component.onCompleted: {
        // Store decoration and launcher status for ghost exit animation
        closingDecoration = model ? model.decoration : null;
        closingIsLauncher = model ? model.IsLauncher : false;

        if (!inPopup && model.IsWindow) {
            const component = Qt.createComponent("GroupExpanderOverlay.qml");
            component.createObject(task);
            component.destroy();
            updateAudioStreams({delay: false});
        }

        if (!inPopup && !model.IsWindow) {
            taskInitComponent.createObject(task);
        }
        // Entry animation only for truly new windows (skip windows spawned from pinned launchers)
        if (model.IsWindow && !model.IsLauncher && !model.HasLauncher) {
            icon.opacity = 0.0;
            entrySlide.y = 30;
            entryAnim.start();
        }
        // Bump feedback for windows opened from pinned launchers (first window)
        if (model.IsWindow && model.HasLauncher) {
            if (bumpAnim) {
                bumpAnim.start();
            }
        }
        // Reappear animation for pinned launchers in icons-only mode
        // (e.g. after the last window closes and the launcher becomes visible again).
        // Uses launcherReappearAnim: bounce down + OutBack spring (y only).
        if (!inPopup && tasksRoot.iconsOnly && model.IsLauncher && !model.IsWindow && !model.IsStartup) {
            launcherReappearAnim.start();
        }
        completed = true;
        entryCooldown.start();
    }
}