import QtQuick
import QtQuick.Shapes
import Quickshell.Widgets
import qs.Common
import qs.DCommon.Widgets
import "../core/Actions.js" as Actions
import "../core/Batch.js" as Batch
import "../core/Menu.js" as Menu
import "../core/Palette.js" as Palette

// Only while something is dragged: the three handiest actions of its kind, then the
// cloud, and "Copy to" the favourite folders for a shelf file. Resting on a tile that has
// choices opens them as a second row under it.
// After a drop on a tile, that action runs here, in one wide tile. A tile or a choice whose
// tool is missing is greyed as DMS greys a disabled control and says Install; aimed, the note under
// the tiles names the package a drop installs (daemon.lacking); while it installs, it says so.
Item {
    id: tiles

    required property var face

    // A real clipboard row being dragged gets only its real actions; Cloud gets the daemon's accounts.
    // A shelf file (not a folder) dragged from its row gets "Copy to" last, with the favourite
    // folders as its choices, when the settings name some. A strip too narrow for every label
    // drops a spare tile instead of cutting one (Actions.roomy).
    readonly property var base: {
        const d = tiles.face.daemon;
        // Several ticked rows under Alt: only what their kinds share, as "Apply to all…" offers
        const kinds = tiles.byKey ? tiles.face.acting().kinds : [];
        const list = kinds.length > 1 || tiles.byKey && tiles.face.acting().count > 1 ? Batch.offer(kinds, d.clouds) : Actions.tiles(tiles.kind, (tiles.byKey ? tiles.face.items : d.grabbed?.model) === d.feed.rows, d.clouds);
        const copy = d.grabbed?.model === d.shelfItems && Actions.files.includes(d.dragKind) && d.dragKind !== "folder" ? Menu.copyTile(Menu.folders(d.settings.favourites).map(f => f.name)) : null;
        const own = copy ? list.concat([copy]) : list;
        const f = tiles.families;
        if (!f)
            return Actions.roomy(own, fits);
        const cloud = own.filter(t => t.icon === "cloud_upload");
        const acts = own.filter(t => t.icon !== "cloud_upload" && t.key !== "copyto");
        // One row: the kind's two handiest, then the families; the cloud is one of Share's ways
        if (tiles.look === "familles")
            return acts.slice(0, 2).concat([f.group ?? f.image, f.move, f.share].filter(t => t));
        // Two rows: the kind's own on top, with Picture before Cloud; the families under (second)
        // (Picture goes down a row when the strip is too narrow for it)
        if (tiles.look === "deux")
            return f.image && fits(acts.concat([f.image], cloud)) ? acts.concat([f.image], cloud) : acts.concat(cloud);
        // Two pages of one row: the last tile turns the page
        return tiles.page === 0 ? own.concat([f.more]) : [f.move, f.share, f.group ?? f.image, f.back].filter(t => t);
    }
    // proto(palette): the tiles are also the keyboard's. While Alt is held (face.altHeld) they show
    // for the current row, or the ticked ones, with a digit each: Alt+digit runs that tile, or opens
    // its choices, which take the digits. face.proto.digits says how a digit is drawn: "pastille"
    // (a keycap on the tile's corner), "icone" (in the icon's place), "legende" (a line of keycaps
    // under the tiles). face.proto.tiles says where the new tiles go: "familles", "deux", "pages".
    readonly property bool byKey: !tiles.face.dropHot && tiles.face.altHeld && (tiles.face.proto.digits ?? "") !== "" && tiles.face.dragLook === ""
    readonly property string digits: tiles.face.proto.digits ?? ""
    readonly property string look: tiles.face.proto.tiles ?? ""
    readonly property string kind: byKey ? tiles.face.acting().kind : tiles.face.daemon.dragKind
    property int page: 0
    // The new tiles, each a family whose choices open under it; null while the switch is empty,
    // off the shelf, or for something that is no file
    readonly property var families: {
        const s = tiles.face.acting();
        if (tiles.look === "" || !tiles.face.onShelf || !Actions.files.includes(tiles.kind))
            return null;
        const f = Palette.families({
            "kind": tiles.kind,
            "count": tiles.byKey ? s.count : 0,
            "pdf": s.pdf,
            "phone": s.phone,
            "places": Palette.places.filter(p => !p.recent).map(p => I18n.trFor("shelf", p.name))
        });
        const out = {};
        for (const id in f)
            out[id] = Object.assign(Actions.act(f[id].icon, f[id].label, "", "", true, f[id].choices.map(c => I18n.trFor("shelf", c))), {
                "family": id
            });
        out.copyto = Object.assign(Actions.act("folder_copy", Palette.copyTo, "", "", true, out.move.choices), {
            "family": "copyto"
        });
        out.more = Object.assign(Actions.act("more_horiz", Palette.more), {
            "turn": 1
        });
        out.back = Object.assign(Actions.act("arrow_back", Palette.back), {
            "turn": 0
        });
        return out;
    }
    // "deux": the families, in a lower row under the kind's own tiles
    // As many as show whole: Move to and Share first, "Copy to" the first to go (Ctrl+Shift+M has it)
    readonly property var second: {
        const f = tiles.families;
        if (!f || tiles.look !== "deux")
            return [];
        const kept = [f.move, f.share, f.group, tiles.base.includes(f.image) ? null : f.image, f.copyto].filter(t => t).slice(0, Math.max(2, Math.floor(tiles.width / (Theme.buttonHeightS * 3.75))));
        return [f.move, f.copyto, f.share, f.group, f.image].filter(t => kept.includes(t));
    }
    // Tile i of both rows, the kind's own first
    function tileAt(i) {
        return i < base.length ? base[i] : second[i - base.length];
    }
    // Where the drop acts: the grabbed row's tab, else the shelf a new drop lands on
    readonly property var model: byKey ? tiles.face.items : tiles.face.daemon.grabbed?.model ?? tiles.face.daemon.shelfItems
    // The tile whose choices are open, or -1
    property int spread: -1
    readonly property var choices: tileAt(spread)?.choices ?? []
    // A greyed aimed tile: the package a drop installs, in full (the tile's own line elides it)
    readonly property var aimedNeed: lack(tileAt(hot >= 0 ? hot : spread), "")
    // Why the aimed tile offers no account yet: they are being listed, or what is missing
    readonly property string note: aimedNeed ? installText(aimedNeed) : tileAt(hot >= 0 ? hot : spread)?.note ?? ""
    readonly property point at: mapFromItem(tiles.face, tiles.face.dragPos.x, tiles.face.dragPos.y)
    // The tile, then the choice, under the dragged pointer; -1 for none
    property int hot: -1

    // What each tile needs to show its icon, the gap and its label whole, never touching its edges
    // (the line under the label elides by design)
    readonly property var needs: base.map(need)
    // Each tile's width as shown now; a strip that cannot hold a label whole falls back to even
    // shares, and one not laid out yet to nothing
    readonly property var sizes: widths(needs, hot >= 0 ? hot : spread) ?? widths(needs.map(() => 0), hot >= 0 ? hot : spread) ?? []

    function need(tile) {
        return Theme.iconSize + Theme.spacingS + metrics.advanceWidth(I18n.trFor("shelf", tile.label)) + Theme.spacingS * 2;
    }

    // The tiles' widths with tile `lit` aimed (-1 for none): even shares, the lit tile a little wider
    // as in M3 button groups, and a label longer than its share ("Flash to USB…") takes the room it
    // needs from the shorter ones. null when some label cannot be shown whole.
    function widths(needs, lit) {
        const n = needs.length;
        const room = width - strip.spacing * (n - 1);
        const grow = n > 1 && lit >= 0 ? Theme.spacingL : 0;
        const w = needs.map((_, i) => i === lit ? room / n + grow : room / n - grow / Math.max(1, n - 1));
        const held = needs.map((_, i) => i === lit);
        for (;;) {
            const short = w.map((x, i) => x < needs[i] - 0.5);
            if (!short.includes(true))
                return w;
            short.forEach((s, i) => {
                if (s) {
                    w[i] = needs[i];
                    held[i] = true;
                }
            });
            const free = held.filter(h => !h).length;
            const left = room - w.reduce((sum, x, i) => held[i] ? sum + x : sum, 0);
            if (free === 0)
                return left >= -0.5 ? w : null;
            w.forEach((x, i) => {
                if (!held[i])
                    w[i] = left / free;
            });
        }
    }

    // Whether every label shows whole, whichever tile is aimed
    function fits(list) {
        const all = list.map(need);
        return [-1].concat(all.map((_, i) => i)).every(lit => widths(all, lit) !== null);
    }

    // The Cloud tile's choices all start with "Send to": the tile says Cloud already, so they name the account
    function short(choice) {
        const lead = I18n.trFor("shelf", "Send to %1").split("%1")[0];
        return choice.startsWith(lead) ? choice.slice(lead.length) : choice;
    }
    property int hotChoice: -1
    readonly property bool aimed: hot >= 0 || hotChoice >= 0
    // proto(dragux): the drop map takes the tiles' place while it shows
    readonly property bool offering: (tiles.face.dropHot || byKey) && base.length > 0 && !tiles.face.mapOn
    readonly property bool running: tiles.face.daemon.acted !== null && !offering

    // Judged together on each move: going down from a tile into its choices
    // leaves the tile and enters a choice in the same step.
    function aim() {
        if (byKey)
            return;
        const low = cell(under, second.length);
        const tile = low >= 0 ? base.length + low : cell(strip, base.length);
        const choice = cell(more, choices.length);
        if (tile !== hot) {
            hold.stop();
            if (tile >= 0)
                hold.start();
        }
        // Another tile, or neither row: the open choices close
        if (tile >= 0 ? tile !== spread : choice < 0)
            spread = -1;
        hot = tile;
        hotChoice = spread >= 0 ? choice : -1;
    }

    // { tools, pkg } when that action, or choice, needs a package installed first; null otherwise
    // (and for no action: a choice row closing outlives its tile for a moment)
    function lack(action, choice) {
        return action ? tiles.face.daemon.lacking(model, tiles.kind, action, choice) : null;
    }

    // proto(palette): Alt+digit. With choices open the digit is one of them; else it is a tile,
    // which opens its choices when it has several, turns the page, or runs.
    function press(n) {
        const open = tileAt(spread);
        if (open)
            return n < open.choices.length ? run(open, open.choices[n]) : undefined;
        const tile = tileAt(n);
        if (!tile || lack(tile, ""))
            return;
        if (tile.turn !== undefined)
            page = tile.turn;
        else if (tile.choices.length > 1)
            spread = n;
        else
            run(tile, tile.choices[0] ?? "");
    }

    // A tile's action from the keys, on every row it acts on; the tiles then step back
    function run(tile, choice) {
        const face = tiles.face;
        const ids = face.acting().ids;
        face.altHeld = false;
        // "Other…": every place, in the palette
        if (choice === I18n.trFor("shelf", Palette.other))
            return face.kbar.open(tile.family);
        if (tile.family)
            return face.command(Object.assign({
                "id": tile.family,
                "icon": tile.icon,
                "label": tile.label,
                "fromTile": true
            }, tile.family === "move" || tile.family === "copyto" ? {
                "arg": choice
            } : {
                "choice": choice
            }));
        ids.forEach(id => face.daemon.run(face.items, face.daemon.indexOf(face.items, id), tile, choice, ids.length === 1));
    }

    onByKeyChanged: {
        spread = -1;
        page = 0;
    }

    // What a greyed tile or choice says in place of its choice: "Install %1", or that it installs
    function installText(need) {
        return (tiles.face.daemon.tools.installing === need.pkg ? I18n.trFor("shelf", "Installing %1…") : I18n.trFor("shelf", "Install %1")).arg(need.pkg);
    }

    function cell(band, count) {
        return offering ? Actions.cell(at.x, at.y, width, band.y, band.height, count) : -1;
    }

    // proto(palette), "pastille": room over each row for the keycaps that sit astride its top edge
    readonly property real lift: byKey && digits === "pastille" ? Theme.spacingS + 2 : 0

    height: running ? live.height : offering ? lift + strip.height + under.height + legend.height + said.height + more.height : 0
    visible: height > 0
    clip: true

    // The accounts may arrive while a tile is aimed at: its choices open once they are there
    onBaseChanged: {
        spread = -1;
        if (hot >= 0)
            hold.restart();
    }
    onAtChanged: aim()

    Behavior on height {
        Motion.Spatial {}
    }

    Timer {
        id: hold

        interval: 550
        onTriggered: {
            // The accounts are listed the first time the Cloud tile is rested on: rclone may
            // reach each remote, so a drag only passing over it starts nothing
            if (tiles.hot >= 0 && tiles.tileAt(tiles.hot).icon === "cloud_upload")
                tiles.face.daemon.cloud.load();
            if (tiles.hot >= 0 && tiles.tileAt(tiles.hot).choices.length > 1)
                tiles.spread = tiles.hot;
        }
    }

    // A tile label's font, measured by fits()
    StyledText {
        id: probe

        visible: false
        font.pixelSize: Theme.fontSizeMedium
        font.weight: Font.Medium
    }
    FontMetrics {
        id: metrics

        font: probe.font
    }

    Row {
        id: strip

        y: tiles.lift
        width: parent.width
        height: Theme.buttonHeightM
        spacing: Theme.spacingXS
        visible: tiles.offering

        Repeater {
            model: tiles.base

            Rectangle {
                id: tile

                required property var modelData
                required property int index
                readonly property var need: tiles.lack(modelData, "")
                readonly property bool lit: index === tiles.hot || index === tiles.spread
                readonly property color ink: need ? Theme.onSurface_38 : lit ? Theme.primaryText : Theme.surfaceText
                // proto(palette): its digit while Alt is held, "" once choices took the digits
                readonly property string digit: tiles.byKey && tiles.spread < 0 && index < 9 ? String(index + 1) : ""
                // The lit tile takes a little room from the others, as M3 button groups do (tiles.widths)
                width: tiles.sizes[index] ?? 0
                height: strip.height
                radius: lit ? Math.min(height / 2, Theme.cornerRadiusFull) : Theme.cornerRadiusM
                color: need ? Theme.onSurface_10 : lit ? Theme.primary : Theme.surfaceContainerHighest

                Behavior on width {
                    Motion.Spatial {}
                }
                Behavior on radius {
                    Motion.Spatial {}
                }
                Behavior on color {
                    Motion.Tint {}
                }

                Row {
                    anchors.centerIn: parent
                    spacing: Theme.spacingS

                    // The aimed tile's icon comes alive: it grows and sways
                    DIcon {
                        id: glyph

                        // One sway every 880 ms, -10 then +10 degrees; unlit, it ends its sway at 0
                        property real sway: 0

                        anchors.verticalCenter: parent.verticalCenter
                        name: tile.modelData.icon
                        size: Theme.iconSize
                        filled: tile.lit
                        // proto(palette), "icone": the digit takes the icon's place while Alt is held
                        color: keyed.active ? "transparent" : tile.need ? Theme.onSurface_38 : tile.lit ? Theme.primaryText : Theme.primary
                        scale: tile.lit ? 1.2 : 1

                        // Made only while it shows: a tile at rest holds nothing more than before
                        Loader {
                            id: keyed

                            anchors.centerIn: parent
                            active: tile.digit !== "" && tiles.digits === "icone"
                            sourceComponent: DKeycap {
                                text: tile.digit
                            }
                        }
                        rotation: tiles.face.moving ? -10 * Math.sin(sway) : 0

                        Behavior on scale {
                            Motion.Spatial {}
                        }
                        FrameAnimation {
                            running: tiles.face.moving && (tile.lit || glyph.sway > 0)
                            onTriggered: {
                                const next = glyph.sway + frameTime * Math.PI * 2 / 0.88;
                                glyph.sway = !tile.lit && next >= Math.PI * 2 ? 0 : next % (Math.PI * 2);
                            }
                        }
                    }

                    Column {
                        anchors.verticalCenter: parent.verticalCenter

                        StyledText {
                            text: I18n.trFor("shelf", tile.modelData.label)
                            font.pixelSize: Theme.fontSizeMedium
                            font.weight: Font.Medium
                            color: tile.ink
                        }

                        // What a drop here does right away; a chevron says there are other choices
                        Row {
                            visible: tile.modelData.choices.length > 0 || tile.need !== null
                            spacing: 2

                            StyledText {
                                id: choiceLine

                                anchors.verticalCenter: parent.verticalCenter
                                // Elided here, so a cut after a word drops its space: "Proton…", not "Proton …"
                                text: cut.elidedText.replace(/\s+…$/, "…")
                                wrapMode: Text.NoWrap
                                font.pixelSize: Theme.fontSizeSmall
                                color: tile.ink
                                opacity: 0.8

                                TextMetrics {
                                    id: cut

                                    font: choiceLine.font
                                    elide: Text.ElideRight
                                    elideWidth: tile.width - Theme.iconSize - Theme.fontSizeMedium - Theme.spacingS * 3 - 2
                                    // A greyed tile only says Install: the package's name, too long here
                                    // ("Install ffmpeg-f…"), comes in full in the note under the tiles
                                    // once aimed, as a tooltip would (a drag gets no hover)
                                    text: !tile.need ? tiles.short(tiles.face.daemon.chosen(tiles.kind, tile.modelData)) : tiles.face.daemon.tools.installing === tile.need.pkg ? I18n.trFor("shelf", "Installing…") : I18n.trFor("shelf", "Install")
                                }
                            }

                            DIcon {
                                anchors.verticalCenter: parent.verticalCenter
                                visible: tile.modelData.choices.length > 0
                                name: "keyboard_arrow_down"
                                size: Theme.fontSizeMedium
                                color: tile.ink
                                opacity: 0.8
                            }
                        }
                    }
                }

                // proto(palette), "pastille": the digit as a keycap astride the tile's top edge
                DKeycap {
                    x: Theme.spacingM
                    y: -height / 2
                    visible: scale > 0
                    scale: tile.digit !== "" && tiles.digits === "pastille" ? 1 : 0
                    text: tile.digit === "" ? " " : tile.digit

                    Behavior on scale {
                        Motion.Spatial {}
                    }
                }
            }
        }
    }

    // proto(palette), "deux": the families, lower tiles of their own row; aimed and lit as the others
    Row {
        id: under

        anchors.top: strip.bottom
        width: parent.width
        height: tiles.second.length > 0 ? Theme.buttonHeightS + topPadding : 0
        topPadding: Theme.spacingXS + tiles.lift
        spacing: Theme.spacingXS
        visible: tiles.offering

        Repeater {
            model: tiles.second

            Rectangle {
                id: low

                required property var modelData
                required property int index
                readonly property int at: tiles.base.length + index
                readonly property bool lit: at === tiles.hot || at === tiles.spread
                readonly property color ink: lit ? Theme.primaryText : Theme.surfaceText
                readonly property string digit: tiles.byKey && tiles.spread < 0 && at < 9 ? String(at + 1) : ""

                width: (tiles.width - under.spacing * (tiles.second.length - 1)) / tiles.second.length
                height: Theme.buttonHeightS
                radius: lit ? Math.min(height / 2, Theme.cornerRadiusFull) : Theme.cornerRadiusM
                color: lit ? Theme.primary : Theme.surfaceContainerHighest

                Behavior on radius {
                    Motion.Spatial {}
                }
                Behavior on color {
                    Motion.Tint {}
                }

                Row {
                    anchors.centerIn: parent
                    spacing: Theme.spacingXS

                    DIcon {
                        anchors.verticalCenter: parent.verticalCenter
                        name: low.modelData.icon
                        size: Theme.iconSize - 4
                        filled: low.lit
                        color: lowKeyed.active ? "transparent" : low.lit ? Theme.primaryText : Theme.primary

                        Loader {
                            id: lowKeyed

                            anchors.centerIn: parent
                            active: low.digit !== "" && tiles.digits === "icone"
                            sourceComponent: DKeycap {
                                text: low.digit
                            }
                        }
                    }

                    StyledText {
                        anchors.verticalCenter: parent.verticalCenter
                        text: I18n.trFor("shelf", low.modelData.label)
                        font.pixelSize: Theme.fontSizeMedium
                        font.weight: Font.Medium
                        color: low.ink
                    }

                    DIcon {
                        anchors.verticalCenter: parent.verticalCenter
                        name: "keyboard_arrow_down"
                        size: Theme.fontSizeMedium
                        color: low.ink
                        opacity: 0.8
                    }
                }

                DKeycap {
                    x: Theme.spacingM
                    y: -height / 2
                    visible: scale > 0
                    scale: low.digit !== "" && tiles.digits === "pastille" ? 1 : 0
                    text: low.digit === "" ? " " : low.digit

                    Behavior on scale {
                        Motion.Spatial {}
                    }
                }
            }
        }
    }

    // proto(palette), "legende": a line of keycaps under the tiles, each under its own
    Item {
        id: legend

        readonly property bool on: tiles.byKey && tiles.digits === "legende" && tiles.spread < 0

        anchors.top: under.bottom
        width: parent.width
        height: on ? Theme.fontSizeSmall * 2 + Theme.spacingXS : 0
        visible: tiles.offering && on

        Repeater {
            model: legend.on ? tiles.base.length + tiles.second.length : 0

            DKeycap {
                required property int index
                readonly property bool lower: index >= tiles.base.length
                readonly property real each: tiles.width / Math.max(1, lower ? tiles.second.length : tiles.base.length)

                // Under its tile: the top row's widths as shown, the lower row's even shares
                x: (lower ? each * (index - tiles.base.length + 0.5) : tiles.sizes.slice(0, index).reduce((sum, w) => sum + w + strip.spacing, 0) + (tiles.sizes[index] ?? 0) / 2) - width / 2
                y: Theme.spacingXS
                visible: index < 9 && (!lower || tiles.second.length > 0)
                text: (lower ? "↓ " : "") + (index + 1)
            }
        }
    }

    StyledText {
        id: said

        anchors.top: legend.bottom
        width: parent.width
        // contentHeight, not implicitHeight: reading the latter while a new note lays out re-enters this binding
        height: text !== "" ? contentHeight + topPadding : 0
        visible: tiles.offering && text !== ""
        topPadding: Theme.spacingXS
        text: tiles.note
        wrapMode: Text.WordWrap
        // Its height follows its text: an elide would make the text follow the height back
        elide: Text.ElideNone
        horizontalAlignment: Text.AlignHCenter
        font.pixelSize: Theme.fontSizeSmall
        color: tiles.aimedNeed || tiles.face.daemon.cloud.loading ? Theme.surfaceVariantText : Theme.error
    }

    // The open tile's choices, added under the tiles: one more row to aim at
    Row {
        id: more

        anchors.top: said.bottom
        width: parent.width
        height: tiles.choices.length > 0 ? Theme.buttonHeightS + Theme.spacingXS : 0
        topPadding: Theme.spacingXS
        spacing: Theme.spacingXS
        visible: tiles.offering

        Repeater {
            model: tiles.choices

            Rectangle {
                id: choice

                required property string modelData
                required property int index
                readonly property var need: tiles.lack(tiles.tileAt(tiles.spread), modelData)
                readonly property bool lit: index === tiles.hotChoice
                readonly property color ink: need ? Theme.onSurface_38 : lit ? Theme.primaryText : Theme.surfaceText
                // proto(palette): the open choices take the digits
                readonly property string digit: tiles.byKey && index < 9 ? String(index + 1) : ""

                width: (tiles.width - more.spacing * (tiles.choices.length - 1)) / tiles.choices.length
                height: Theme.buttonHeightS
                radius: lit ? Math.min(height / 2, Theme.cornerRadiusFull) : Theme.cornerRadiusS
                color: need ? Theme.onSurface_10 : lit ? Theme.primary : Theme.withAlpha(Theme.primary, 0.14)

                Behavior on radius {
                    Motion.Spatial {}
                }
                Behavior on color {
                    Motion.Tint {}
                }

                Row {
                    anchors.centerIn: parent
                    spacing: Theme.spacingXS

                    DKeycap {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: choice.digit !== ""
                        text: choice.digit
                    }

                    // The choice a quick drop on the tile applies
                    DIcon {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: choice.index === 0 && choice.digit === ""
                        name: "check"
                        size: Theme.fontSizeLarge
                        color: choice.ink
                    }

                    StyledText {
                        anchors.verticalCenter: parent.verticalCenter
                        width: Math.min(implicitWidth, choice.width - Theme.spacingM * 2 - (choice.index === 0 || choice.digit !== "" ? Theme.fontSizeLarge + Theme.spacingXS : 0))
                        text: tiles.short(choice.modelData)
                        wrapMode: Text.NoWrap
                        elide: Text.ElideRight
                        font.pixelSize: Theme.fontSizeMedium
                        font.weight: choice.lit ? Font.Medium : Font.Normal
                        color: choice.ink
                    }
                }
            }
        }
    }

    // The action a tile started: it fills up, then turns into its result
    ClippingRectangle {
        id: live

        readonly property bool over: tiles.face.daemon.actedDone !== ""
        readonly property color tone: !over ? Theme.primary : tiles.face.daemon.actedOk ? Theme.success : Theme.error
        // Progress arrives in steps; this glides between them
        property real shown: over ? 1 : Math.max(0, tiles.face.daemon.actedProgress)
        // The front of the fill is liquid while the work runs, and settles flat when it ends
        property real slosh: over ? 0 : 1
        property real phase: 0

        // The filled part, its right edge a wave that travels down
        function liquid(w, h, to, amp, turn) {
            const x = w * to;
            let path = "M 0 0 ";
            for (let i = 0; i <= 12; i++)
                path += `L ${Math.max(0, x + Math.min(amp, x) * Math.sin(turn + i / 12 * 7))} ${h * i / 12} `;
            return path + `L 0 ${h} Z`;
        }

        onOverChanged: {
            if (over)
                settled.restart();
        }

        Behavior on shown {
            Motion.Effect {}
        }
        Behavior on slosh {
            Motion.Effect {}
        }

        FrameAnimation {
            running: live.visible && live.slosh > 0 && tiles.face.moving
            onTriggered: live.phase = (live.phase + frameTime * 6) % (Math.PI * 2)
        }

        // A small breath when the result lands
        Motion.Spatial {
            id: settled

            target: live
            property: "scale"
            from: 0.96
            to: 1
        }

        width: parent.width
        // Half a tile: a bar to read at a glance, not a button
        height: strip.height / 2
        visible: tiles.running
        radius: Math.min(height / 2, Theme.cornerRadiusFull)
        color: Theme.surfaceContainerHighest

        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer

            ShapePath {
                fillColor: Theme.withAlpha(live.tone, 0.3)
                strokeColor: "transparent"

                Behavior on fillColor {
                    Motion.Tint {}
                }

                PathSvg {
                    path: live.liquid(live.width, live.height, live.shown, 5 * live.slosh, live.phase)
                }
            }
        }

        // A light that keeps crossing the filled part while the work runs
        Item {
            width: live.width * live.shown
            height: live.height
            clip: true
            opacity: live.slosh

            Rectangle {
                id: sheen

                property real sweep: 0

                x: sweep * (parent.width + width) - width
                width: live.height * 4
                height: parent.height

                // Crosses once every 1.8 s
                FrameAnimation {
                    running: live.visible && live.slosh > 0 && tiles.face.moving
                    onTriggered: sheen.sweep = (sheen.sweep + frameTime / 1.8) % 1
                }

                gradient: Gradient {
                    orientation: Gradient.Horizontal

                    GradientStop {
                        position: 0
                        color: Theme.withAlpha(live.tone, 0)
                    }
                    GradientStop {
                        position: 0.5
                        color: Theme.withAlpha(live.tone, 0.3)
                    }
                    GradientStop {
                        position: 1
                        color: Theme.withAlpha(live.tone, 0)
                    }
                }
            }
        }

        Row {
            anchors.centerIn: parent
            spacing: Theme.spacingS

            DIcon {
                anchors.verticalCenter: parent.verticalCenter
                name: !live.over ? tiles.face.daemon.acted?.icon ?? "" : tiles.face.daemon.actedOk ? "check_circle" : "error"
                filled: live.over
                size: Theme.fontSizeLarge
                color: live.tone
                scale: live.over ? 1.25 : 1

                Behavior on scale {
                    Motion.Spatial {}
                }
            }

            StyledText {
                anchors.verticalCenter: parent.verticalCenter
                text: live.over ? tiles.face.daemon.actedDone : tiles.face.progressText(tiles.face.daemon.acted?.label ?? "", tiles.face.daemon.actedProgress)
                font.pixelSize: Theme.fontSizeSmall
                font.weight: Font.Medium
                color: Theme.surfaceText
            }
        }
    }
}
