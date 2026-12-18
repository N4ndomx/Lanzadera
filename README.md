# Lanzadera

Application launcher for KDE Plasma 6 that opens as a centered panel: search at the top,
category pills, a vertically scrolling icon grid and a favorites row. The glass, blur and
rounded corners come from the active Plasma theme.

## Install

```sh
./install.sh
```

Then right-click the panel → **Add or Manage Widgets** → search for **Lanzadera** and drag
it onto the panel.

To open it with the **Meta** key: right-click the icon → **Configure Lanzadera…** →
**Keyboard Shortcuts**.

## Features

- **Three views**, switched with the "···" button (the last one is remembered):
  - **Grid**: icons with folders and your own order.
  - **By Category**: every category one after another, each with its header; the pills jump to each section.
  - **List**: rows with icon, name and description, grouped by letter; the pills filter.

- **Categories**: a bar below the search field (Development, Graphics, Games, Internet…), taken from the system menus.
- **Reorder**: in the grid, with "All" selected, drag an icon and drop it where the colored line shows. It scrolls on its own near the top or bottom edge.
- **Folders**: drop an app onto another to create a folder (named after the category they share), or onto a folder to add it. Click the name to rename it.
- **Favorites**: bottom row. Add apps from the right-click menu or by dragging them onto it.
- **Right-click**: open, favorites, remove from folder and the system actions (new window, add to desktop, edit, uninstall…). On folders: rename or ungroup.
- **Reset**: right-click the panel button → "Reset Order and Folders".
- **Translations**: English and Spanish.

## Usage

| Action | How |
|---|---|
| Search | Just type |
| Move around | Arrow keys, Tab |
| Open an app | Click or Enter (opens the first result while searching) |
| Scroll | Mouse wheel, touchpad or Page Up/Page Down |
| Close | Esc, click outside the panel or switch windows |

## Publishing

`build.sh` (also called by `install.sh`) generates `lanzadera-<version>.plasmoid` (for
example `lanzadera-1.0.0.plasmoid`). On GitHub, pushing a `vX.Y.Z` tag that matches
`Version` in `metadata.json` makes the `.github/workflows/release.yml` workflow build it and
attach it to a Release.

The `.plasmoid` is what gets uploaded to the KDE Store
(store.kde.org → Plasma 6 Extensions → Plasma Widgets). Other users install it from
**Add Widgets → Get New Widgets**, or with:

```sh
kpackagetool6 -t Plasma/Applet -i lanzadera-1.0.0.plasmoid
```

## Branches

The repository follows Git Flow:

- `main`: released versions only. Each release is tagged `vX.Y.Z`.
- `develop`: integration branch; new work is merged here.
- `feature/<name>`: one branch per feature, created from `develop` and merged back into it.
- `release/<X.Y.Z>`: optional, to prepare a version (bump `Version` in `metadata.json`) before merging into `main` and `develop`.
- `hotfix/<X.Y.Z>`: urgent fixes created from `main`, merged into `main` and `develop`.

## Translations

Translations live in `translate/`. To add a language, copy `es.po` to, for example, `fr.po`
and translate the `msgstr` entries; `build.sh` compiles them into the package.

## Structure

```
package/
├── metadata.json              # Id, name, version
└── contents/
    ├── config/                # Settings (view, columns, rows, spacing, icon)
    └── ui/
        ├── main.qml           # Loads the application list
        ├── PanelButton.qml    # Panel button
        ├── LauncherWindow.qml # Centered panel with the three views
        ├── AppTile.qml        # App or folder icon, drag and right-click
        ├── ThinScrollBar.qml  # Thin scroll bar
        ├── ActionMenu.qml     # Context menu
        └── ConfigGeneral.qml  # Settings page
```

## License

GPL-2.0-or-later. See [LICENSE](LICENSE).
