/*
    Panel centrado: búsqueda y menú «···» arriba, categorías en pastillas,
    aplicaciones con desplazamiento vertical y fila de favoritas abajo.
    El fondo (cristal, desenfoque y esquinas) lo pone el tema de Plasma.
    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import QtQuick.Templates as T

import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasmoid

PlasmaCore.Dialog {
    id: win

    // Pantalla en la que se centra: la pone PanelButton.
    property rect screenRect

    flags: Qt.WindowStaysOnTopHint
    location: PlasmaCore.Types.Floating
    backgroundHints: PlasmaCore.Dialog.StandardBackground
    hideOnWindowDeactivate: false   // Lo hace focusCheck, para poder animar el cierre
    visible: false

    // --- Configuración -----------------------------------------------------
    readonly property int columns: Plasmoid.configuration.columns
    readonly property int rows: Plasmoid.configuration.rows
    readonly property real spacing: Plasmoid.configuration.spacing / 100   // 0 = juntas, 1 = muy separadas

    // --- Geometría ----------------------------------------------------------
    readonly property real unit: Kirigami.Units.gridUnit
    readonly property real padding: Math.round(unit * 0.6)
    readonly property real cellHeight: Math.round(unit * (6.4 + 2.2 * spacing))
    readonly property real cellWidth: Math.floor((panelWidth - 2 * padding) / columns)
    readonly property real panelWidth: Math.round(Math.min(columns * unit * (6.4 + 4.8 * spacing) + 2 * padding, screenRect.width * 0.9))
    // La fila cortada del final indica que hay más contenido debajo.
    readonly property real panelHeight: Math.round(Math.min((rows + 0.4) * cellHeight + unit * 5.2
        + (launcher.favorites.length > 0 ? dock.height : 0), screenRect.height * 0.85))

    // --- Estado ------------------------------------------------------------
    readonly property bool searching: searchInput.text.length > 0
    property int category: -1                 // -1 = Todas
    // Vista: "grid" (cuadrícula), "categories" (por categorías) o "list" (lista)
    readonly property string viewMode: ["grid", "categories", "list"].includes(Plasmoid.configuration.viewMode)
        ? Plasmoid.configuration.viewMode : "grid"
    readonly property bool arranging: viewMode === "grid" && !searching && category === -1
    property var shown: launcher.entries
    property var sections: []                 // Vista por categorías: [{ name, icon, apps, offset }]
    // Cuánto avanza la selección con las flechas arriba/abajo.
    readonly property int rowStep: viewMode === "list" ? 1 : columns
    // Sección que está arriba del todo en la vista por categorías.
    readonly property string visibleSection: {
        // contentHeight/count fuerzan a recalcular cuando se crean las secciones.
        const ready = sectionsView.count > 0 && sectionsView.contentHeight > 0;
        const i = ready ? sectionsView.indexAt(unit, sectionsView.contentY + unit) : -1;
        return i >= 0 && i < sections.length ? sections[i].name : "";
    }
    property int currentIndex: -1
    property bool closing: false              // Animación de cierre en curso
    property double closedAt: 0               // Para que el botón no lo reabra al cerrarlo

    // Carpeta abierta
    property string openFolderId: ""
    readonly property var openFolder: {
        const i = launcher.folderIndex(openFolderId);
        return i >= 0 ? launcher.entries[i] : null;
    }

    // Arrastre
    property var dragEntry: null
    property int dragFrom: -1
    property point dragOffset
    property point dragPos
    property string dropMode: ""              // "", "insert", "merge", "dock"
    property int dropIndex: -1

    // Menú contextual
    property var menuTarget: null             // { entry, folderId }

    // Color del texto del tema con transparencia: vale para temas claros y oscuros.
    function tint(alpha) {
        return Qt.alpha(Kirigami.Theme.textColor, alpha);
    }

    // --- Abrir / cerrar ----------------------------------------------------
    function place() {
        x = Math.round(screenRect.x + (screenRect.width - width) / 2);
        y = Math.round(screenRect.y + (screenRect.height - height) / 2);
    }

    onWidthChanged: place()
    onHeightChanged: place()
    onScreenRectChanged: place()

    function open() {
        if (visible && !closing) {
            return;
        }
        // Si se estaba cerrando, se cancela el cierre y se vuelve a abrir.
        closeAnim.stop();
        closing = false;
        openFolderId = "";
        category = -1;
        searchInput.text = "";
        cancelDrag();
        updateShown();
        currentIndex = -1;
        scrollToTop();
        categoryScroll.stop();
        categoryBar.positionViewAtBeginning();
        place();
        // Invisible antes de mostrarse, para que no parpadee al empezar la animación.
        stage.opacity = 0;
        visible = true;
        openAnim.restart();
        place();
        requestActivate();
        searchInput.forceActiveFocus();
    }

    function close() {
        if (!visible || closing) {
            return;
        }
        closing = true;
        cancelDrag();
        openAnim.stop();
        closeAnim.start();
    }

    // Al perder el foco (clic fuera, otra ventana) se cierra, salvo que el foco
    // lo tenga el menú contextual.
    readonly property bool windowActive: win.active
    onWindowActiveChanged: focusCheck.restart()

    onVisibleChanged: {
        if (!visible) {
            closedAt = Date.now();
            openAnim.stop();
            closeAnim.stop();
            closing = false;
            cancelDrag();
        }
    }

    function launch(app) {
        if (closing) {
            return; // Evita abrir la app dos veces con un doble clic
        }
        launcher.launchApp(app);
        close();
    }

    function activate(entry) {
        if (entry.type === "folder") {
            showFolder(entry.id, false);
        } else {
            launch(entry);
        }
    }

    function handleEscape() {
        if (openFolderId) {
            hideFolder();
        } else if (searching) {
            searchInput.text = "";
        } else {
            close();
        }
    }

    // --- Contenido mostrado --------------------------------------------------
    function searchApps(q) {
        const scored = [];
        for (const app of launcher.apps) {
            let score = -1;
            if (app.key.startsWith(q)) {
                score = 0;
            } else if (app.key.split(/[\s\-_.]+/).some(w => w.startsWith(q))) {
                score = 1;
            } else if (app.key.includes(q)) {
                score = 2;
            } else if (app.descKey.includes(q)) {
                score = 3;
            }
            if (score >= 0) {
                scored.push({ app, score });
            }
        }
        scored.sort((a, b) => a.score - b.score);
        return scored.map(s => s.app);
    }

    function letterOf(app) {
        const c = app && app.key ? app.key.charAt(0).toUpperCase() : "";
        return /[A-Z]/.test(c) ? c : "#";
    }

    onViewModeChanged: updateShown()

    function categoryApps(index) {
        return launcher.categories[index].ids.map(id => launcher.appsById[id]).filter(a => !!a);
    }

    function updateShown() {
        const q = launcher.normalize(searchInput.text.trim());
        const hasCategory = category >= 0 && category < launcher.categories.length;

        if (viewMode === "categories") {
            // Secciones por categoría; al buscar, solo las que tienen coincidencias.
            const matches = q ? new Set(searchApps(q).map(a => a.id)) : null;
            const list = [];
            let offset = 0;
            for (const c of launcher.categories) {
                const apps = c.ids
                    .filter(id => !matches || matches.has(id))
                    .map(id => launcher.appsById[id])
                    .filter(a => !!a);
                if (apps.length > 0) {
                    list.push({ name: c.name, icon: c.icon, apps: apps, offset: offset });
                    offset += apps.length;
                }
            }
            sections = list;
            shown = [].concat(...list.map(s => s.apps));
        } else if (q) {
            shown = searchApps(q);
        } else if (hasCategory) {
            shown = categoryApps(category);
        } else {
            // La cuadrícula usa la disposición propia (orden + carpetas);
            // la lista, todas las apps en orden alfabético.
            shown = viewMode === "grid" ? launcher.entries : launcher.apps;
        }
    }

    function setCategory(index) {
        if (viewMode === "categories") {
            // En esta vista las categorías no filtran: saltan a su sección.
            searchInput.text = "";
            category = -1;
            const name = index >= 0 ? launcher.categories[index].name : "";
            const s = sections.findIndex(x => x.name === name);
            sectionsView.positionViewAtIndex(Math.max(0, s), ListView.Beginning);
            return;
        }
        searchInput.text = "";
        category = index;
        updateShown();
        currentIndex = -1;
        scrollToTop();
    }

    function setViewMode(mode) {
        if (mode === viewMode) {
            return;
        }
        Plasmoid.configuration.viewMode = mode;
        openFolderId = "";
        category = -1;
        currentIndex = -1;
        updateShown();
        scrollToTop();
    }

    // --- Desplazamiento ------------------------------------------------------
    readonly property Flickable activeView: viewMode === "grid" ? gridView
        : (viewMode === "list" ? appList : sectionsView)

    function scrollBy(view, delta) {
        const maxY = Math.max(view.originY, view.originY + view.contentHeight - view.height);
        view.contentY = Math.max(view.originY, Math.min(maxY, view.contentY + delta));
    }

    function scrollToTop() {
        gridView.contentY = 0;
        appList.positionViewAtBeginning();
        sectionsView.positionViewAtBeginning();
    }

    // Desplaza lo justo para que se vea la franja [top, top + height].
    function revealRange(view, top, height) {
        if (top < view.contentY) {
            scrollBy(view, top - view.contentY);
        } else if (top + height > view.contentY + view.height) {
            scrollBy(view, top + height - view.contentY - view.height);
        }
    }

    function revealCurrent() {
        if (currentIndex < 0) {
            return;
        }
        if (viewMode === "grid") {
            revealRange(gridView, Math.floor(currentIndex / columns) * cellHeight, cellHeight);
        } else if (viewMode === "list") {
            appList.positionViewAtIndex(currentIndex, ListView.Contain);
        } else {
            const s = sections.findIndex(x => currentIndex >= x.offset && currentIndex < x.offset + x.apps.length);
            if (!sectionsView.itemAtIndex(s)) {
                sectionsView.positionViewAtIndex(s, ListView.Contain);
            }
            const item = sectionsView.itemAtIndex(s);
            if (item) {
                const row = Math.floor((currentIndex - sections[s].offset) / columns);
                revealRange(sectionsView, item.y + sectionsView.headerHeight + row * cellHeight, cellHeight);
            }
        }
    }

    // RePág / AvPág.
    function pageStep(direction) {
        scrollBy(activeView, direction * activeView.height * 0.9);
    }

    // --- Navegación con teclado -------------------------------------------
    function select(index) {
        if (shown.length === 0) {
            currentIndex = -1;
            return;
        }
        currentIndex = Math.max(0, Math.min(shown.length - 1, index));
        revealCurrent();
    }

    // --- Carpetas ----------------------------------------------------------
    function showFolder(folderId, rename) {
        const i = launcher.folderIndex(folderId);
        if (i < 0) {
            return;
        }
        openFolderId = folderId;
        folderTitle.text = launcher.entries[i].name;
        folderAnim.restart();
        if (rename) {
            folderTitle.forceActiveFocus();
            folderTitle.selectAll();
        } else {
            searchInput.forceActiveFocus();
        }
    }

    function hideFolder() {
        if (folderTitle.activeFocus) {
            commitFolderTitle();
        }
        openFolderId = "";
        searchInput.forceActiveFocus();
    }

    function commitFolderTitle() {
        if (openFolderId) {
            launcher.renameFolder(openFolderId, folderTitle.text);
        }
    }

    // --- Arrastrar y soltar -------------------------------------------------
    property bool dropAtRowEnd: false

    function startDrag(entry, index, offset, pos) {
        dragEntry = entry;
        dragFrom = index;
        dragOffset = offset;
        dragPos = pos;
        currentIndex = -1;
        updateDropTarget();
    }

    function moveDrag(pos) {
        dragPos = pos;
        updateDropTarget();
    }

    function finishDrag() {
        if (!dragEntry) {
            return;
        }
        if (dropMode === "merge") {
            launcher.mergeEntries(dragFrom, dropIndex);
        } else if (dropMode === "insert") {
            launcher.moveEntry(dragFrom, dropIndex);
        } else if (dropMode === "dock") {
            launcher.addFavorite(dragEntry.id);
        }
        cancelDrag();
    }

    function cancelDrag() {
        dragEntry = null;
        dragFrom = -1;
        dropMode = "";
        dropIndex = -1;
        dropAtRowEnd = false;
    }

    function updateDropTarget() {
        dropMode = "";
        dropIndex = -1;
        dropAtRowEnd = false;

        // ¿Encima de la barra de favoritas?
        if (dragEntry.type === "app" && dock.visible) {
            const d = stage.mapToItem(dock, dragPos.x, dragPos.y);
            if (d.x >= 0 && d.y >= 0 && d.x <= dock.width && d.y <= dock.height) {
                dropMode = "dock";
                return;
            }
        }

        const p = stage.mapToItem(gridView, dragPos.x, dragPos.y);
        if (p.y < 0 || p.y >= gridView.height) {
            return;
        }
        const gx = p.x / cellWidth;
        const gy = (p.y + gridView.contentY) / cellHeight;
        const col = Math.max(0, Math.min(columns - 1, Math.floor(gx)));
        const row = Math.floor(gy);
        const index = row * columns + col;

        if (index >= shown.length) {
            dropMode = "insert";
            dropIndex = shown.length;
            dropAtRowEnd = true;
            return;
        }

        const rx = gx - col;
        const ry = gy - row;
        const overIcon = Math.abs(rx - 0.5) < 0.28 && Math.abs(ry - 0.42) < 0.3;

        if (overIcon && index !== dragFrom && dragEntry.type === "app") {
            dropMode = "merge";
            dropIndex = index;
        } else if (index !== dragFrom) {
            dropMode = "insert";
            dropAtRowEnd = rx >= 0.5;
            dropIndex = dropAtRowEnd ? index + 1 : index;
        }
    }

    // --- Menú contextual ----------------------------------------------------
    function openMenu(entry, folderId, item, x, y) {
        menuTarget = { entry: entry, folderId: folderId };
        const list = [];

        if (entry.type === "folder") {
            list.push({ text: i18n("Open Folder"), icon: "folder-open", actionId: "_openFolder" });
            list.push({ text: i18n("Rename…"), icon: "edit-rename", actionId: "_rename" });
            list.push({ type: "separator" });
            list.push({ text: i18n("Ungroup Folder"), icon: "edit-delete-remove", actionId: "_dissolve" });
        } else {
            const favorite = launcher.isFavorite(entry.id);
            list.push({ text: i18n("Open"), icon: "media-playback-start-symbolic", actionId: "_open" });
            list.push(favorite
                ? { text: i18n("Remove from Favorites"), icon: "bookmark-remove", actionId: "_favorite" }
                : { text: i18n("Add to Favorites"), icon: "bookmark-new", actionId: "_favorite" });
            if (folderId) {
                list.push({ text: i18n("Remove from Folder"), icon: "folder-open", actionId: "_unfolder" });
            }
            const nativeActions = entry.obj ? entry.obj.actions() : null;
            if (nativeActions && nativeActions.length > 0) {
                list.push({ type: "separator" });
                for (const action of Array.from(nativeActions)) {
                    list.push(action);
                }
            }
        }

        actionMenu.visualParent = item;
        actionMenu.actionList = list;
        actionMenu.open(x, y);
    }

    // Menú del botón «···».
    function openViewMenu() {
        menuTarget = null;
        const view = (mode, text) => ({
            text: text, actionId: "_view", actionArgument: mode, checkable: true, checked: viewMode === mode
        });
        actionMenu.visualParent = moreButton;
        actionMenu.actionList = [
            view("grid", i18n("Grid")),
            view("categories", i18n("By Category")),
            view("list", i18n("List")),
            { type: "separator" },
            { text: i18n("Configure Lanzadera…"), icon: "configure", actionId: "_configure" }
        ];
        actionMenu.open(0, moreButton.height + Kirigami.Units.smallSpacing);
    }

    function handleAction(actionId, actionArgument) {
        if (actionId === "_view") {
            setViewMode(actionArgument);
            return;
        }
        if (actionId === "_configure") {
            close();
            Plasmoid.internalAction("configure").trigger();
            return;
        }
        const target = menuTarget;
        if (!target) {
            return;
        }
        const entry = target.entry;
        switch (actionId) {
        case "_open":
            launch(entry);
            break;
        case "_favorite":
            launcher.toggleFavorite(entry.id);
            break;
        case "_unfolder":
            launcher.removeFromFolder(target.folderId, entry.id);
            if (launcher.folderIndex(target.folderId) < 0) {
                hideFolder();
            }
            break;
        case "_openFolder":
            showFolder(entry.id, false);
            break;
        case "_rename":
            showFolder(entry.id, true);
            break;
        case "_dissolve":
            launcher.dissolveFolder(entry.id);
            break;
        default:
            // Acción nativa de Plasma (añadir al escritorio, editar, desinstalar…).
            launcher.triggerAction(entry, actionId, actionArgument);
            close();
        }
    }

    mainItem: FocusScope {
        id: stage

        width: win.panelWidth
        height: win.panelHeight
        focus: true

        Keys.onEscapePressed: win.handleEscape()

        Connections {
            target: launcher
            function onEntriesChanged() { win.updateShown(); }
            function onAppsChanged() { win.updateShown(); }
            function onCategoriesChanged() {
                if (win.category >= launcher.categories.length) {
                    win.category = -1;
                }
                win.updateShown();
            }
        }

        // Animación de apertura: corre una sola vez y solo afecta al contenido.
        // La duración sigue la velocidad de animaciones de KDE (0 = sin animación).
        ParallelAnimation {
            id: openAnim

            NumberAnimation { target: stage; property: "opacity"; from: 0; to: 1; duration: Kirigami.Units.longDuration; easing.type: Easing.OutCubic }
            NumberAnimation { target: stage; property: "scale"; from: 0.95; to: 1; duration: Kirigami.Units.longDuration; easing.type: Easing.OutCubic }
        }

        SequentialAnimation {
            id: closeAnim

            ParallelAnimation {
                NumberAnimation { target: stage; property: "opacity"; to: 0; duration: Kirigami.Units.longDuration * 0.75; easing.type: Easing.InCubic }
                NumberAnimation { target: stage; property: "scale"; to: 0.95; duration: Kirigami.Units.longDuration * 0.75; easing.type: Easing.InCubic }
            }
            ScriptAction { script: win.visible = false }
        }

        // Pequeña espera para no confundir el paso del foco al menú con perderlo.
        Timer {
            id: focusCheck
            interval: 40
            onTriggered: {
                if (win.visible && !win.windowActive && !actionMenu.opened) {
                    win.close();
                }
            }
        }

        ActionMenu {
            id: actionMenu
            onActionClicked: (actionId, actionArgument) => win.handleAction(actionId, actionArgument)
            onClosed: focusCheck.restart()
        }

        // Al arrastrar cerca del borde superior o inferior, se desplaza.
        Timer {
            interval: 16
            repeat: true
            running: win.dragEntry !== null && win.dropMode !== "dock"
            onTriggered: {
                const y = stage.mapToItem(gridView, win.dragPos.x, win.dragPos.y).y;
                const edge = win.cellHeight * 0.3;
                const step = y < edge ? -8 : (y > gridView.height - edge ? 8 : 0);
                if (step !== 0) {
                    const before = gridView.contentY;
                    win.scrollBy(gridView, step);
                    if (gridView.contentY !== before) {
                        win.updateDropTarget();
                    }
                }
            }
        }

        // --- Cabecera: búsqueda y menú --------------------------------------
        Item {
            id: header

            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: win.padding
            anchors.rightMargin: win.padding
            height: Math.round(win.unit * 2.6)

            Kirigami.Icon {
                id: searchIcon

                anchors.left: parent.left
                anchors.leftMargin: Kirigami.Units.smallSpacing
                anchors.verticalCenter: parent.verticalCenter
                width: Kirigami.Units.iconSizes.smallMedium
                height: width
                source: "edit-find-symbolic"
                color: win.tint(0.75)
                isMask: true
            }

            Text {
                anchors.fill: searchInput
                verticalAlignment: Text.AlignVCenter
                visible: searchInput.text.length === 0
                text: i18n("Applications")
                color: win.tint(0.6)
                elide: Text.ElideRight
                font: searchInput.font
            }

            TextInput {
                id: searchInput

                anchors.left: searchIcon.right
                anchors.leftMargin: Kirigami.Units.largeSpacing
                anchors.right: clearButton.left
                anchors.rightMargin: Kirigami.Units.smallSpacing
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                verticalAlignment: TextInput.AlignVCenter

                focus: true
                clip: true
                color: Kirigami.Theme.textColor
                selectionColor: Kirigami.Theme.highlightColor
                selectedTextColor: Kirigami.Theme.highlightedTextColor
                font.family: Kirigami.Theme.defaultFont.family
                font.pixelSize: Math.round(win.unit * 1.2)

                Accessible.name: i18n("Search applications")

                onTextChanged: {
                    if (win.openFolderId) {
                        win.hideFolder();
                    }
                    win.updateShown();
                    win.scrollToTop();
                    // Se mira el texto y no win.searching, que aún no se ha actualizado aquí.
                    win.currentIndex = text.length > 0 && win.shown.length > 0 ? 0 : -1;
                }

                Keys.onPressed: event => {
                    const current = win.currentIndex;
                    switch (event.key) {
                    case Qt.Key_Left:
                    case Qt.Key_Backtab:
                        win.select(current - 1);
                        break;
                    case Qt.Key_Right:
                    case Qt.Key_Tab:
                        win.select(current + 1);
                        break;
                    case Qt.Key_Up:
                        win.select(current - win.rowStep);
                        break;
                    case Qt.Key_Down:
                        win.select(current < 0 ? 0 : current + win.rowStep);
                        break;
                    case Qt.Key_PageUp:
                        win.pageStep(-1);
                        break;
                    case Qt.Key_PageDown:
                        win.pageStep(1);
                        break;
                    case Qt.Key_Return:
                    case Qt.Key_Enter: {
                        const i = Math.max(0, current);
                        if (i < win.shown.length) {
                            win.activate(win.shown[i]);
                        }
                        break;
                    }
                    default:
                        return;
                    }
                    event.accepted = true;
                }
            }

            Kirigami.Icon {
                id: clearButton

                anchors.right: moreButton.left
                anchors.rightMargin: Kirigami.Units.largeSpacing
                anchors.verticalCenter: parent.verticalCenter
                width: Kirigami.Units.iconSizes.small
                height: width
                visible: win.searching
                source: "edit-clear-symbolic"
                color: win.tint(0.7)
                isMask: true

                MouseArea {
                    anchors.fill: parent
                    anchors.margins: -6
                    onClicked: searchInput.text = ""
                }
            }

            // Botón «···»: vistas y configuración.
            Rectangle {
                id: moreButton

                anchors.right: parent.right
                anchors.rightMargin: Kirigami.Units.smallSpacing
                anchors.verticalCenter: parent.verticalCenter
                width: Math.round(win.unit * 1.3)
                height: width
                radius: width / 2
                color: win.tint(moreMouse.containsMouse || actionMenu.opened ? 0.15 : 0)
                border.width: 1.5
                border.color: win.tint(0.65)

                Accessible.name: i18n("View options")
                Accessible.role: Accessible.Button

                Row {
                    anchors.centerIn: parent
                    spacing: 2

                    Repeater {
                        model: 3

                        delegate: Rectangle {
                            width: 3
                            height: 3
                            radius: 1.5
                            color: win.tint(0.75)
                        }
                    }
                }

                MouseArea {
                    id: moreMouse
                    anchors.fill: parent
                    anchors.margins: -4
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: win.openViewMenu()
                }
            }
        }

        Rectangle {
            id: topLine
            anchors.top: header.bottom
            anchors.left: header.left
            anchors.right: header.right
            height: 1
            color: win.tint(0.14)
        }

        // --- Categorías -----------------------------------------------------
        ListView {
            id: categoryBar

            anchors.top: topLine.bottom
            anchors.topMargin: Math.round(win.unit * 0.45)
            anchors.left: header.left
            anchors.right: header.right
            height: Math.round(win.unit * 1.5)

            orientation: ListView.Horizontal
            spacing: Math.round(win.unit * 0.4)
            boundsBehavior: Flickable.StopAtBounds
            clip: true
            opacity: win.searching ? 0.4 : 1
            cacheBuffer: 10000 // Todas creadas: así se conoce el ancho exacto

            model: [{ name: i18n("All"), index: -1 }]
                .concat(launcher.categories.map((c, i) => ({ name: c.name, index: i })))

            NumberAnimation {
                id: categoryScroll
                target: categoryBar
                property: "contentX"
                duration: 160
                easing.type: Easing.OutCubic
            }

            // Desplaza las pastillas; los pasos seguidos de rueda se acumulan.
            function scrollByWheel(delta) {
                const maxX = originX + Math.max(0, contentWidth - width);
                const from = categoryScroll.running ? categoryScroll.to : contentX;
                categoryScroll.stop();
                categoryScroll.to = Math.max(originX, Math.min(maxX, from - delta));
                categoryScroll.start();
            }

            onMovementStarted: categoryScroll.stop()

            delegate: Rectangle {
                id: chip

                required property var modelData
                readonly property bool current: win.viewMode === "categories"
                    ? modelData.index >= 0 && modelData.name === win.visibleSection
                    : !win.searching && win.category === modelData.index

                height: categoryBar.height
                width: chipLabel.implicitWidth + Math.round(win.unit * 1.1)
                radius: Math.round(height * 0.36)
                color: win.tint(current ? 0.26 : (chipMouse.containsMouse ? 0.16 : 0.09))

                Accessible.name: modelData.name
                Accessible.role: Accessible.Button

                Behavior on color { ColorAnimation { duration: 120 } }

                Text {
                    id: chipLabel

                    anchors.centerIn: parent
                    text: chip.modelData.name
                    color: win.tint(chip.current ? 1 : 0.75)
                    font.family: Kirigami.Theme.defaultFont.family
                    font.pixelSize: Math.round(win.unit * 0.75)
                }

                MouseArea {
                    id: chipMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: win.setCategory(chip.modelData.index)
                }
            }
        }

        // Rueda sobre toda la franja de categorías: arriba = izquierda, abajo = derecha.
        // Sin botones ni hover, para que las pastillas sigan recibiendo los clics.
        MouseArea {
            anchors.top: topLine.bottom
            anchors.bottom: bottomLine.top
            anchors.left: parent.left
            anchors.right: parent.right
            acceptedButtons: Qt.NoButton
            onWheel: wheel => {
                categoryBar.scrollByWheel(wheel.angleDelta.y || wheel.angleDelta.x);
                wheel.accepted = true;
            }
        }

        Rectangle {
            id: bottomLine
            anchors.top: categoryBar.bottom
            anchors.topMargin: categoryBar.anchors.topMargin
            anchors.left: header.left
            anchors.right: header.right
            height: 1
            color: win.tint(0.14)
        }

        // --- Zona de contenido ----------------------------------------------
        Item {
            id: body

            anchors.top: bottomLine.bottom
            anchors.bottom: dock.visible ? dock.top : parent.bottom
            anchors.left: header.left
            anchors.right: header.right

            // Cuadrícula
            Flickable {
                id: gridView

                anchors.fill: parent
                anchors.rightMargin: -win.padding
                visible: win.viewMode === "grid"
                clip: true
                contentHeight: Math.ceil(win.shown.length / win.columns) * win.cellHeight
                boundsBehavior: Flickable.StopAtBounds

                T.ScrollBar.vertical: ThinScrollBar {}

                Grid {
                    columns: win.columns

                    Repeater {
                        model: gridView.visible ? win.shown : []

                        delegate: AppTile {
                            id: tileItem

                            required property var modelData
                            required property int index

                            entry: modelData
                            width: win.cellWidth
                            height: win.cellHeight
                            selected: index === win.currentIndex
                            dragEnabled: win.arranging
                            dimmed: win.dragEntry !== null && win.dragFrom === index
                            dropHighlight: win.dropMode === "merge" && win.dropIndex === index

                            onActivated: win.activate(modelData)
                            onContextMenuRequested: (x, y) => win.openMenu(modelData, "", tileItem, x, y)
                            onDragStarted: (x, y) => win.startDrag(modelData, index, Qt.point(x, y), tileItem.mapToItem(stage, x, y))
                            onDragMoved: (x, y) => win.moveDrag(tileItem.mapToItem(stage, x, y))
                            onDragFinished: win.finishDrag()
                        }
                    }
                }

                // Línea que indica dónde se insertará al soltar.
                Rectangle {
                    // Al soltar tras el último de una fila, la línea va al final de esa fila.
                    readonly property bool rowEnd: win.dropAtRowEnd && win.dropIndex > 0
                    readonly property int slot: rowEnd ? win.dropIndex - 1 : win.dropIndex

                    visible: win.dropMode === "insert"
                    x: Math.max(0, (slot % win.columns + (rowEnd ? 1 : 0)) * win.cellWidth - width / 2)
                    y: Math.floor(slot / win.columns) * win.cellHeight + win.cellHeight * 0.15
                    width: 4
                    height: win.cellHeight * 0.6
                    radius: 2
                    color: Kirigami.Theme.highlightColor
                }
            }

            // Por categorías
            ListView {
                id: sectionsView

                readonly property real headerHeight: Math.round(win.unit * 2)

                anchors.fill: parent
                anchors.rightMargin: -win.padding
                visible: win.viewMode === "categories"
                clip: true
                model: visible ? win.sections : []
                boundsBehavior: Flickable.StopAtBounds
                cacheBuffer: Math.max(0, height * 2)

                T.ScrollBar.vertical: ThinScrollBar {}

                delegate: Column {
                    id: section

                    required property var modelData
                    required property int index

                    width: sectionsView.width

                    Item {
                        width: parent.width
                        height: sectionsView.headerHeight

                        Row {
                            x: Kirigami.Units.largeSpacing
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: Kirigami.Units.smallSpacing * 2

                            Kirigami.Icon {
                                anchors.verticalCenter: parent.verticalCenter
                                width: Kirigami.Units.iconSizes.small
                                height: width
                                source: section.modelData.icon
                            }

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: section.modelData.name
                                color: Kirigami.Theme.textColor
                                font.family: Kirigami.Theme.defaultFont.family
                                font.pixelSize: Math.round(win.unit * 0.9)
                                font.weight: Font.DemiBold
                            }

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: section.modelData.apps.length
                                color: win.tint(0.5)
                                font.family: Kirigami.Theme.defaultFont.family
                                font.pixelSize: Math.round(win.unit * 0.8)
                            }
                        }
                    }

                    Grid {
                        columns: win.columns

                        Repeater {
                            model: section.modelData.apps

                            delegate: AppTile {
                                id: sectionTile

                                required property var modelData
                                required property int index

                                entry: modelData
                                width: win.cellWidth
                                height: win.cellHeight
                                selected: section.modelData.offset + index === win.currentIndex

                                onActivated: win.launch(modelData)
                                onContextMenuRequested: (x, y) => win.openMenu(modelData, "", sectionTile, x, y)
                            }
                        }
                    }
                }
            }

            // Lista
            ListView {
                id: appList

                anchors.fill: parent
                anchors.rightMargin: -win.padding
                visible: win.viewMode === "list"
                clip: true
                model: visible ? win.shown : []
                boundsBehavior: Flickable.StopAtBounds

                T.ScrollBar.vertical: ThinScrollBar {}

                delegate: Item {
                    id: listItem

                    required property var modelData
                    required property int index

                    readonly property string letter: win.letterOf(modelData)
                    // Encabezado con la letra inicial (no al buscar: el orden es por relevancia).
                    readonly property bool header: !win.searching
                        && (index === 0 || win.letterOf(win.shown[index - 1]) !== letter)

                    width: ListView.view.width - win.padding
                    height: listRow.height + headerText.height + Math.round(win.unit * 0.5 * win.spacing)

                    Text {
                        id: headerText

                        width: parent.width
                        height: listItem.header ? Math.round(win.unit * 1.7) : 0
                        visible: listItem.header
                        leftPadding: Kirigami.Units.largeSpacing
                        bottomPadding: Kirigami.Units.smallSpacing
                        verticalAlignment: Text.AlignBottom

                        text: listItem.letter
                        color: win.tint(0.55)
                        font.family: Kirigami.Theme.defaultFont.family
                        font.pixelSize: Math.round(win.unit * 0.85)
                        font.weight: Font.DemiBold
                    }

                    Rectangle {
                        id: listRow

                        y: headerText.height
                        width: parent.width
                        height: Math.round(win.unit * 2.9)
                        radius: win.unit * 0.5
                        color: win.tint(listItem.index === win.currentIndex ? 0.18 : (listMouse.containsMouse ? 0.09 : 0))

                        Kirigami.Icon {
                            id: listIcon

                            x: Kirigami.Units.largeSpacing
                            anchors.verticalCenter: parent.verticalCenter
                            width: Kirigami.Units.iconSizes.medium
                            height: width
                            source: listItem.modelData.icon
                            animated: false
                        }

                        Column {
                            anchors.left: listIcon.right
                            anchors.leftMargin: Kirigami.Units.largeSpacing
                            anchors.right: parent.right
                            anchors.rightMargin: win.unit
                            anchors.verticalCenter: parent.verticalCenter

                            Text {
                                width: parent.width
                                text: listItem.modelData.name
                                color: Kirigami.Theme.textColor
                                elide: Text.ElideRight
                                textFormat: Text.PlainText
                                font.family: Kirigami.Theme.defaultFont.family
                                font.pixelSize: Math.round(win.unit * 0.85)
                            }

                            Text {
                                width: parent.width
                                visible: text.length > 0 && text !== listItem.modelData.name
                                text: listItem.modelData.desc || ""
                                color: win.tint(0.55)
                                elide: Text.ElideRight
                                textFormat: Text.PlainText
                                font.family: Kirigami.Theme.defaultFont.family
                                font.pixelSize: Math.round(win.unit * 0.7)
                            }
                        }

                        MouseArea {
                            id: listMouse

                            anchors.fill: parent
                            hoverEnabled: true
                            acceptedButtons: Qt.LeftButton | Qt.RightButton
                            cursorShape: Qt.PointingHandCursor

                            onClicked: mouse => {
                                // En la lista también puede haber carpetas un instante al cambiar de vista.
                                if (mouse.button === Qt.RightButton) {
                                    win.openMenu(listItem.modelData, "", listRow, mouse.x, mouse.y);
                                } else {
                                    win.activate(listItem.modelData);
                                }
                            }
                        }
                    }
                }
            }

            Text {
                anchors.centerIn: parent
                visible: win.searching && win.shown.length === 0
                text: i18n("No results")
                color: win.tint(0.6)
                font.family: Kirigami.Theme.defaultFont.family
                font.pixelSize: Math.round(win.unit * 1.2)
            }
        }

        // --- Favoritas -------------------------------------------------------
        Rectangle {
            id: dock

            readonly property int iconSize: Math.round(win.unit * 2.3)

            anchors.left: header.left
            anchors.right: header.right
            anchors.bottom: parent.bottom
            visible: launcher.favorites.length > 0 || (win.dragEntry !== null && win.dragEntry.type === "app")
            height: Math.round(iconSize * 1.45)
            radius: win.unit * 0.6
            color: win.tint(win.dropMode === "dock" ? 0.18 : 0)

            Rectangle {
                anchors.top: parent.top
                width: parent.width
                height: 1
                color: win.tint(0.14)
            }

            Text {
                anchors.centerIn: parent
                visible: launcher.favorites.length === 0
                text: i18n("Drop here to add to favorites")
                color: win.tint(0.7)
                font.family: Kirigami.Theme.defaultFont.family
                font.pixelSize: Math.round(win.unit * 0.8)
            }

            ListView {
                id: dockList

                anchors.centerIn: parent
                width: Math.min(contentWidth, parent.width)
                height: dock.iconSize
                orientation: ListView.Horizontal
                spacing: Math.round(win.unit * 0.6)
                boundsBehavior: Flickable.StopAtBounds
                interactive: contentWidth > width
                clip: interactive
                model: launcher.favorites

                delegate: Item {
                    id: dockItem

                    required property var modelData

                    width: dock.iconSize
                    height: dock.iconSize

                    Accessible.name: modelData.name
                    Accessible.role: Accessible.Button

                    Kirigami.Icon {
                        anchors.fill: parent
                        source: dockItem.modelData.icon
                        animated: false
                        scale: dockMouse.pressed ? 0.94 : (dockMouse.containsMouse ? 1.08 : 1)

                        Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
                    }

                    PlasmaComponents.ToolTip.visible: dockMouse.containsMouse && !actionMenu.opened
                    PlasmaComponents.ToolTip.delay: Kirigami.Units.toolTipDelay
                    PlasmaComponents.ToolTip.text: modelData.name

                    MouseArea {
                        id: dockMouse

                        anchors.fill: parent
                        hoverEnabled: true
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        cursorShape: Qt.PointingHandCursor

                        onClicked: mouse => {
                            if (mouse.button === Qt.RightButton) {
                                win.openMenu(dockItem.modelData, "", dockItem, mouse.x, mouse.y);
                            } else {
                                win.launch(dockItem.modelData);
                            }
                        }
                    }
                }
            }
        }

        // --- Elemento que sigue al cursor al arrastrar ----------------------
        AppTile {
            visible: win.dragEntry !== null
            entry: win.dragEntry
            width: win.cellWidth
            height: win.cellHeight
            x: win.dragPos.x - win.dragOffset.x
            y: win.dragPos.y - win.dragOffset.y
            scale: 1.08
            opacity: 0.92
            enabled: false
            z: 100
        }

        // --- Carpeta abierta -------------------------------------------------
        Item {
            id: folderOverlay

            readonly property var apps: win.openFolder ? win.openFolder.apps : []
            readonly property int folderColumns: Math.max(2, Math.min(win.columns - 1, Math.ceil(Math.sqrt(apps.length * 1.6))))
            readonly property int folderRows: Math.ceil(apps.length / folderColumns)

            anchors.fill: parent
            visible: win.openFolder !== null
            z: 50

            Rectangle {
                anchors.fill: parent
                radius: win.unit * 0.6
                color: Qt.alpha(Kirigami.Theme.backgroundColor, 0.88)
            }

            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                hoverEnabled: true
                onClicked: win.hideFolder()
                onWheel: wheel => wheel.accepted = true
            }

            TextInput {
                id: folderTitle

                anchors.bottom: folderPanel.top
                anchors.bottomMargin: Kirigami.Units.largeSpacing
                anchors.horizontalCenter: parent.horizontalCenter
                width: Math.max(contentWidth, win.unit * 4)

                horizontalAlignment: TextInput.AlignHCenter
                color: Kirigami.Theme.textColor
                selectionColor: Kirigami.Theme.highlightColor
                selectedTextColor: Kirigami.Theme.highlightedTextColor
                font.family: Kirigami.Theme.defaultFont.family
                font.pixelSize: Math.round(win.unit * 1.3)
                font.weight: Font.DemiBold
                maximumLength: 40

                onEditingFinished: win.commitFolderTitle()
                Keys.onReturnPressed: searchInput.forceActiveFocus()
                Keys.onEnterPressed: searchInput.forceActiveFocus()

                // Subrayado sutil para indicar que se puede editar.
                Rectangle {
                    anchors.top: parent.bottom
                    width: parent.width
                    height: 1
                    color: win.tint(folderTitle.activeFocus ? 0.6 : 0)
                }
            }

            Rectangle {
                id: folderPanel

                anchors.centerIn: parent
                width: folderOverlay.folderColumns * win.cellWidth + win.padding * 2
                height: Math.min(folderOverlay.folderRows * win.cellHeight + win.padding * 2, stage.height * 0.7)
                radius: win.unit * 1.1
                color: Kirigami.Theme.backgroundColor
                border.width: 1
                border.color: win.tint(0.18)

                // Absorbe los clics para no cerrar la carpeta.
                MouseArea {
                    anchors.fill: parent
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                }

                Flickable {
                    anchors.fill: parent
                    anchors.margins: win.padding
                    contentHeight: folderGrid.height
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds

                    Grid {
                        id: folderGrid
                        columns: folderOverlay.folderColumns

                        Repeater {
                            model: folderOverlay.apps

                            delegate: AppTile {
                                id: folderTile

                                required property var modelData

                                entry: modelData
                                width: win.cellWidth
                                height: win.cellHeight

                                onActivated: win.launch(modelData)
                                onContextMenuRequested: (x, y) => win.openMenu(modelData, win.openFolderId, folderTile, x, y)
                            }
                        }
                    }
                }
            }

            ParallelAnimation {
                id: folderAnim
                NumberAnimation { target: folderPanel; property: "scale"; from: 0.85; to: 1; duration: 200; easing.type: Easing.OutCubic }
                NumberAnimation { target: folderOverlay; property: "opacity"; from: 0; to: 1; duration: 160; easing.type: Easing.OutCubic }
            }
        }
    }
}
