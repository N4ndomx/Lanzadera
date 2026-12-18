/*
    Barra de desplazamiento fina, sin carril, que se queda en el margen.
    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import QtQuick.Templates as T

import org.kde.kirigami as Kirigami

T.ScrollBar {
    id: bar

    implicitWidth: 8
    padding: 2
    visible: size < 1
    minimumSize: 0.08

    contentItem: Rectangle {
        implicitWidth: 4
        radius: width / 2
        color: Qt.alpha(Kirigami.Theme.textColor, bar.pressed ? 0.6 : (bar.hovered ? 0.45 : 0.25))
    }
}
