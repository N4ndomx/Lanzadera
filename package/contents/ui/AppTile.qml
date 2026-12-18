/*
    Un elemento de la cuadrícula: una aplicación o una carpeta, con su nombre.
    Emite señales para abrir, menú contextual y arrastrar.
    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick

import org.kde.kirigami as Kirigami

Item {
    id: tile

    property var entry                  // App o carpeta (ver main.qml)
    property bool selected: false       // Selección con teclado
    property bool dropHighlight: false  // Hay algo a punto de soltarse encima
    property bool dimmed: false         // Es el elemento que se está arrastrando
    property bool dragEnabled: false

    readonly property bool isFolder: !!entry && entry.type === "folder"
    readonly property int iconSize: Math.round(Math.min(width * 0.62, height * 0.58, Kirigami.Units.gridUnit * 3.7))

    signal activated
    signal contextMenuRequested(real x, real y)
    signal dragStarted(real x, real y)
    signal dragMoved(real x, real y)
    signal dragFinished

    Accessible.name: entry ? entry.name : ""
    Accessible.role: Accessible.Button

    opacity: dimmed ? 0.25 : 1
    Behavior on opacity { NumberAnimation { duration: 120 } }

    // Resalte de selección con teclado.
    Rectangle {
        anchors.centerIn: content
        width: Math.min(tile.width - 4, tile.iconSize * 1.45)
        height: content.height + Kirigami.Units.largeSpacing * 2
        radius: Kirigami.Units.cornerRadius * 3
        color: Qt.alpha(Kirigami.Theme.textColor, 0.16)
        border.width: 1
        border.color: Qt.alpha(Kirigami.Theme.textColor, 0.2)
        opacity: tile.selected ? 1 : 0

        Behavior on opacity { NumberAnimation { duration: 120 } }
    }

    Column {
        id: content

        anchors.centerIn: parent
        spacing: Math.round(tile.iconSize * 0.12)

        Item {
            id: iconBox

            anchors.horizontalCenter: parent.horizontalCenter
            width: tile.iconSize
            height: tile.iconSize

            scale: mouseArea.pressed && !mouseArea.dragging ? 0.94
                : (tile.dropHighlight ? 1.12 : (mouseArea.containsMouse ? 1.05 : 1))
            opacity: mouseArea.pressed && !mouseArea.dragging ? 0.7 : 1

            Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
            Behavior on opacity { NumberAnimation { duration: 100 } }

            // Cuadro que anuncia "se creará / ampliará una carpeta".
            Rectangle {
                anchors.centerIn: parent
                width: parent.width * 1.12
                height: width
                radius: width * 0.24
                color: Qt.alpha(Kirigami.Theme.textColor, 0.22)
                border.width: 1
                border.color: Qt.alpha(Kirigami.Theme.textColor, 0.35)
                visible: tile.dropHighlight && !tile.isFolder
            }

            Kirigami.Icon {
                anchors.fill: parent
                visible: !tile.isFolder
                source: !tile.isFolder && tile.entry ? tile.entry.icon : ""
                animated: false
            }

            // Carpeta: cuadro translúcido con miniaturas en 3×3.
            Rectangle {
                anchors.fill: parent
                visible: tile.isFolder
                radius: width * 0.22
                color: Qt.alpha(Kirigami.Theme.textColor, tile.dropHighlight ? 0.3 : 0.18)
                border.width: 1
                border.color: Qt.alpha(Kirigami.Theme.textColor, 0.25)

                Grid {
                    anchors.centerIn: parent
                    columns: 3
                    spacing: Math.round(parent.width * 0.05)

                    Repeater {
                        model: tile.isFolder ? tile.entry.apps.slice(0, 9) : []

                        delegate: Kirigami.Icon {
                            required property var modelData
                            width: Math.round(tile.iconSize * 0.24)
                            height: width
                            source: modelData.icon
                            animated: false
                        }
                    }
                }
            }
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            width: tile.width * 0.92
            horizontalAlignment: Text.AlignHCenter

            text: tile.entry ? tile.entry.name : ""
            color: Kirigami.Theme.textColor
            elide: Text.ElideRight
            maximumLineCount: 1
            textFormat: Text.PlainText

            font.family: Kirigami.Theme.defaultFont.family
            font.pixelSize: Math.round(Kirigami.Units.gridUnit * 0.72)
        }
    }

    MouseArea {
        id: mouseArea

        property point pressPos
        property bool dragging: false

        anchors.centerIn: content
        width: Math.min(tile.width, tile.iconSize * 1.45)
        height: content.height + Kirigami.Units.largeSpacing * 2

        acceptedButtons: Qt.LeftButton | Qt.RightButton
        hoverEnabled: true
        cursorShape: dragging ? Qt.ClosedHandCursor : Qt.PointingHandCursor
        // Mientras se puede arrastrar, la lista de páginas no roba el gesto.
        preventStealing: tile.dragEnabled

        function finishDrag() {
            if (dragging) {
                dragging = false;
                tile.dragFinished();
            }
        }

        onPressed: mouse => {
            pressPos = Qt.point(mouse.x, mouse.y);
        }

        onPositionChanged: mouse => {
            if (!(mouse.buttons & Qt.LeftButton)) {
                return;
            }
            const p = mapToItem(tile, mouse.x, mouse.y);
            if (dragging) {
                tile.dragMoved(p.x, p.y);
            } else if (tile.dragEnabled
                       && Math.hypot(mouse.x - pressPos.x, mouse.y - pressPos.y) > Qt.styleHints.startDragDistance) {
                dragging = true;
                tile.dragStarted(p.x, p.y);
            }
        }

        onReleased: finishDrag()
        onCanceled: finishDrag()

        onClicked: mouse => {
            if (mouse.button === Qt.RightButton) {
                const p = mapToItem(tile, mouse.x, mouse.y);
                tile.contextMenuRequested(p.x, p.y);
            } else if (Math.hypot(mouse.x - pressPos.x, mouse.y - pressPos.y) <= Qt.styleHints.startDragDistance) {
                tile.activated();
            }
        }
    }
}
