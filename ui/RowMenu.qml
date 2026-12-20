import QtQuick
import qs.Common
import qs.DCommon.Common as DCommon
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
// The file's own entry ("Move file to Trash…", for good with Shift held) is a card of two lines
// this menu draws, so it is never taken for "Remove from the shelf". DMS's menu never selects a
// row it does not draw: Down, Up and Enter go through move() and pick(), which count the card as
// the level's last stop.
DContextMenu {
    id: menu

    required property var face
    // The menu's own measures: DMS's DContextMenu no longer exposes them as properties (2.2),
    // so the rows this menu draws itself take them from Style, as DContextMenu's own rows do
    readonly property real rowHeight: DCommon.Style.menuRowHeight
    readonly property real rowIcon: DCommon.Style.menuItemIconSize
    readonly property real rowFont: DCommon.Style.fontSizeMedium
    readonly property real rowPadding: Theme.spacingM
    readonly property real rowGap: Theme.spacingM
    readonly property real rowRadius: Theme.cornerRadiusM
    // The row it was opened on: its model and a plain copy { id, kind, name, pinned, held, missing };
    // for "Apply to all…" { id: "batch", batch: true, kinds }; for a new file's card on the
    // Island (ui/NewCard.qml) { id: "card", card: true, kind, name, buttons }; for a place's row or a
    // column's entry { id, place: true, kind, folder, online, rename, trash, drive, pick }
    // (ShelfFace.fileMenu); for the QR code the pane shows { id: "qr", qr: true, text } (its text
    // in memory only, as the code itself)
    property var model: null
    property var row: null
    // "Open with"'s apps for the row, read on each open (daemon.appsFor); null until they come
    property var apps: null
    // The keys of the open submenus, outermost first
    property var trail: []
    // How deep it was opened (1: on one action's choices, a pane button's right click): going
    // back from there closes it, as Esc does
    property int floor: 0
    // Shift held while it is open (the face routes the keys): the file's Trash entry deletes for good
    property bool shift: false
    // The card glides between its two states. Owned here: the rows are rebuilt when the entries
    // change (Shift swaps Trash for delete), so an animation of the card's own would start over.
    property real swap: shift ? 1 : 0
    // The keys, or the pointer, are on the file's card
    property bool onCard: false
    readonly property var fileEntry: shown.items.find(e => e.span === "card") ?? null
    readonly property bool folder: row?.kind === "folder"
    readonly property string toTrash: folder ? I18n.trFor("shelf", "Move folder to Trash…") : I18n.trFor("shelf", "Move file to Trash…")
    readonly property string forGood: folder ? I18n.trFor("shelf", "Delete folder permanently…") : I18n.trFor("shelf", "Delete file permanently…")
    // What the card needs to show either wording whole, its key hint beside the first
    // (as wide as DKeycap makes it); a little air, the metrics round down
    readonly property real cardWidth: rowPadding * 2 + rowIcon + rowGap + Theme.spacingXS + Math.ceil(Math.max(trashWords.width + Theme.spacingXS + Math.max(keyWord.width + Theme.spacingS * 2, Theme.fontSizeSmall * 2), goodWords.width))
    // Where the face asked it to open, and the panel's edges on its screen
    property real openX: 0
    property real openY: 0
    property real panelTop: 0
    property real panelBottom: 0
    property real panelLeft: 0
    property real panelRight: 0

    readonly property var tree: !row ? [] : row.qr ? Entries.qrEntries(row.text, face.daemon.devices) : row.batch ? Entries.batch(row.kinds, {
        "clouds": face.daemon.clouds,
        // A tool missing for any of the kinds greys the action
        "lacks": (action, choice) => row.kinds.map(k => face.daemon.lacking(model, k, action, choice)).find(n => n) ?? null,
        "installing": face.daemon.tools.installing
    }) : row.place ? Entries.placeEntries(row, {
        "apps": apps ?? [],
        "devices": face.daemon.devices
    }) : row.card ? Entries.cardEntries(row, {
        "clouds": face.daemon.clouds,
        "devices": face.daemon.devices,
        "lacks": (action, choice) => face.daemon.lacking(face.daemon.shelfItems, row.kind, action, choice),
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
        "translate": face.daemon.translator.on,
        "translated": face.translation.shows && row.id === face.it?.id,
        "pdf": face.daemon.tools.has("pdftotext"),
        "shift": shift,
        "compare": face.daemon.ticks.includes(row.id) && face.daemon.stackActions.some(a => a.id === "compare")
    })
    // The menu's own measures, for Entries.height
    readonly property var size: ({
            "row": rowHeight,
            "line": Theme.spacingXS + Theme.dividerWidth,
            "gap": Theme.groupedListGap,
            "pad": menuPadding,
            "card": Theme.listItemHeight - Theme.spacingXS
        })
    readonly property var shown: Entries.level(tree, trail, panelBottom > panelTop ? panelBottom - panelTop - menuMargin * 2 : Number.MAX_VALUE, size)
    // The entries the keys move through: all but the lines, as DContextMenu counts them
    readonly property var usable: shown.items.filter(e => e.id !== "" && e.span === undefined)
    readonly property bool appLevel: shown.items.some(e => e.id === "with")

    // At the open point, raised and moved left as far as the level needs to end inside the panel
    function show(screen, x, y, keyboard, from, to, into) {
        trail = into ? [into] : [];
        floor = trail.length;
        shift = false;
        onCard = false;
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
        onCard = false;
        trail = shown.trail.concat([key]);
        const first = usable.findIndex((e, i) => i > 0 && e.enabled !== false);
        keyboardNavigation = byKey === true || keyboardNavigation;
        selectedMenuIndex = keyboardNavigation ? Math.max(0, first) : -1;
    }
    // The level above, its submenu's row selected; the root level closes the menu
    function back(byKey) {
        if (shown.trail.length <= floor)
            return hide();
        onCard = false;
        const key = shown.trail[shown.trail.length - 1];
        trail = shown.trail.slice(0, -1);
        keyboardNavigation = byKey === true || keyboardNavigation;
        selectedMenuIndex = keyboardNavigation ? Math.max(0, usable.findIndex(e => e.id === "sub" && e.key === key)) : -1;
    }
    // Down (1) and Up (-1): DMS's rows that can be picked, then the file's card when the level has one
    function move(by) {
        if (!fileEntry)
            return by > 0 ? selectNext() : selectPrevious();
        const rows = usable.map((e, i) => e.enabled !== false ? i : -1).filter(i => i >= 0);
        const stops = rows.length + 1;
        const at = onCard ? rows.length : rows.indexOf(selectedMenuIndex);
        const to = at < 0 ? (by > 0 ? 0 : stops - 1) : (at + by + stops) % stops;
        keyboardNavigation = true;
        selectedMenuIndex = to === rows.length ? -1 : rows[to];
        onCard = to === rows.length;
    }
    // Enter: the card when the keys are on it, else DMS's selected row
    function pick() {
        if (!onCard || !fileEntry)
            return activateSelected();
        face.picked(model, row.id, fileEntry);
        hide();
    }
    // Right: the selected entry's submenu, when it is one
    function openSelected() {
        const entry = usable[selectedMenuIndex];
        if (entry?.id === "sub" && entry.enabled !== false)
            enter(entry.key, true);
    }
    // The choice a plain click runs (daemon.chosen: the one used last, else the setting's), ticked
    function marked(entry) {
        return entry.id === "act" && entry.text !== undefined && !row.batch && entry.choice === face.daemon.chosen(row.kind, entry.action);
    }
    // An app, a folder, a device or a choice is shown as it is (a format's name: "JPG"); the rest,
    // and a choice in words ("Odd pages"), is translated
    function textOf(entry) {
        if (entry.text !== undefined)
            return entry.id === "act" ? I18n.trFor("shelf", entry.text) : entry.text;
        const said = I18n.trFor("shelf", entry.label);
        return entry.device ? said.arg(entry.device.name) : entry.pkg ? said.arg(entry.pkg) : said;
    }

    layerNamespace: "dms:shelf-menu"
    // A level with the card is wide enough for both of its wordings: Shift never resizes the menu
    minMenuWidth: fileEntry ? Math.max(Theme.fieldDefaultWidth, cardWidth + menuPadding * 2) : Theme.fieldDefaultWidth
    // A pointer on one of DMS's rows selects it: the card is no longer the one
    onSelectedMenuIndexChanged: {
        if (selectedMenuIndex >= 0)
            onCard = false;
    }
    menuItems: shown.items.map(entry => entry.id === "" ? {
            "type": "separator"
        } : entry.span === "card" ? {
            "type": "component",
            "height": menu.size.card,
            "component": trashCard,
            // Not "text": DMS sizes the menu on its longest text, and Shift must not resize it
            "says": menu.textOf(entry)
        } : {
            "type": "item",
            "icon": entry.icon,
            "app": entry.app ?? null,
            "text": menu.textOf(entry),
            "trailingIcon": entry.id === "sub" ? "chevron_right" : menu.marked(entry) ? "check" : "",
            "enabled": entry.enabled !== false,
            "isDestructive": entry.danger === true,
            "keepOpen": entry.id === "sub" || entry.id === "back",
            "action": () => entry.id === "sub" ? menu.enter(entry.key) : entry.id === "back" ? menu.back() : menu.face.picked(menu.model, menu.row.id, entry)
        })
    customContent: appLevel ? appRows : null
    customContentWidth: Math.max(minMenuWidth, metrics.width + Theme.iconSize + menuPadding * 2 + rowPadding * 2 + rowGap + (hasTrailingIcons ? rowIcon + rowGap : 0))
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
            onCard = false;
            trail = [];
            floor = 0;
            apps = null;
        }
    }
    onBackdropRightClicked: hide()

    TextMetrics {
        id: metrics
        font.family: Theme.fontFamily
        font.pixelSize: menu.rowFont
        text: menu.appLevel ? menu.longestMenuText : ""
    }

    Behavior on swap {
        Motion.Effect {}
    }

    TextMetrics {
        id: trashWords
        font.family: Theme.fontFamily
        font.pixelSize: menu.rowFont
        font.weight: Theme.fontWeightMedium
        text: menu.toTrash
    }
    TextMetrics {
        id: goodWords
        font.family: Theme.fontFamily
        font.pixelSize: menu.rowFont
        font.weight: Theme.fontWeightMedium
        text: menu.forGood
    }
    TextMetrics {
        id: keyWord
        font.family: Theme.fontFamily
        font.pixelSize: Theme.fontSizeSmall
        font.weight: Theme.fontWeightMedium
        text: I18n.trFor("shelf", "Shift")
    }

    // The file's own entry: a tonal card in the error colour, its words, the folder the file sits
    // in, and the key that deletes for good. Held Shift fills it and swaps the bin and the words.
    Component {
        id: trashCard

        Rectangle {
            id: card

            readonly property bool selected: menu.onCard && menu.keyboardNavigation
            readonly property color ink: Qt.tint(Theme.error, Theme.withAlpha(Theme.onError, menu.swap))

            objectName: "trashCard"
            radius: menu.rowRadius
            // Selected by the keys: the error's selected tint, as the key palette's danger rows
            color: Qt.tint(card.selected ? Theme.errorSelected : Theme.errorHover, Theme.withAlpha(Theme.error, menu.swap))

            // Pressed or under the pointer, as DMS's rows say it
            Rectangle {
                anchors.fill: parent
                radius: parent.radius
                color: Theme.withAlpha(card.ink, reach.pressed ? Theme.stateLayerPressed : reach.containsMouse ? Theme.stateLayerHover : 0)
            }

            Item {
                id: bin

                x: menu.rowPadding
                anchors.verticalCenter: parent.verticalCenter
                width: menu.rowIcon
                height: width
                // One swell as the bin turns into the other
                scale: 1 + 0.25 * Math.sin(Math.PI * menu.swap)

                DIcon {
                    anchors.centerIn: parent
                    name: "delete"
                    size: menu.rowIcon
                    color: card.ink
                    opacity: 1 - menu.swap
                }
                DIcon {
                    anchors.centerIn: parent
                    name: "delete_forever"
                    filled: true
                    size: menu.rowIcon
                    color: card.ink
                    opacity: menu.swap
                }
            }

            Column {
                anchors.left: bin.right
                anchors.leftMargin: menu.rowGap
                anchors.verticalCenter: parent.verticalCenter
                // The key hint gives its room back as it goes
                width: parent.width - x - menu.rowPadding - (cap.width + Theme.spacingXS) * (1 - menu.swap)
                spacing: Theme.spacingXXS

                Item {
                    width: parent.width
                    height: words.implicitHeight

                    StyledText {
                        id: words

                        width: parent.width
                        text: menu.toTrash
                        elide: Text.ElideRight
                        wrapMode: Text.NoWrap
                        maximumLineCount: 1
                        font.pixelSize: menu.rowFont
                        font.weight: Theme.fontWeightMedium
                        color: card.ink
                        opacity: 1 - menu.swap
                    }
                    StyledText {
                        width: parent.width
                        text: menu.forGood
                        elide: Text.ElideRight
                        wrapMode: Text.NoWrap
                        maximumLineCount: 1
                        font.pixelSize: menu.rowFont
                        font.weight: Theme.fontWeightMedium
                        color: card.ink
                        opacity: menu.swap
                    }
                }
                Item {
                    width: parent.width
                    height: place.implicitHeight

                    StyledText {
                        id: place

                        width: parent.width
                        // The folder the file sits in: the face hands it with the row
                        text: menu.row?.where ?? ""
                        elide: Text.ElideMiddle
                        wrapMode: Text.NoWrap
                        maximumLineCount: 1
                        font.pixelSize: Theme.fontSizeXSmall
                        color: Theme.surfaceVariantText
                        opacity: 1 - menu.swap
                    }
                    StyledText {
                        width: parent.width
                        text: I18n.trFor("shelf", "Cannot be undone")
                        elide: Text.ElideRight
                        wrapMode: Text.NoWrap
                        maximumLineCount: 1
                        font.pixelSize: Theme.fontSizeXSmall
                        color: card.ink
                        opacity: menu.swap
                    }
                }
            }

            DKeycap {
                id: cap

                anchors.right: parent.right
                anchors.rightMargin: menu.rowPadding
                anchors.verticalCenter: parent.verticalCenter
                text: I18n.trFor("shelf", "Shift")
                opacity: 1 - menu.swap
                scale: 1 - 0.3 * menu.swap
            }

            MouseArea {
                id: reach

                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                // The keys go on from here, as from a row of DMS's under the pointer
                onEntered: {
                    menu.keyboardNavigation = false;
                    menu.selectedMenuIndex = -1;
                    menu.onCard = true;
                }
                onClicked: {
                    menu.onCard = true;
                    menu.pick();
                }
            }
        }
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
                    height: menu.rowHeight
                    radius: menu.rowRadius
                    color: !usable ? "transparent" : selected ? Theme.tertiaryContainer : area.pressed ? Theme.withAlpha(Theme.surfaceText, Theme.stateLayerPressed) : area.containsMouse ? Theme.withAlpha(Theme.surfaceText, Theme.stateLayerHover) : "transparent"

                    Row {
                        anchors.left: parent.left
                        anchors.leftMargin: menu.rowPadding
                        anchors.right: parent.right
                        anchors.rightMargin: menu.rowPadding
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: menu.rowGap

                        Item {
                            width: menu.rowIcon
                            height: menu.rowIcon
                            anchors.verticalCenter: parent.verticalCenter

                            AppIconRenderer {
                                visible: line.modelData.app !== null
                                anchors.centerIn: parent
                                iconValue: line.modelData.app ? line.modelData.app.icon || "material:apps" : ""
                                iconSize: menu.rowIcon
                                fallbackText: (line.modelData.text ?? "").charAt(0).toUpperCase()
                                iconColor: line.iconInk
                            }
                            DIcon {
                                visible: line.modelData.app === null
                                anchors.centerIn: parent
                                name: line.modelData.app === null ? line.modelData.icon : ""
                                size: menu.rowIcon
                                color: line.iconInk
                            }
                        }
                        StyledText {
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width - (menu.rowIcon + menu.rowGap) * (trailing.visible ? 2 : 1)
                            text: line.modelData.text ?? ""
                            elide: Text.ElideRight
                            font.pixelSize: menu.rowFont
                            color: line.ink
                        }
                    }
                    DIcon {
                        id: trailing

                        visible: name !== ""
                        anchors.right: parent.right
                        anchors.rightMargin: menu.rowPadding
                        anchors.verticalCenter: parent.verticalCenter
                        name: line.modelData.trailingIcon ?? ""
                        size: menu.rowIcon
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
