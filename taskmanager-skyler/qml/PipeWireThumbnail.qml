/*
    SPDX-FileCopyrightText: 2020 Aleix Pol Gonzalez <aleixpol@kde.org>

    SPDX-License-Identifier: LGPL-2.0-or-later
*/

import QtQuick
import org.kde.pipewire as PipeWire
import org.kde.taskmanager as TaskManager

PipeWire.PipeWireSourceItem {
    id: pipeWireSourceItem

    readonly property alias hasThumbnail: pipeWireSourceItem.ready

    // Hold off requesting the screencast until the window id has been stable
    // for a moment. A window can vanish (closed, or a reused ListView delegate
    // switching to another window) right as the model changes; requesting
    // immediately then races KWin and logs
    //   error creating screencast "Could not find window id {...}"
    // The Loader also keeps a request from being created with no uuid at all.
    property var pendingUuid: thumbnailSourceItem.winId ?? ""
    property var settledUuid: ""

    onPendingUuidChanged: {
        if (pendingUuid === "") {
            settleTimer.stop()
            settledUuid = ""
        } else if (pendingUuid !== settledUuid) {
            settleTimer.restart()
        }
    }

    Component.onCompleted: if (pendingUuid !== "") settleTimer.start()

    Timer {
        id: settleTimer
        interval: 80
        onTriggered: pipeWireSourceItem.settledUuid = pipeWireSourceItem.pendingUuid
    }

    anchors.fill: parent

    Loader {
        id: screencastLoader
        active: pipeWireSourceItem.settledUuid !== ""
        sourceComponent: TaskManager.ScreencastingRequest {
            uuid: pipeWireSourceItem.settledUuid
        }
    }

    nodeId: screencastLoader.item ? screencastLoader.item.nodeId : 0
}
