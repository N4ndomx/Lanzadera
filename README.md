# Lanzadera

Menú de aplicaciones para KDE Plasma 6 en un panel centrado: búsqueda arriba, categorías en
pastillas, iconos con desplazamiento vertical y una fila de favoritas. El cristal, el
desenfoque y las esquinas redondeadas los pone el tema de Plasma activo.

## Instalar

```sh
./instalar.sh
```

Después: clic derecho en el panel → **Añadir o gestionar widgets** → busca **Lanzadera** y
arrástralo al panel.

Para abrirlo con la tecla **Meta**: clic derecho en el icono → **Configurar Lanzadera…** →
**Atajos de teclado**.

## Funciones

- **Tres vistas**, con el botón «···» (se recuerda la última):
  - **Cuadrícula**: iconos con carpetas y orden propio.
  - **Por categorías**: todas las categorías una debajo de otra con su encabezado; las pastillas saltan a cada sección.
  - **Lista**: filas con icono, nombre y descripción, agrupadas por letra; las pastillas filtran.

- **Categorías**: barra bajo la búsqueda (Desarrollo, Gráficos, Juegos, Internet…), tomadas de los menús del sistema.
- **Reordenar**: en la cuadrícula, con «Todas», arrastra un icono y suéltalo donde indica la línea de color. Cerca del borde superior o inferior se desplaza sola.
- **Carpetas**: suelta una app encima de otra para crear una carpeta (toma el nombre de la categoría que comparten) o encima de una carpeta para añadirla. Clic en el nombre para renombrarla.
- **Favoritas**: fila inferior. Añade desde el clic derecho o arrastrando una app hasta ella.
- **Clic derecho**: abrir, favoritas, sacar de la carpeta y las acciones del sistema (nueva ventana, añadir al escritorio, editar, desinstalar…). En carpetas: renombrar o deshacer.
- **Restablecer**: clic derecho en el botón del panel → «Restablecer orden y carpetas».

## Uso

| Acción | Cómo |
|---|---|
| Buscar | Escribir directamente |
| Moverse | Flechas, Tab |
| Abrir app | Clic o Enter (abre el primer resultado al buscar) |
| Desplazarse | Rueda, panel táctil o RePág/AvPág |
| Cerrar | Esc, clic fuera del panel o cambiar de ventana |

## Publicarlo

`build.sh` (al que también llama `instalar.sh`) genera `lanzadera-<versión>.plasmoid` (por ejemplo `lanzadera-1.0.0.plasmoid`). En GitHub, al
subir una etiqueta `vX.Y.Z` que coincida con `Version` de `metadata.json`, el workflow
`.github/workflows/release.yml` lo construye y lo adjunta a un Release.

El `.plasmoid` es lo que se sube a la KDE Store
(store.kde.org → Plasma 6 Extensions → Plasma Widgets). Otros usuarios lo instalan desde
**Añadir widgets → Descargar widgets nuevos**, o con:

```sh
kpackagetool6 -t Plasma/Applet -i lanzadera-1.0.0.plasmoid
```

## Estructura

```
package/
├── metadata.json              # Id, nombre, versión
└── contents/
    ├── config/                # Opciones (vista, columnas, filas, separación, icono)
    └── ui/
        ├── main.qml           # Carga la lista de aplicaciones
        ├── PanelButton.qml    # Botón del panel
        ├── LauncherWindow.qml # Panel centrado con las tres vistas
        ├── AppTile.qml        # Icono de app o carpeta, arrastre y clic derecho
        ├── ThinScrollBar.qml # Barra de desplazamiento fina
        ├── ActionMenu.qml     # Menú contextual
        └── ConfigGeneral.qml  # Página de configuración
```
