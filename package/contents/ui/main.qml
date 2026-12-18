/*
    Lanzadera — menú de aplicaciones en un panel centrado para Plasma 6.
    Este archivo es la capa de datos: aplicaciones, categorías, disposición
    (orden + carpetas) y favoritas.
    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import QtQml

import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasmoid
import org.kde.plasma.private.kicker as Kicker

PlasmoidItem {
    id: launcher

    // Siempre se muestra el botón; el panel es un Dialog propio (LauncherWindow).
    preferredRepresentation: fullRepresentation
    compactRepresentation: null
    fullRepresentation: PanelButton {}

    Plasmoid.icon: Plasmoid.configuration.icon

    // --- Datos públicos para la vista ---------------------------------------
    // Aplicación: { type: "app", id, name, icon, desc, row, key, descKey, obj }
    // Carpeta:    { type: "folder", id, name, apps: [aplicación, …] }
    property var apps: []            // Todas, en orden alfabético
    property var appsById: ({})
    property var categories: []      // [{ name, icon, ids: [id, …] }]
    property var entries: []         // Disposición de "Todas": apps y carpetas

    readonly property var favorites: Array.from(Plasmoid.configuration.favorites || [])
        .map(id => appsById[id])
        .filter(app => !!app)

    // Modelo "Todas las aplicaciones", plano y ordenado alfabéticamente.
    readonly property var appsModel: rootModel.count > 0 ? rootModel.modelForRow(0) : null

    // --- Utilidades ---------------------------------------------------------
    function normalize(text) {
        return (text || "").toLowerCase().normalize("NFD").replace(/[̀-ͯ]/g, "");
    }

    function launchApp(app) {
        if (appsModel && app) {
            appsModel.trigger(app.row, "", null);
        }
    }

    function triggerAction(app, actionId, actionArgument) {
        if (appsModel && app) {
            appsModel.trigger(app.row, actionId, actionArgument);
        }
    }

    // --- Construcción de los datos -----------------------------------------
    function rebuild() {
        const byId = {};
        const list = [];
        for (let i = 0; i < collector.count; ++i) {
            const o = collector.objectAt(i);
            if (!o || !o.name || o.isSeparator || o.hasChildren) {
                continue;
            }
            const id = o.favoriteId || ("row:" + o.row);
            if (byId[id]) {
                continue;
            }
            const app = {
                type: "app",
                id: id,
                name: o.name,
                icon: o.icon,
                desc: o.desc,
                row: o.row,
                key: normalize(o.name),
                descKey: normalize(o.desc),
                obj: o
            };
            byId[id] = app;
            list.push(app);
        }

        const cats = [];
        for (let i = 0; i < categoryCollector.count; ++i) {
            const c = categoryCollector.objectAt(i);
            if (!c || c.index === 0) {
                continue; // La fila 0 es "Todas las aplicaciones".
            }
            const ids = [];
            for (let j = 0; j < c.count; ++j) {
                const item = c.objectAt(j);
                if (item && byId[item.favoriteId] && !ids.includes(item.favoriteId)) {
                    ids.push(item.favoriteId);
                }
            }
            if (ids.length > 0) {
                ids.sort((a, b) => byId[a].key.localeCompare(byId[b].key));
                cats.push({ name: c.label, icon: c.categoryIcon, ids: ids });
            }
        }

        appsById = byId;
        apps = list;
        categories = cats;
        rebuildEntries();
    }

    // Une la disposición guardada con las aplicaciones instaladas ahora.
    // Las apps nuevas se añaden al final; las desinstaladas desaparecen.
    function rebuildEntries() {
        let saved = [];
        try {
            saved = JSON.parse(Plasmoid.configuration.layout || "[]");
        } catch (e) {
            saved = [];
        }

        const used = new Set();
        const take = id => {
            if (!appsById[id] || used.has(id)) {
                return null;
            }
            used.add(id);
            return appsById[id];
        };

        const out = [];
        for (const item of saved) {
            if (typeof item === "string") {
                const app = take(item);
                if (app) {
                    out.push(app);
                }
            } else if (item && Array.isArray(item.apps)) {
                const folderApps = item.apps.map(take).filter(app => !!app);
                if (folderApps.length >= 2) {
                    out.push({ type: "folder", id: item.id, name: item.name, apps: folderApps });
                } else if (folderApps.length === 1) {
                    out.push(folderApps[0]);
                }
            }
        }
        for (const app of apps) {
            if (!used.has(app.id)) {
                out.push(app);
            }
        }
        entries = out;
    }

    function saveEntries(list) {
        entries = list;
        Plasmoid.configuration.layout = JSON.stringify(list.map(e => e.type === "folder"
            ? { id: e.id, name: e.name, apps: e.apps.map(app => app.id) }
            : e.id));
    }

    // --- Orden y carpetas ---------------------------------------------------
    function moveEntry(from, to) {
        if (from < 0 || from >= entries.length || to === from || to === from + 1) {
            return;
        }
        const list = entries.slice();
        const moved = list.splice(from, 1)[0];
        list.splice(to > from ? to - 1 : to, 0, moved);
        saveEntries(list);
    }

    // Suelta la entrada "from" (una app) sobre "to": crea carpeta o la añade.
    function mergeEntries(from, to) {
        const list = entries.slice();
        const source = list[from];
        const target = list[to];
        if (!source || !target || from === to || source.type !== "app") {
            return;
        }
        if (target.type === "folder") {
            list[to] = Object.assign({}, target, { apps: target.apps.concat([source]) });
        } else {
            list[to] = {
                type: "folder",
                id: "folder-" + Date.now(),
                name: suggestFolderName(target, source),
                apps: [target, source]
            };
        }
        list.splice(from, 1);
        saveEntries(list);
    }

    function suggestFolderName(a, b) {
        for (const c of categories) {
            if (c.ids.includes(a.id) && c.ids.includes(b.id)) {
                return c.name;
            }
        }
        return i18n("Folder");
    }

    function folderIndex(folderId) {
        return entries.findIndex(e => e.type === "folder" && e.id === folderId);
    }

    function renameFolder(folderId, name) {
        const i = folderIndex(folderId);
        const clean = (name || "").trim() || i18n("Folder");
        if (i < 0 || entries[i].name === clean) {
            return;
        }
        const list = entries.slice();
        list[i] = Object.assign({}, list[i], { name: clean });
        saveEntries(list);
    }

    function removeFromFolder(folderId, appId) {
        const i = folderIndex(folderId);
        if (i < 0) {
            return;
        }
        const folder = entries[i];
        const app = folder.apps.find(a => a.id === appId);
        if (!app) {
            return;
        }
        const rest = folder.apps.filter(a => a.id !== appId);
        const list = entries.slice();
        // Una carpeta con una sola app deja de ser carpeta.
        list[i] = rest.length >= 2 ? Object.assign({}, folder, { apps: rest }) : rest[0];
        list.splice(i + 1, 0, app);
        saveEntries(list);
    }

    function dissolveFolder(folderId) {
        const i = folderIndex(folderId);
        if (i < 0) {
            return;
        }
        const list = entries.slice();
        list.splice(i, 1, ...entries[i].apps);
        saveEntries(list);
    }

    function resetLayout() {
        Plasmoid.configuration.layout = "";
        rebuildEntries();
    }

    // --- Favoritas ----------------------------------------------------------
    function isFavorite(appId) {
        return Array.from(Plasmoid.configuration.favorites || []).includes(appId);
    }

    function toggleFavorite(appId) {
        const list = Array.from(Plasmoid.configuration.favorites || []);
        const i = list.indexOf(appId);
        if (i >= 0) {
            list.splice(i, 1);
        } else {
            list.push(appId);
        }
        Plasmoid.configuration.favorites = list;
    }

    function addFavorite(appId) {
        if (!isFavorite(appId)) {
            toggleFavorite(appId);
        }
    }

    // --- Modelos de Plasma --------------------------------------------------
    Kicker.RootModel {
        id: rootModel

        autoPopulate: false
        appletInterface: launcher

        appNameFormat: 0 // Solo el nombre
        flat: true
        sorted: true
        showSeparators: false
        showAllApps: true
        showAllAppsCategorized: false
        showTopLevelItems: false
        showRecentApps: false
        showRecentDocs: false

        Component.onCompleted: {
            favoritesModel.initForClient("io.github.n4ndomx.lanzadera.favorites.instance-" + Plasmoid.id);
            refresh();
        }
    }

    // Lee los roles de "Todas las aplicaciones" como objetos simples.
    Instantiator {
        id: collector

        model: launcher.appsModel
        delegate: QtObject {
            required property int index
            required property var model
            readonly property int row: index
            readonly property string name: model.display ?? ""
            readonly property var icon: model.decoration
            readonly property string desc: model.description ?? ""
            readonly property string favoriteId: model.favoriteId ?? ""
            readonly property bool isSeparator: model.isSeparator ?? false
            readonly property bool hasChildren: model.hasChildren ?? false

            // Acciones nativas (añadir al escritorio, editar, desinstalar…).
            // Se leen solo al abrir el menú porque calcularlas cuesta.
            function actions() {
                return model.actionList;
            }
        }

        onObjectAdded: rebuildTimer.restart()
        onObjectRemoved: rebuildTimer.restart()
    }

    // Una fila por categoría; dentro, las apps de esa categoría.
    Instantiator {
        id: categoryCollector

        model: rootModel
        delegate: Instantiator {
            required property int index
            readonly property string label: rootModel.labelForRow(index)
            readonly property var categoryIcon: rootModel.data(rootModel.index(index, 0), Qt.DecorationRole)

            model: index > 0 ? rootModel.modelForRow(index) : null
            delegate: QtObject {
                required property var model
                readonly property string favoriteId: model.favoriteId ?? ""
            }

            onObjectAdded: rebuildTimer.restart()
            onObjectRemoved: rebuildTimer.restart()
        }

        onObjectAdded: rebuildTimer.restart()
        onObjectRemoved: rebuildTimer.restart()
    }

    Timer {
        id: rebuildTimer
        interval: 80
        onTriggered: launcher.rebuild()
    }

    Kicker.ProcessRunner {
        id: processRunner
    }

    Component.onCompleted: {
        // El botón abre nuestra ventana; Plasma no debe abrir su propio popup.
        if (Plasmoid.hasOwnProperty("activationTogglesExpanded")) {
            Plasmoid.activationTogglesExpanded = false;
        }
    }

    Plasmoid.contextualActions: [
        PlasmaCore.Action {
            text: i18n("Edit Applications…")
            icon.name: "kmenuedit"
            visible: Plasmoid.immutability !== PlasmaCore.Types.SystemImmutable
            onTriggered: processRunner.runMenuEditor()
        },
        PlasmaCore.Action {
            text: i18n("Reset Order and Folders")
            icon.name: "edit-reset"
            onTriggered: launcher.resetLayout()
        }
    ]
}
