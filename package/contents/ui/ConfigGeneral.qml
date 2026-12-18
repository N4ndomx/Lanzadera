/*
    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import QtQuick.Controls as QQC2

import org.kde.iconthemes as KIconThemes
import org.kde.kcmutils as KCM
import org.kde.kirigami as Kirigami

KCM.SimpleKCM {
    property string cfg_icon
    property string cfg_viewMode

    readonly property var viewModes: ["grid", "categories", "list"]
    property alias cfg_columns: columnsSpin.value
    property alias cfg_rows: rowsSpin.value
    property alias cfg_spacing: spacingSlider.value

    Kirigami.FormLayout {
        QQC2.Button {
            Kirigami.FormData.label: i18n("Panel icon:")
            icon.name: cfg_icon
            icon.width: Kirigami.Units.iconSizes.large
            icon.height: Kirigami.Units.iconSizes.large
            implicitWidth: Kirigami.Units.iconSizes.large + Kirigami.Units.largeSpacing * 2
            implicitHeight: implicitWidth
            onClicked: iconDialog.open()

            KIconThemes.IconDialog {
                id: iconDialog
                onIconNameChanged: cfg_icon = iconDialog.iconName || "view-app-grid-symbolic"
            }
        }

        QQC2.ComboBox {
            Kirigami.FormData.label: i18n("View:")
            model: [i18n("Grid"), i18n("By Category"), i18n("List")]
            currentIndex: Math.max(0, viewModes.indexOf(cfg_viewMode))
            onActivated: index => cfg_viewMode = viewModes[index]
        }

        QQC2.SpinBox {
            id: columnsSpin
            Kirigami.FormData.label: i18n("Columns:")
            from: 3
            to: 12
        }

        QQC2.SpinBox {
            id: rowsSpin
            Kirigami.FormData.label: i18n("Visible rows:")
            from: 2
            to: 8
        }

        QQC2.Slider {
            id: spacingSlider
            Kirigami.FormData.label: i18n("App spacing:")
            implicitWidth: Kirigami.Units.gridUnit * 12
            from: 0
            to: 100
            stepSize: 10
            snapMode: QQC2.Slider.SnapAlways
        }

        QQC2.Label {
            text: spacingSlider.value === 50
                ? i18n("%1 % (default)", spacingSlider.value)
                : i18n("%1 %", spacingSlider.value)
            opacity: 0.7
        }
    }
}
