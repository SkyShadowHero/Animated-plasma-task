/*
    SPDX-FileCopyrightText: 2013 Sebastian Kügler <sebas@kde.org>
    SPDX-FileCopyrightText: 2014 Martin Gräßlin <mgraesslin@kde.org>
    SPDX-FileCopyrightText: 2016 Kai Uwe Broulik <kde@privat.broulik.de>
    SPDX-FileCopyrightText: 2017 Roman Gilg <subdiff@gmail.com>
    SPDX-FileCopyrightText: 2020 Nate Graham <nate@kde.org>
    SPDX-FileCopyrightText: 2026 SkyShadowHero <a1233456333@163.com>

    SPDX-License-Identifier: GPL-3.0-only

    Windows 11 style media overlay for the preview card. The playback logic is
    taken from plasma-desktop's PlayerController.qml (LGPL-2.0-or-later);
    layout and styling follow the Win11 preview cards.
*/

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import org.kde.plasma.components as PlasmaComponents3
import org.kde.kirigami as Kirigami
import org.kde.plasma.private.mpris as Mpris

Item {
    id: root

    readonly property var player: toolTipDelegate.playerData
    readonly property bool isPlaying: root.player?.playbackStatus === Mpris.PlaybackStatus.Playing

    // True superellipse (x^3 + y^3 = 1) mask used by the Win11-style buttons.
    // Rasterised through Canvas so the curved outline stays anti-aliased.
    component Squircle: Canvas {
        id: squircle

        property color fillColor
        property color strokeColor: "transparent"
        property real strokeWidth: 0

        onFillColorChanged: requestPaint()
        onStrokeColorChanged: requestPaint()
        onStrokeWidthChanged: requestPaint()
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()

        onPaint: {
            const ctx = getContext("2d");
            ctx.clearRect(0, 0, width, height);

            const points = 128;
            const rx = Math.max(0, (width - strokeWidth) / 2);
            const ry = Math.max(0, (height - strokeWidth) / 2);
            const cx = width / 2;
            const cy = height / 2;

            ctx.beginPath();
            for (let i = 0; i < points; i++) {
                const t = (i / points) * Math.PI * 2;
                const c = Math.cos(t);
                const s = Math.sin(t);
                const x = Math.sign(c) * Math.pow(Math.abs(c), 2 / 3) * rx + cx;
                const y = Math.sign(s) * Math.pow(Math.abs(s), 2 / 3) * ry + cy;
                if (i === 0) {
                    ctx.moveTo(x, y);
                } else {
                    ctx.lineTo(x, y);
                }
            }
            ctx.closePath();

            ctx.fillStyle = fillColor;
            ctx.fill();

            if (strokeWidth > 0) {
                ctx.strokeStyle = strokeColor;
                ctx.lineWidth = strokeWidth;
                ctx.lineJoin = "round";
                ctx.stroke();
            }
        }
    }

    // Three controls only, docked to the bottom edge of the preview. Each
    // button carries its own light translucent mask; no card height is affected.
    RowLayout {
        id: controls

        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        spacing: 6

        component MediaButton: PlasmaComponents3.ToolButton {
            id: button

            property int iconSize: 18

            implicitWidth: 30
            implicitHeight: 30
            padding: 0
            hoverEnabled: true

            icon.width: button.iconSize
            icon.height: button.iconSize
            icon.color: Kirigami.Theme.textColor

            opacity: button.enabled ? 1 : 0.38
            Behavior on opacity {
                NumberAnimation { duration: 120; easing.type: Easing.OutQuad }
            }

            // Press-in feedback: the button shrinks slightly while clicked.
            scale: button.pressed ? 0.86 : 1
            Behavior on scale {
                NumberAnimation { duration: 120; easing.type: Easing.OutCubic }
            }

            background: Item {
                Squircle {
                    anchors.fill: parent
                    fillColor: Qt.alpha(Kirigami.Theme.backgroundColor, 0.84)
                    strokeColor: Qt.alpha(Kirigami.Theme.textColor, 0.10)
                    strokeWidth: 1
                }

                Squircle {
                    anchors.fill: parent
                    fillColor: Qt.alpha(Kirigami.Theme.textColor, button.pressed ? 0.18 : 0.08)
                    opacity: button.pressed || button.hovered ? 1 : 0
                    Behavior on opacity {
                        NumberAnimation { duration: 120; easing.type: Easing.OutQuad }
                    }
                }
            }
        }

        MediaButton {
            enabled: root.player?.canGoPrevious ?? false
            icon.name: mirrored ? "media-skip-forward" : "media-skip-backward"
            onClicked: root.player?.Previous()
        }

        MediaButton {
            iconSize: 20
            enabled: (root.isPlaying ? root.player?.canPause : root.player?.canPlay) ?? false
            icon.name: root.isPlaying ? "media-playback-pause" : "media-playback-start"
            onClicked: {
                if (!root.isPlaying) {
                    root.player?.Play();
                } else {
                    root.player?.Pause();
                }
            }
        }

        MediaButton {
            enabled: root.player?.canGoNext ?? false
            icon.name: mirrored ? "media-skip-backward" : "media-skip-forward"
            onClicked: root.player?.Next()
        }
    }
}
