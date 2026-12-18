/*
    Menú contextual a partir de una lista de acciones.
    Adaptado de ActionMenu.qml de Kicker (Plasma):
    SPDX-FileCopyrightText: 2013 Aurélien Gâteau <agateau@kde.org>
    SPDX-FileCopyrightText: 2014-2015 Eike Hein <hein@kde.org>
    SPDX-FileCopyrightText: 2024 ivan tkachenko <me@ratijas.tk>
    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick

import org.kde.plasma.extras as PlasmaExtras

QtObject {
    id: root

    property Item visualParent

    // [{ text, icon, actionId, actionArgument, type: "separator" | "title", subActions }]
    property var actionList

    readonly property bool opened: menu ? (menu.status !== PlasmaExtras.Menu.Closed) : false

    property PlasmaExtras.Menu menu

    signal actionClicked(string actionId, var actionArgument)
    signal closed()

    onOpenedChanged: {
        if (!opened) {
            closed();
        }
    }

    function open(x, y) {
        if (menu) {
            menu.destroy();
        }
        if (!actionList) {
            return;
        }
        menu = menuComponent.createObject(root);
        fill(menu, actionList);
        menu.open(x, y);
    }

    function fill(target, items) {
        for (const item of items) {
            if (item.subActions) {
                const sub = submenuItemComponent.createObject(target, { actionItem: item });
                fill(sub.submenu, item.subActions);
            } else {
                menuItemComponent.createObject(target, { actionItem: item });
            }
        }
    }

    readonly property list<QtObject> components: [
        Component {
            id: menuComponent

            PlasmaExtras.Menu {
                visualParent: root.visualParent
            }
        },

        Component {
            id: submenuItemComponent

            PlasmaExtras.MenuItem {
                id: submenuItem

                required property var actionItem

                text: actionItem.text ?? ""
                icon: actionItem.icon ?? null

                readonly property PlasmaExtras.Menu submenu: PlasmaExtras.Menu {
                    visualParent: submenuItem.action
                }
            }
        },

        Component {
            id: menuItemComponent

            PlasmaExtras.MenuItem {
                required property var actionItem

                text: actionItem.text ?? ""
                enabled: actionItem.type !== "title" && (actionItem.enabled ?? true)
                separator: actionItem.type === "separator"
                section: actionItem.type === "title"
                icon: actionItem.icon ?? null
                checkable: actionItem.checkable ?? false
                checked: actionItem.checked ?? false

                onClicked: root.actionClicked(actionItem.actionId, actionItem.actionArgument)
            }
        }
    ]
}
