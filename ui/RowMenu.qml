import QtQuick
import qs.Common
import qs.DCommon.Widgets
import qs.Widgets
import "../core/Menu.js" as Entries

// The overflow menu of a row on DMS's own context menu: what core/Menu.js offers for it, each
// entry handed back to the face (ShelfFace.picked). Opened by the three dots, a right click,
// the Menu key or Shift+F10. The face routes the keys to it while it is open: like DMS's
// clipboard menu it never takes the keyboard, so the Island keeps it. An action whose tool is
// missing is a disabled item (DMS greys it and the keys skip it); its "Install" entry follows.
// An entry with several choices is a submenu ("Convert ›"): the menu shows one level at a time,
// a back row first; Right or Enter opens one, Left or Esc goes back. A level fits the panel
// (Entries.fit moves its end into "More ›"), so "Remove from the shelf" stays in view.
// "Open with"'s level draws its rows itself (customContent): DMS's rows take material icons only.
DContextMenu {
    id: menu

    required property var face
    // The row it was opened on: its model and a plain copy { id, kind, name, pinned, held, missing };
    // for "Apply to all…" { id: "batch", batch: true, kinds }
    property var model: null
    property var row: null
    // "Open with"'s apps for the row, read on each open (daemon.appsFor); null until they come
    property var apps: null
    // The keys of the open submenus, outermost first
    property var trail: []
    // Shift held while it is open (the face routes the keys): the file's Trash entry deletes for good
    property bool shift: false
    // Where the face asked it to open, and the panel's edges on its screen
    property real openX: 0
    property real openY: 0
    property real panelTop: 0
    property real panelBottom: 0
    property real panelLeft: 0
    property real panelRight: 0

    readonly property var tree: !row ? [] : row.batch ? Entries.batch(row.kinds, {
        "clouds": face.daemon.clouds,
        // A tool missing for any of the kinds greys the action
        "lacks": (action, choice) => row.kinds.map(k => face.daemon.lacking(model, k, action, choice)).find(n => n) ?? null,
        "installing": face.daemon.tools.installing
    }) : Entries.entries(row, {
        "shelf": model === face.daemon.shelfItems,
        "real": model === face.daemon.feed.rows,
        "clouds": face.daemon.clouds,
        "devices": face.daemon.devices,
        "lacks": (action, choice) => face.daemon.lacking(model, row.kind, action, choice),
        "installing": face.daemon.tools.installing,
        "apps": apps ?? [],
        "folders": Entries.folders(face.daemon.settings.favourites),
        "own": row.own === true,
        "shift": shift,
        "compare": face.daemon.ticks.includes(row.id) && face.daemon.stackActions.some(a => a.id === "compare")
    })
    // The menu's own measures, for Entries.height
    readonly property var size: ({
            "row": itemHeight,
            "line": Theme.spacingXS + Theme.dividerWidth,
            "gap": Theme.groupedListGap,
            "pad": menuPadding
        })
    readonly property var shown: Entries.level(tree, trail, panelBottom > panelTop ? panelBottom - panelTop - menuMargin * 2 : Number.MAX_VALUE, size)
    // The entries the keys move through: all but the lines, as DContextMenu counts them
    readonly property var usable: shown.items.filter(e => e.id !== "")
    readonly property bool appLevel: shown.items.some(e => e.id === "with")

    // At the open point, raised and moved left as far as the level needs to end inside the panel
    function show(screen, x, y, keyboard, from, to) {
        trail = [];
        shift = false;
        apps = null;
        openX = x;
        openY = y;
        panelTop = from;
        panelBottom = to;
        panelLeft = face.surface?.()?.x ?? 0;
        panelRight = panelLeft + (face.width ?? 0);
        open(screen, x, y, keyboard);
        place();
        const asked = row;
        if (tree.some(e => e.key === "with"))
            face.daemon.appsFor(model, row, list => {
                if (menu.row === asked)
                    menu.apps = list;
            });
    }
    function place() {
        // The face's cards sit spacingM inside its edges; a level wider than the panel keeps its left edge
        anchorX = panelRight > panelLeft ? Math.max(panelLeft + Theme.spacingM, Math.min(openX, panelRight - Theme.spacingM - naturalMenuWidth)) : openX;
        anchorY = panelBottom > panelTop ? Math.max(panelTop + menuMargin, Math.min(openY, panelBottom - menuMargin - Entries.height(shown.items, size))) : openY;
    }
    // A submenu's level; from the keys, its first entry past the back row is selected
    function enter(key, byKey) {
        trail = shown.trail.concat([key]);
        const first = usable.findIndex((e, i) => i > 0 && e.enabled !== false);
        keyboardNavigation = byKey === true || keyboardNavigation;
        selectedMenuIndex = keyboardNavigation ? Math.max(0, first) : -1;
    }
    // The level above, its submenu's row selected; the root level closes the menu
    function back(byKey) {
        if (shown.trail.length === 0)
            return hide();
        const key = shown.trail[shown.trail.length - 1];
        trail = shown.trail.slice(0, -1);
        keyboardNavigation = byKey === true || keyboardNavigation;
        selectedMenuIndex = keyboardNavigation ? Math.max(0, usable.findIndex(e => e.id === "sub" && e.key === key)) : -1;
    }
    // Right: the selected entry's submenu, when it is one
    function openSelected() {
        const entry = usable[selectedMenuIndex];
        if (entry?.id === "sub" && entry.enabled !== false)
            enter(entry.key, true);
    }
    // An app, a folder, a device or a choice is shown as it is; the rest is translated
    function textOf(entry) {
        if (entry.text !== undefined)
            return entry.text;
        const said = I18n.trFor("shelf", entry.label);
        return entry.device ? said.arg(entry.device.name) : entry.pkg ? said.arg(entry.pkg) : said;
    }

    layerNamespace: "dms:shelf-menu"
    menuItems: shown.items.map(entry => entry.id === "" ? {
            "type": "separator"
        } : {
            "type": "item",
            "icon": entry.icon,
            "app": entry.app ?? null,
            "text": menu.textOf(entry),
            "trailingIcon": entry.id === "sub" ? "chevron_right" : "",
            "enabled": entry.enabled !== false,
            "isDestructive": entry.danger === true,
            "keepOpen": entry.id === "sub" || entry.id === "back",
            "action": () => entry.id === "sub" ? menu.enter(entry.key) : entry.id === "back" ? menu.back() : menu.face.picked(menu.model, menu.row.id, entry)
        })
    customContent: appLevel ? appRows : null
    customContentWidth: Math.max(minMenuWidth, metrics.width + Theme.iconSize + menuPadding * 2 + itemPadding * 2 + itemSpacing + (hasTrailingIcons ? itemIconSize + itemSpacing : 0))
    onMenuItemsChanged: {
        if (renderActive)
            place();
    }
    // A level's width follows its words, and "Open with"'s apps come after it opened
    onNaturalMenuWidthChanged: {
        if (renderActive)
            place();
    }
    onRenderActiveChanged: {
        if (!renderActive) {
            trail = [];
            apps = null;
        }
    }
    onBackdropRightClicked: hide()

    TextMetrics {
        id: metrics
        font.family: Theme.fontFamily
        font.pixelSize: menu.itemFontSize
        text: menu.appLevel ? menu.longestMenuText : ""
    }

    // "Open with"'s level, row for row as DContextMenu draws its own, an app with its icon
    Component {
        id: appRows

        Column {
            spacing: Theme.groupedListGap

            Repeater {
                model: menu.menuItems

                Rectangle {
                    id: line

                    required property var modelData
                    required property int index
                    readonly property bool selected: menu.keyboardNavigation && menu.selectedMenuIndex === index
                    readonly property bool usable: modelData.enabled !== false
                    readonly property color ink: !usable ? Theme.onSurface_38 : selected ? Theme.onTertiaryContainer : Theme.surfaceText
                    readonly property color iconInk: usable && !selected ? Theme.surfaceVariantText : ink

                    width: parent.width
                    height: menu.itemHeight
                    radius: menu.itemRadius
                    color: !usable ? "transparent" : selected ? Theme.tertiaryContainer : area.pressed ? Theme.withAlpha(Theme.surfaceText, Theme.stateLayerPressed) : area.containsMouse ? Theme.withAlpha(Theme.surfaceText, Theme.stateLayerHover) : "transparent"

                    Row {
                        anchors.left: parent.left
                        anchors.leftMargin: menu.itemPadding
                        anchors.right: parent.right
                        anchors.rightMargin: menu.itemPadding
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: menu.itemSpacing

                        Item {
                            width: menu.itemIconSize
                            height: menu.itemIconSize
                            anchors.verticalCenter: parent.verticalCenter

                            AppIconRenderer {
                                visible: line.modelData.app !== null
                                anchors.centerIn: parent
                                iconValue: line.modelData.app ? line.modelData.app.icon || "material:apps" : ""
                                iconSize: menu.itemIconSize
                                fallbackText: (line.modelData.text ?? "").charAt(0).toUpperCase()
                                iconColor: line.iconInk
                            }
                            DIcon {
                                visible: line.modelData.app === null
                                anchors.centerIn: parent
                                name: line.modelData.app === null ? line.modelData.icon : ""
                                size: menu.itemIconSize
                                color: line.iconInk
                            }
                        }
                        StyledText {
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width - (menu.itemIconSize + menu.itemSpacing) * (trailing.visible ? 2 : 1)
                            text: line.modelData.text ?? ""
                            elide: Text.ElideRight
                            font.pixelSize: menu.itemFontSize
                            color: line.ink
                        }
                    }
                    DIcon {
                        id: trailing

                        visible: name !== ""
                        anchors.right: parent.right
                        anchors.rightMargin: menu.itemPadding
                        anchors.verticalCenter: parent.verticalCenter
                        name: line.modelData.trailingIcon ?? ""
                        size: menu.itemIconSize
                        color: line.iconInk
                    }
                    MouseArea {
                        id: area

                        anchors.fill: parent
                        enabled: line.usable
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onEntered: {
                            menu.keyboardNavigation = false;
                            menu.selectedMenuIndex = line.index;
                        }
                        onClicked: menu.activate(line.modelData)
                    }
                }
            }
        }
    }
}
