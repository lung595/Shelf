import QtQuick
import QtQuick.Shapes
import qs.Common
import qs.DCommon.Widgets
import "../core/Actions.js" as Actions
import "../core/Parse.js" as Parse

// proto(cloudfs). A file dropped on the Cloud tile is put in a folder of the drive, in the whole
// panel. This file draws what the place browser does not have yet, over the face's body, on the
// same source (store/PlacesMock.qml), under the same header (ui/Crumbs.qml):
//   "ressort"   nothing here but the bar: ShelfFace's own list and pane, folders spring-loaded
//   "colonnes"  three columns, Finder's column view: where it is, the folder, what the row holds
//   "palette"   destinations to search, Raycast's list: recent folders first, then every folder
//   "grille"    folders as large cards, iPadOS Files' icons: wide targets for a held drag
// and, in all four, the floating bar of a file dropped first that waits for its folder.
// Made-up files only. A real build keeps one of them and draws its rows with ui/Row.qml.
Item {
    id: fs

    required property var face
    readonly property var source: fs.face.daemon.places
    readonly property string look: source.look
    readonly property bool own: fs.face.altBody
    readonly property var carry: source.carry
    readonly property bool held: carry?.held === true
    readonly property string query: fs.face.search.text.trim().toLowerCase()
    // The row the keys are on, in the look's own list
    property int cur: 0
    // The folder shown, as the looks read it
    readonly property var listed: source.at === "proton" && !source.loading ? (source.listOf(source.path) ?? []).filter(e => fs.look === "palette" || fs.query === "" || e.name.toLowerCase().includes(fs.query)) : []
    // The files on their way into this folder (the source's own rows), between its folders and
    // its files; `live` holds how far each is, so a step of progress redraws no row
    property int rev: 0
    property var live: ({})
    readonly property var arriving: {
        rev;
        const out = [];
        for (let i = 0; i < source.rows.count; i++) {
            const r = source.rows.get(i);
            if (r.passing)
                out.push({
                    "name": r.title,
                    "folder": false,
                    "kind": r.kind,
                    "size": r.size,
                    "min": 0,
                    "passing": true
                });
        }
        return out;
    }
    readonly property var here: listed.filter(e => e.folder).concat(arriving, listed.filter(e => !e.folder))

    function watch() {
        const now = {};
        for (let i = 0; i < source.rows.count; i++) {
            const r = source.rows.get(i);
            if (r.passing)
                now[r.title] = {
                    "busy": r.op !== "",
                    "progress": r.progress,
                    "said": r.op !== "" ? fs.face.progressText(r.op, r.progress) : r.done
                };
        }
        live = now;
    }

    // Where the row or card of that name is, in the face (the previews aim a drag at it)
    function spot(name) {
        const group = look === "grille" ? cards : middle.rows;
        for (let i = 0; i < group.count; i++)
            if (group.itemAt(i)?.e.name === name)
                return group.itemAt(i).mapToItem(fs.face, group.itemAt(i).width / 2, group.itemAt(i).height / 2);
        return Qt.point(0, 0);
    }

    Connections {
        target: fs.source.rows

        function onCountChanged() {
            fs.rev++;
            fs.watch();
        }
        function onDataChanged() {
            fs.watch();
        }
    }
    // The palette's rows: { head } or { path, name, where, count, recent }
    readonly property var found: {
        const all = source.at === "proton" ? source.folders() : [];
        const said = f => Object.assign({}, f, {
                "where": f.where === "" ? source.names.proton : source.names.proton + " › " + f.where
            });
        if (query !== "") {
            // Each typed word must be somewhere in the path: "doc fact" finds Documents › Factures
            const hits = all.filter(f => query.split(/\s+/).every(w => (f.where + " " + f.name).toLowerCase().includes(w)));
            return [
                {
                    "head": I18n.trFor("shelf", "%1 of %2 folders").arg(hits.length).arg(all.length)
                }
            ].concat(hits.map(said));
        }
        const recent = source.recent.map(r => all.find(f => f.path.join("/") === r.join("/"))).filter(f => f);
        return [
            {
                "head": I18n.trFor("shelf", "Recent")
            }
        ].concat(recent.map(f => Object.assign(said(f), {
                "recent": true
            })), [
            {
                "head": I18n.trFor("shelf", "All folders")
            }
        ], all.map(said));
    }
    // What the keys can stand on
    readonly property var stops: look === "palette" ? found.map((f, i) => f.head ? -1 : i).filter(i => i >= 0) : here.map((_, i) => i)
    readonly property var picked: look === "palette" ? found[cur] ?? null : here[cur] ?? null
    // Where a "put here" goes, and its name
    readonly property var goal: look === "palette" && picked?.path ? picked.path : source.path
    readonly property real line: Theme.buttonHeightS + Theme.spacingXS
    readonly property int perRow: 3

    function first() {
        cur = look === "palette" ? Math.max(0, found.findIndex(f => !f.head)) : 0;
    }

    function move(by) {
        const at = stops.indexOf(cur);
        if (stops.length > 0)
            cur = stops[Math.max(0, Math.min(stops.length - 1, (at < 0 ? 0 : at) + by))];
    }

    // The keys of the three looks drawn here: true when the key was theirs. Arrows move, Enter
    // (or →) opens a folder, ← or Backspace goes up; Ctrl+Enter puts the file in the folder shown.
    // The palette's rows are destinations: Enter puts the file there, → opens it in the browser.
    function key(event) {
        const k = event.key;
        const enter = k === Qt.Key_Return || k === Qt.Key_Enter;
        const ctrl = (event.modifiers & Qt.ControlModifier) !== 0;
        if (!own || source.loading)
            return false;
        if (k === Qt.Key_Down || k === Qt.Key_Up)
            move((k === Qt.Key_Down ? 1 : -1) * (look === "grille" ? perRow : 1));
        else if (look === "grille" && (k === Qt.Key_Left || k === Qt.Key_Right))
            move(k === Qt.Key_Right ? 1 : -1);
        else if (look === "palette" && enter && picked && carry)
            source.put(picked.path);
        else if (look === "palette" && (k === Qt.Key_Right || enter) && picked) {
            // The palette hands over to the browser: the same folders, read as a list
            source.look = "ressort";
            source.goto(picked.path);
        } else if (enter && ctrl && carry)
            source.put(source.path);
        else if ((enter || k === Qt.Key_Right && look === "colonnes") && picked?.folder)
            source.goto(source.path.concat([picked.name]));
        else if (k === Qt.Key_Left && look === "colonnes" && source.path.length > 0)
            source.up();
        else
            return false;
        return true;
    }

    // The folder under a held drag, for the face's spring: its name, or ""
    function hit(x, y) {
        const group = look === "grille" ? cards : look === "colonnes" ? middle.rows : null;
        for (let i = 0; group && i < group.count; i++) {
            const item = group.itemAt(i);
            const p = item ? item.mapFromItem(fs.face, x, y) : null;
            if (p && item.contains(p))
                return item.e.folder ? item.e.name : "";
        }
        return "";
    }

    objectName: "fs"
    visible: fs.face.browsing && source.look !== ""
    onHereChanged: {
        // Back up a folder: the one just left is the current row again
        const back = here.findIndex(e => e.name === source.child);
        cur = look === "palette" ? cur : Math.max(0, back);
    }
    onFoundChanged: {
        if (look === "palette")
            first();
    }
    onLookChanged: first()

    // One row of a column or of the palette: leading visual, name, a line under it
    component Entry: Item {
        id: entry

        required property var e
        property bool current: false
        property bool faint: false
        property string sub: ""
        property string trail: ""
        readonly property bool sprung: fs.held && fs.source.aim !== "" && fs.source.aim === entry.e.name
        readonly property color ink: fs.face.accentOf({
            "kind": entry.e.kind ?? "folder"
        })
        // On its way to the drive: the "Outline" look, then what the source says of it
        readonly property var state: entry.e.passing ? fs.live[entry.e.name] ?? null : null
        readonly property bool busy: state?.busy === true

        height: fs.line
        opacity: faint && !state ? 0.5 : 1

        Edge {
            anchors.fill: parent
            on: entry.busy
        }

        Rectangle {
            anchors.fill: parent
            anchors.topMargin: 1
            anchors.bottomMargin: 1
            radius: Math.min(height / 2, Theme.cornerRadiusL)
            color: entry.sprung ? Theme.withAlpha(Theme.primary, 0.2) : entry.current ? Theme.withAlpha(entry.ink, 0.14) : "transparent"

            Behavior on color {
                Motion.Tint {}
            }
        }

        DRingGauge {
            id: lead

            x: Theme.spacingXS
            anchors.verticalCenter: parent.verticalCenter
            width: Theme.buttonHeightS - Theme.spacingXS
            height: width
            strokeWidth: 3
            value: entry.sprung ? fs.face.springT : -1

            Rectangle {
                anchors.fill: parent
                anchors.margins: entry.sprung ? 4 : 0
                radius: entry.sprung || entry.busy ? width / 2 : Theme.cornerRadiusM
                color: Theme.withAlpha(entry.ink, 0.16)

                DIcon {
                    anchors.centerIn: parent
                    name: entry.e.icon ?? (entry.busy ? "cloud_upload" : entry.sprung ? "folder_open" : Actions.glyph[entry.e.kind ?? "folder"] ?? "draft")
                    filled: (entry.e.kind ?? "folder") === "folder"
                    size: Theme.iconSize - 6
                    color: entry.ink
                }
            }
        }

        DCircularWavyProgress {
            anchors.fill: lead
            anchors.margins: -2
            visible: entry.busy
            progress: entry.state?.progress ?? 0
            color: Theme.primary
        }

        Column {
            anchors.left: lead.right
            anchors.leftMargin: Theme.spacingS
            anchors.right: tail.left
            anchors.rightMargin: Theme.spacingXS
            anchors.verticalCenter: parent.verticalCenter

            StyledText {
                width: parent.width
                text: entry.e.name
                maximumLineCount: 1
                wrapMode: Text.NoWrap
                elide: Text.ElideMiddle
                font.pixelSize: Theme.fontSizeMedium
                color: Theme.surfaceText
            }

            StyledText {
                width: parent.width
                visible: text !== ""
                text: entry.state ? entry.state.said : entry.sub
                elide: Text.ElideRight
                font.pixelSize: Theme.fontSizeSmall
                color: entry.busy ? Theme.primary : entry.state ? Theme.success : Theme.surfaceVariantText
            }
        }

        Item {
            id: tail

            anchors.right: parent.right
            anchors.rightMargin: Theme.spacingXS
            anchors.verticalCenter: parent.verticalCenter
            width: entry.trail !== "" ? cap.width : chevron.visible ? chevron.width : 0
            height: parent.height

            DKeycap {
                id: cap

                anchors.verticalCenter: parent.verticalCenter
                visible: entry.trail !== ""
                text: entry.trail
            }

            DIcon {
                id: chevron

                anchors.verticalCenter: parent.verticalCenter
                visible: entry.trail === "" && entry.e.folder === true
                name: "chevron_right"
                size: Theme.fontSizeLarge
                color: Theme.surfaceVariantText
            }
        }
    }

    // The dashed edge of a file that is on its way (the "Outline" look)
    component Edge: Shape {
        id: edge

        property bool on: false
        property real bend: Math.min(height / 2, Theme.cornerRadiusL)

        opacity: on ? 1 : 0
        visible: opacity > 0
        preferredRendererType: Shape.CurveRenderer

        Behavior on opacity {
            Motion.Effect {}
        }

        ShapePath {
            strokeColor: Theme.withAlpha(Theme.primary, 0.7)
            strokeWidth: 1.5
            strokeStyle: ShapePath.DashLine
            dashPattern: [4, 3]
            fillColor: Theme.withAlpha(Theme.primary, 0.05)

            PathRectangle {
                x: 1
                y: 2
                width: edge.width - 2
                height: edge.height - 4
                radius: edge.bend
            }
        }
    }

    // A calm tonal card, the frame of a column or of a preview
    component Card: Rectangle {
        property bool lifted: false

        radius: Theme.cornerRadiusL
        color: lifted ? Theme.surfaceContainerHigh : Theme.surfaceContainer
    }

    // A big figure with its small caption
    component Figure: Column {
        property alias value: big.text
        property alias caption: small.text
        property color ink: Theme.primary

        StyledText {
            id: big

            font.pixelSize: Theme.fontSizeXLarge
            font.weight: Font.Bold
            color: parent.ink
        }

        StyledText {
            id: small

            font.pixelSize: Theme.fontSizeSmall
            color: Theme.surfaceVariantText
        }
    }

    // What a row holds, said before it is entered: a folder's rows as last read (never fetched
    // for a glance), a file's figures. rclone gives no thumbnail: a file's kind stands in, and
    // its real preview is one download away, asked for with Space, small files only.
    component Glance: Item {
        id: glance

        // { name, folder, kind, size, min, cloud } and the folder it is in
        property var e: null
        property var inside: []
        readonly property var rows: e?.folder ? fs.source.listOf(inside.concat([e.name])) : null
        readonly property color ink: fs.face.accentOf({
            "kind": e?.kind ?? "folder"
        })

        Column {
            anchors.fill: parent
            anchors.margins: Theme.spacingS
            visible: glance.e !== null && glance.e.folder === true
            spacing: 0

            Repeater {
                model: (glance.rows ?? []).slice(0, Math.max(0, Math.floor((glance.height - Theme.spacingS * 2 - Theme.buttonHeightM) / fs.line)))

                Entry {
                    required property var modelData

                    width: parent.width
                    e: modelData
                    faint: fs.carry !== null && !modelData.folder
                    sub: modelData.folder ? "" : Parse.size(modelData.size)
                }
            }

            // Never listed since the shell started: nothing is read for a glance
            Column {
                width: parent.width
                visible: glance.rows === null
                topPadding: Theme.spacingL
                spacing: Theme.spacingS

                Repeater {
                    model: 3

                    Rectangle {
                        required property int index

                        x: Theme.spacingS
                        width: (parent.width - Theme.spacingL) * [0.7, 0.5, 0.6][index]
                        height: Theme.fontSizeSmall
                        radius: height / 2
                        color: Theme.withAlpha(Theme.surfaceText, 0.08)
                    }
                }

                StyledText {
                    x: Theme.spacingS
                    width: parent.width - Theme.spacingL
                    wrapMode: Text.WordWrap
                    text: I18n.trFor("shelf", "Not read yet. It is listed when you open it (about 1 s).")
                    font.pixelSize: Theme.fontSizeSmall
                    color: Theme.surfaceVariantText
                }
            }
        }

        Figure {
            anchors.left: parent.left
            anchors.bottom: parent.bottom
            anchors.margins: Theme.spacingM
            visible: glance.e !== null && glance.e.folder === true && glance.rows !== null
            value: glance.rows?.length ?? 0
            caption: I18n.trFor("shelf", "items · read %1").arg(fs.source.age(2))
        }

        Column {
            anchors.fill: parent
            anchors.margins: Theme.spacingM
            visible: glance.e !== null && glance.e.folder !== true
            spacing: Theme.spacingM

            DMaterialShape {
                anchors.horizontalCenter: parent.horizontalCenter
                width: Math.min(parent.width * 0.5, glance.height * 0.34)
                height: width
                shape: "cookie9"
                color: Theme.withAlpha(glance.ink, 0.18)

                DIcon {
                    anchors.centerIn: parent
                    name: Actions.glyph[glance.e?.kind ?? "file"] ?? "draft"
                    size: parent.width * 0.42
                    color: glance.ink
                }
            }

            StyledText {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WrapAnywhere
                maximumLineCount: 2
                elide: Text.ElideRight
                text: glance.e?.name ?? ""
                font.pixelSize: Theme.fontSizeMedium
                font.weight: Font.Medium
                color: Theme.surfaceText
            }

            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: Theme.spacingL

                Figure {
                    value: Parse.size(glance.e?.size ?? 0)
                    caption: I18n.trFor("shelf", "size")
                    ink: glance.ink
                }

                Figure {
                    value: fs.source.age(glance.e?.min ?? 0)
                    caption: I18n.trFor("shelf", "modified")
                    ink: Theme.surfaceText
                }
            }

            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: Theme.spacingXS

                DKeycap {
                    anchors.verticalCenter: parent.verticalCenter
                    text: I18n.trFor("shelf", "Space")
                }

                StyledText {
                    anchors.verticalCenter: parent.verticalCenter
                    text: (glance.e?.size ?? 0) <= 5e6 ? I18n.trFor("shelf", "downloads the preview") : I18n.trFor("shelf", "too large to preview")
                    font.pixelSize: Theme.fontSizeSmall
                    color: Theme.surfaceVariantText
                }
            }
        }
    }

    // --- "colonnes": where it is, the folder, what the row holds ------------------------------
    Row {
        id: columns

        anchors.fill: parent
        visible: fs.own && fs.look === "colonnes" && !fs.source.loading
        spacing: Theme.spacingS

        // The folder above, or the accounts at the drive's root
        Card {
            width: Math.round((columns.width - Theme.spacingS * 2) * 0.24)
            height: columns.height

            Column {
                anchors.fill: parent
                anchors.margins: Theme.spacingXS

                Repeater {
                    model: fs.source.path.length === 0 ? fs.source.accounts.map(a => ({
                                "name": a,
                                "folder": true,
                                "icon": "cloud",
                                "on": a === fs.source.accounts[0]
                            })) : (fs.source.listOf(fs.source.path.slice(0, -1)) ?? []).filter(e => e.folder).map(e => Object.assign({
                            "on": e.name === fs.source.path[fs.source.path.length - 1]
                        }, e))

                    Entry {
                        required property var modelData

                        width: parent.width
                        e: Object.assign({}, modelData, {
                            "folder": false
                        })
                        current: modelData.on
                        faint: !modelData.on
                    }
                }
            }
        }

        Card {
            id: middle

            readonly property alias rows: rows

            width: Math.round((columns.width - Theme.spacingS * 2) * 0.4)
            height: columns.height
            lifted: true

            Column {
                anchors.fill: parent
                anchors.margins: Theme.spacingXS

                Repeater {
                    id: rows

                    model: fs.look === "colonnes" ? fs.here.slice(0, Math.floor((middle.height - Theme.spacingS) / fs.line)) : []

                    Entry {
                        required property var modelData
                        required property int index

                        width: parent.width
                        e: modelData
                        current: index === fs.cur && !fs.held
                        // What is carried goes in a folder: files only say what is there already
                        faint: fs.carry !== null && !modelData.folder
                        sub: modelData.folder ? "" : Parse.size(modelData.size)
                    }
                }
            }
        }

        Card {
            width: columns.width - Theme.spacingS * 2 - Math.round((columns.width - Theme.spacingS * 2) * 0.24) - middle.width
            height: columns.height

            Glance {
                anchors.fill: parent
                e: fs.look === "colonnes" ? (fs.held ? fs.here.find(e => e.name === fs.source.aim) ?? null : fs.picked) : null
                inside: fs.source.path
            }
        }
    }

    // --- "palette": destinations to search --------------------------------------------------------
    Row {
        id: palette

        anchors.fill: parent
        visible: fs.own && fs.look === "palette" && !fs.source.loading
        spacing: Theme.spacingS

        Card {
            id: results

            width: Math.round((palette.width - Theme.spacingS) * 0.56)
            height: palette.height
            lifted: true
            clip: true

            Column {
                x: Theme.spacingXS
                // The list follows the keys
                y: Theme.spacingXS - Math.max(0, Math.min(implicitHeight - results.height + Theme.spacingS, (fs.cur - 5) * fs.line))
                width: parent.width - Theme.spacingXS * 2

                Behavior on y {
                    Motion.Spatial {}
                }

                Repeater {
                    model: fs.look === "palette" ? fs.found : []

                    Item {
                        id: hit

                        required property var modelData
                        required property int index

                        width: parent.width
                        height: modelData.head ? Theme.buttonHeightS - Theme.spacingS : fs.line

                        StyledText {
                            x: Theme.spacingS
                            anchors.bottom: parent.bottom
                            anchors.bottomMargin: Theme.spacingXS
                            visible: hit.modelData.head !== undefined
                            text: hit.modelData.head ?? ""
                            font.pixelSize: Theme.fontSizeSmall
                            font.weight: Font.Medium
                            color: Theme.primary
                        }

                        Entry {
                            anchors.fill: parent
                            visible: hit.modelData.head === undefined
                            e: hit.modelData.head === undefined ? Object.assign({
                                "icon": hit.modelData.recent ? "history" : undefined
                            }, hit.modelData, {
                                "folder": false
                            }) : ({
                                    "name": ""
                                })
                            current: hit.index === fs.cur
                            sub: hit.modelData.where ?? ""
                            trail: hit.index === fs.cur ? "↵" : ""
                        }
                    }
                }

                // A search that finds nothing offers to make the folder
                Entry {
                    width: parent.width
                    visible: fs.query !== "" && fs.found.length === 1
                    e: ({
                            "name": I18n.trFor("shelf", "New folder “%1”").arg(fs.face.search.text.trim()),
                            "icon": "create_new_folder"
                        })
                    sub: I18n.trFor("shelf", "in %1").arg(fs.source.names.proton ?? "")
                    current: true
                    trail: "Ctrl+N"
                }
            }
        }

        Card {
            width: palette.width - Theme.spacingS - results.width
            height: palette.height

            Glance {
                anchors.fill: parent
                e: fs.look === "palette" && fs.picked?.path ? ({
                        "name": fs.picked.name,
                        "folder": true
                    }) : null
                inside: fs.picked?.path?.slice(0, -1) ?? []
            }
        }
    }

    // A folder (large) or a file (small) of the grid; `at` is its place among the keys' stops
    component Tile: Card {
        id: card

        required property var modelData
        required property int index
        property int offset: 0
        readonly property var e: modelData
        readonly property bool sprung: fs.held && fs.source.aim === e.name
        readonly property bool current: index + offset === fs.cur && !fs.held && fs.live[e.name] === undefined
        readonly property color ink: fs.face.accentOf({
            "kind": e.kind
        })
        readonly property var inside: e.folder ? fs.source.listOf(fs.source.path.concat([e.name])) : null
        readonly property var state: e.passing ? fs.live[e.name] ?? null : null
        readonly property bool busy: state?.busy === true

        width: grid.cell
        height: e.folder ? Theme.buttonHeightM * 2 - Theme.spacingS : Theme.buttonHeightM
        lifted: e.folder
        color: sprung ? Theme.withAlpha(Theme.primary, 0.22) : current ? Theme.withAlpha(ink, 0.18) : e.folder ? Theme.surfaceContainerHigh : Theme.surfaceContainer
        opacity: fs.carry !== null && !e.folder ? 0.5 : 1
        scale: sprung ? 1.05 : 1
        z: sprung ? 1 : 0

        Behavior on scale {
            Motion.Spatial {}
        }
        Behavior on color {
            Motion.Tint {}
        }

        Edge {
            anchors.fill: parent
            on: card.busy
            bend: Theme.cornerRadiusL
        }

        DCircularWavyProgress {
            anchors.fill: badge
            anchors.margins: -2
            visible: card.busy
            progress: card.state?.progress ?? 0
            color: Theme.primary
        }

        DRingGauge {
            id: badge

            x: Theme.spacingM
            y: card.e.folder ? Theme.spacingM : (card.height - height) / 2
            width: Theme.buttonHeightS
            height: width
            strokeWidth: 3
            value: card.sprung ? fs.face.springT : -1

            DMaterialShape {
                anchors.fill: parent
                anchors.margins: card.sprung ? 5 : 0
                shape: card.e.folder ? "clover4" : "cookie9"
                color: Theme.withAlpha(card.ink, 0.2)

                DIcon {
                    anchors.centerIn: parent
                    name: card.busy ? "cloud_upload" : card.sprung ? "folder_open" : Actions.glyph[card.e.kind] ?? "draft"
                    filled: card.e.folder
                    size: Theme.iconSize - 6
                    color: card.ink
                }
            }
        }

        // A folder's figure: what it holds, when that is known
        Figure {
            anchors.right: parent.right
            anchors.rightMargin: Theme.spacingM
            y: Theme.spacingS
            visible: card.e.folder && card.inside !== null
            value: card.inside?.length ?? 0
            caption: ""
            ink: card.ink
        }

        Column {
            anchors.left: card.e.folder ? parent.left : badge.right
            anchors.leftMargin: card.e.folder ? Theme.spacingM : Theme.spacingS
            anchors.right: parent.right
            anchors.rightMargin: Theme.spacingS
            y: card.e.folder ? card.height - height - Theme.spacingM : (card.height - height) / 2

            StyledText {
                width: parent.width
                text: card.e.name
                maximumLineCount: 1
                wrapMode: Text.NoWrap
                elide: Text.ElideMiddle
                font.pixelSize: Theme.fontSizeMedium
                font.weight: card.e.folder ? Font.Medium : Font.Normal
                color: Theme.surfaceText
            }

            StyledText {
                width: parent.width
                text: card.state ? card.state.said : card.e.folder ? fs.source.age(card.e.min) : Parse.size(card.e.size)
                elide: Text.ElideRight
                font.pixelSize: Theme.fontSizeSmall
                color: card.busy ? Theme.primary : card.state ? Theme.success : Theme.surfaceVariantText
            }
        }
    }

    // --- "grille": folders as large cards -------------------------------------------------------
    Column {
        id: grid

        readonly property real cell: Math.floor((width - Theme.spacingS * (fs.perRow - 1)) / fs.perRow)

        anchors.fill: parent
        visible: fs.own && fs.look === "grille" && !fs.source.loading
        spacing: Theme.spacingS

        // The last folders something went to
        Row {
            leftPadding: Theme.spacingS
            spacing: Theme.spacingS
            visible: fs.source.path.length === 0 && fs.query === ""
            height: visible ? Theme.buttonHeightS - Theme.spacingS : 0

            StyledText {
                anchors.verticalCenter: parent.verticalCenter
                text: I18n.trFor("shelf", "Recent")
                font.pixelSize: Theme.fontSizeSmall
                font.weight: Font.Medium
                color: Theme.primary
            }

            Repeater {
                model: fs.look === "grille" ? fs.source.recent : []

                Rectangle {
                    required property var modelData

                    anchors.verticalCenter: parent.verticalCenter
                    width: chip.width + Theme.spacingM * 2
                    height: Theme.buttonHeightS - Theme.spacingS
                    radius: height / 2
                    color: Theme.withAlpha(Theme.primary, 0.14)

                    Row {
                        id: chip

                        anchors.centerIn: parent
                        spacing: Theme.spacingXS

                        DIcon {
                            anchors.verticalCenter: parent.verticalCenter
                            name: "history"
                            size: Theme.fontSizeLarge
                            color: Theme.primary
                        }

                        StyledText {
                            anchors.verticalCenter: parent.verticalCenter
                            text: parent.parent.modelData[parent.parent.modelData.length - 1]
                            font.pixelSize: Theme.fontSizeSmall
                            font.weight: Font.Medium
                            color: Theme.primary
                        }
                    }
                }
            }
        }

        Flow {
            width: parent.width
            spacing: Theme.spacingS

            Repeater {
                id: cards

                model: fs.look === "grille" ? fs.here.filter(e => e.folder) : []

                Tile {}
            }
        }

        Flow {
            width: parent.width
            spacing: Theme.spacingS

            Repeater {
                model: fs.look === "grille" ? fs.here.filter(e => !e.folder) : []

                Tile {
                    offset: cards.count
                }
            }
        }
    }

    // --- the file dropped first, waiting for its folder: a docked bar under the body -----------
    // (the face shortens its body by `dock` while it shows)
    readonly property bool docked: fs.carry !== null && !fs.held
    readonly property real dock: Theme.buttonHeightM + Theme.spacingS

    Rectangle {
        id: bar

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.bottom
        anchors.topMargin: Theme.spacingS
        height: Theme.buttonHeightM
        radius: height / 2
        color: Theme.surfaceContainerHigh
        opacity: fs.docked ? 1 : 0
        visible: opacity > 0

        Behavior on opacity {
            Motion.Effect {}
        }

        Rectangle {
            id: badge

            x: Theme.spacingS
            anchors.verticalCenter: parent.verticalCenter
            width: Theme.buttonHeightS
            height: width
            radius: width / 2
            color: Theme.withAlpha(Theme.primary, 0.16)

            DIcon {
                anchors.centerIn: parent
                name: (fs.carry?.names.length ?? 0) > 1 ? "file_copy" : Actions.glyph[fs.carry?.kind ?? "file"] ?? "draft"
                size: Theme.iconSize - 4
                color: Theme.primary
            }
        }

        Column {
            anchors.left: badge.right
            anchors.leftMargin: Theme.spacingS
            anchors.right: put.left
            anchors.rightMargin: Theme.spacingS
            anchors.verticalCenter: parent.verticalCenter

            StyledText {
                width: parent.width
                text: (fs.carry?.names.length ?? 0) > 1 ? I18n.trFor("shelf", "%1 files").arg(fs.carry.names.length) : fs.carry?.names[0] ?? ""
                elide: Text.ElideMiddle
                font.pixelSize: Theme.fontSizeMedium
                font.weight: Font.Medium
                color: Theme.surfaceText
            }

            StyledText {
                width: parent.width
                elide: Text.ElideRight
                text: fs.source.offline ? I18n.trFor("shelf", "Offline · it leaves once Proton answers") : I18n.trFor("shelf", "to %1").arg(fs.goal.length > 0 ? (fs.source.names.proton ?? "") + " › " + fs.goal.join(" › ") : fs.source.names.proton ?? "")
                font.pixelSize: Theme.fontSizeSmall
                color: fs.source.offline ? Theme.warning : Theme.surfaceVariantText
            }
        }

        DButton {
            id: put

            anchors.right: parent.right
            anchors.rightMargin: Theme.spacingS
            anchors.verticalCenter: parent.verticalCenter
            iconName: fs.source.offline ? "schedule_send" : "cloud_upload"
            text: fs.source.offline ? I18n.trFor("shelf", "Send later") : I18n.trFor("shelf", "Put here")
            onClicked: fs.source.put(fs.goal)
        }
    }
}
