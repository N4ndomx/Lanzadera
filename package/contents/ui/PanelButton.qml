/*
    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import QtQuick.Layouts

import org.kde.kirigami as Kirigami
import org.kde.plasma.plasmoid

Item {
    id: root

    Layout.minimumWidth: -1
    Layout.minimumHeight: -1
    Layout.maximumWidth: Kirigami.Units.iconSizes.huge
    Layout.maximumHeight: Kirigami.Units.iconSizes.huge

    function toggleWindow() {
        if (dash.visible && !dash.closing) {
            dash.close();
        } else {
            dash.open();
        }
    }

    Kirigami.Icon {
        anchors.fill: parent
        source: Plasmoid.configuration.icon
        active: mouseArea.containsMouse
    }

    MouseArea {
        id: mouseArea

        anchors.fill: parent
        hoverEnabled: !dash.visible
        activeFocusOnTab: true

        Accessible.name: Plasmoid.title
        Accessible.role: Accessible.Button

        Keys.onPressed: event => {
            if ([Qt.Key_Space, Qt.Key_Enter, Qt.Key_Return, Qt.Key_Select].includes(event.key)) {
                root.toggleWindow();
                event.accepted = true;
            }
        }

        // Al pulsar el botón, el panel abierto pierde el foco y se cierra solo:
        // se recuerda que estaba abierto para no volver a abrirlo.
        property bool wasOpen: false
        onPressed: wasOpen = dash.visible || Date.now() - dash.closedAt < 200
        onClicked: wasOpen ? dash.close() : dash.open()
    }

    // Atajo de teclado global (Meta / el que se configure en el widget).
    Connections {
        target: Plasmoid

        function onActivated() {
            root.toggleWindow();
        }
    }

    LauncherWindow {
        id: dash
        screenRect: Qt.rect(root.Screen.virtualX, root.Screen.virtualY, root.Screen.width, root.Screen.height)
    }
}
