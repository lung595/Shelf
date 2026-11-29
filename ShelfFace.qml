import QtQuick
import QtQuick.Shapes
import Quickshell.Widgets
import qs.Common
import qs.DCommon.Widgets
import "Actions.js" as Actions

// What the Island shows in its clipboard slot: two tabs, a list on the left and
// the preview of the current row on the right. The current row and the preview
// are drawn as one surface, in the item's own colour: the row flows into the pane.
// While something is dragged over the Island, a row of tiles offers that kind's
// actions; anywhere else is a plain drop on the shelf.
// It follows the contract of the face it replaces (ClipboardExpanded.qml).
FocusScope {
    id: root

    required property var daemon
    readonly property var controller: {
        for (let p = parent; p; p = p.parent)
            if (p.clipboardExpandedComponent !== undefined)
                return p.controller;
        return null;
    }
    readonly property bool onShelf: daemon.tab === "shelf"
    readonly property var items: onShelf ? daemon.shelfItems : daemon.clipItems
    readonly property bool dropHot: daemon.dragging
    // A shelf row is being dragged, not something from outside
    readonly property bool leaving: daemon.grabbed !== null
    readonly property int rowHeight: Theme.listItemHeight
    // Space widens the pane over the list
    property bool previewing: false
    // The search field stays folded into its icon until it is asked for or typed in
    property bool wantSearch: false
    readonly property bool searching: wantSearch || search.text !== ""
    // Where the drag is, in this item's coordinates
    property point dragPos: Qt.point(-1, -1)

    // The row the pane describes, read through its delegate so every change shows
    readonly property var it: list.currentItem?.entry ?? null
    readonly property string kind: it?.kind ?? ""
    readonly property bool busy: (it?.op ?? "") !== ""
    readonly property color accent: accentOf(it)
    readonly property real bend: Math.min(rowHeight / 2, Theme.cornerRadiusL)
    // Weight of the pane's figures: they swell in when another row is shown
    property real heft: 700

    // M3 Expressive motion from DMS's tokens: one for what moves or changes shape
    // (it overshoots a little), one for colour and opacity. Both follow the
    // animation speed set in DMS.
    component Spatial: NumberAnimation {
        duration: Theme.expressiveDurations.expressiveDefaultSpatial
        easing.type: Easing.BezierSpline
        easing.bezierCurve: Theme.expressiveCurves.expressiveDefaultSpatial
    }
    component Effect: NumberAnimation {
        duration: Theme.expressiveDurations.expressiveEffects
        easing.type: Easing.BezierSpline
        easing.bezierCurve: Theme.expressiveCurves.expressiveEffects
    }
    component Tint: ColorAnimation {
        duration: Theme.expressiveDurations.expressiveSlowEffects
    }

    clip: true

    function focusFace() {
        search.forceActiveFocus();
        return true;
    }

    // An item's own colour: the copied colour, a dropped picture's dominant colour, or
    // its kind's hue, brought to one lightness so text and icons read on the surface.
    // Kinds without a hue take the theme's.
    function accentOf(entry) {
        if (!entry)
            return Theme.primary;
        if (entry.tint)
            return entry.tint;
        const raw = entry.hue || Actions.hue[entry.kind] || "";
        const own = raw === "" ? null : Qt.tint(raw, "transparent");
        if (!own || own.hslSaturation < 0.08)
            return entry.kind === "secret" || entry.kind === "otp" ? Theme.tertiary : onShelf ? Theme.primary : Theme.secondary;
        return Qt.hsla(own.hslHue, Math.max(0.35, Math.min(0.8, own.hslSaturation)), Theme.isLightMode ? 0.38 : 0.8, 1);
    }

    // Mockup only: makes that row the current one, as resting the pointer on it does
    function show(index) {
        list.currentIndex = index;
    }

    // Called by the daemon's DropArea, the only drop target of the Island
    function dragAt(x, y) {
        dragPos = Qt.point(x, y);
    }

    // What a drop would do now: null for a plain drop, else the tile or the choice under the pointer
    function target() {
        const open = tiles.base[tiles.spread];
        if (open && tiles.hotChoice >= 0)
            return {
                "action": open,
                "choice": open.choices[tiles.hotChoice]
            };
        const tile = tiles.base[tiles.hot];
        return tile ? {
            "action": tile,
            "choice": tile.choices[0] ?? ""
        } : null;
    }

    // A dropped thing flies from the pointer to the top of the list, where its row appears
    function land() {
        const to = body.mapToItem(root, Theme.spacingS, (rowHeight - flyer.height) / 2);
        flyX.from = dragPos.x - flyer.width / 2;
        flyX.to = to.x;
        flyY.from = dragPos.y - flyer.height / 2;
        flyY.to = to.y;
        fly.restart();
    }

    // The current row (0..p wide, y0..y1) and the pane (p..w wide, full height) as one
    // outline. Where they meet, the two inner corners curve the other way.
    function outline(w, h, p, y0, y1, r) {
        const arc = (rad, sweep, x, y) => rad < 0.5 ? `L ${x} ${y} ` : `A ${rad} ${rad} 0 0 ${sweep} ${x} ${y} `;
        if (p < r * 2)
            return `M ${r} 0 L ${w - r} 0 ` + arc(r, 1, w, r) + `L ${w} ${h - r} ` + arc(r, 1, w - r, h) + `L ${r} ${h} ` + arc(r, 1, 0, h - r) + `L 0 ${r} ` + arc(r, 1, r, 0) + "Z";
        const a = Math.min(r, y0 / 2);
        const b = Math.min(r, (h - y1) / 2);
        return `M ${p + a} 0 L ${w - r} 0 ` + arc(r, 1, w, r) + `L ${w} ${h - r} ` + arc(r, 1, w - r, h) + `L ${p + b} ${h} ` + arc(b, 1, p, h - b) + `L ${p} ${y1 + b} ` + arc(b, 0, p - b, y1) + `L ${r} ${y1} ` + arc(r, 1, 0, y1 - r) + `L 0 ${y0 + r} ` + arc(r, 1, r, y0) + `L ${p - a} ${y0} ` + arc(a, 0, p, y0 - a) + `L ${p} ${a} ` + arc(a, 1, p + a, 0) + "Z";
    }

    // The search field keeps the keyboard; it hands every key here first
    function key(event) {
        const k = event.key;
        event.accepted = true;
        if (k === Qt.Key_Down)
            list.incrementCurrentIndex();
        else if (k === Qt.Key_Up)
            list.decrementCurrentIndex();
        else if (k === Qt.Key_Return || k === Qt.Key_Enter)
            list.count > 0 && root.daemon.paste(root.items, list.currentIndex);
        else if (k === Qt.Key_Tab || k === Qt.Key_Backtab)
            root.daemon.tab = root.onShelf ? "clipboard" : "shelf";
        else if (k === Qt.Key_Escape && root.previewing)
            root.previewing = false;
        else if (k === Qt.Key_Escape && root.wantSearch && search.text === "")
            root.wantSearch = false;
        else if (k === Qt.Key_Escape)
            root.controller?.requestCollapse();
        else if (k === Qt.Key_Space && (root.previewing || search.text === ""))
            root.previewing = !root.previewing && list.count > 0;
        else
            event.accepted = false;
    }

    onOnShelfChanged: previewing = false
    onDropHotChanged: {
        if (dropHot)
            return;
        dragPos = Qt.point(-1, -1);
        tiles.spread = -1;
    }
    onControllerChanged: controller?.markVisualsReady("clipboard")
    Component.onCompleted: daemon.face = root
    Component.onDestruction: {
        if (daemon.face === root)
            daemon.face = null;
        controller?.setVisualsReady("clipboard", false);
    }

    Keys.onPressed: event => root.key(event)

    Item {
        id: keys

        Keys.onPressed: event => root.key(event)
    }

    Component {
        id: spatial

        Spatial {}
    }

    Connections {
        target: root.controller

        function onSessionStarted(activityId) {
            if (activityId !== "clipboard")
                return;
            root.previewing = false;
            root.wantSearch = false;
            search.text = "";
            list.currentIndex = 0;
            Qt.callLater(root.focusFace);
        }
    }

    // A row becomes the current one when the pointer rests on it, not when it passes over
    Timer {
        id: dwell

        property int at: -1

        interval: 120
        onTriggered: list.currentIndex = at
    }

    // One line: the two tabs as a button group, then search and "add a file"
    Item {
        id: head

        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.margins: Theme.spacingM
        height: Theme.buttonHeightS

        DButtonGroup {
            id: pill

            anchors.verticalCenter: parent.verticalCenter
            checkEnabled: false
            arrowKeysSelect: false
            model: [
                {
                    "text": "Shelf",
                    "icon": "inventory_2"
                },
                {
                    "text": "Clipboard",
                    "icon": "content_paste"
                }
            ]
            onSelectionChanged: (index, selected) => {
                if (selected)
                    root.daemon.tab = index === 0 ? "shelf" : "clipboard";
            }

            Binding on currentIndex {
                value: root.onShelf ? 0 : 1
            }
        }

        Row {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            spacing: Theme.spacingXS

            DSearchField {
                id: search

                anchors.verticalCenter: parent.verticalCenter
                width: root.searching ? head.width - pill.width - Theme.buttonHeightS * 2 - Theme.spacingL : 0
                fieldHeight: head.height
                opacity: root.searching ? 1 : 0
                clip: true
                focus: true
                keyForwardTargets: [keys]
                placeholderText: root.onShelf ? "Chercher sur le shelf" : "Chercher dans le clipboard"

                Behavior on width {
                    Spatial {}
                }
            }

            DActionButton {
                anchors.verticalCenter: parent.verticalCenter
                visible: !root.searching
                buttonSize: Theme.buttonHeightS
                iconSize: Theme.iconSize
                iconName: "search"
                iconColor: Theme.surfaceVariantText
                tooltipText: "Chercher (ou tape directement)"
                onClicked: {
                    root.wantSearch = true;
                    root.focusFace();
                }
            }

            DActionButton {
                anchors.verticalCenter: parent.verticalCenter
                buttonSize: Theme.buttonHeightS
                iconSize: Theme.iconSize
                iconName: "add"
                iconColor: Theme.surfaceVariantText
                tooltipText: "Ajouter un fichier au shelf"
                onClicked: root.daemon.browse()
            }
        }
    }

    // Only while something is dragged: the three handiest actions of its kind, then the
    // cloud. Resting on a tile that has choices opens them as a second row under it.
    // After a drop on a tile, that action runs here, in one wide tile.
    Item {
        id: tiles

        readonly property var base: Actions.tiles(root.daemon.dragKind)
        // The tile whose choices are open, or -1
        property int spread: -1
        readonly property var choices: base[spread]?.choices ?? []
        readonly property point at: mapFromItem(root, root.dragPos.x, root.dragPos.y)
        // The tile, then the choice, under the dragged pointer; -1 for none
        property int hot: -1
        property int hotChoice: -1
        readonly property bool aimed: hot >= 0 || hotChoice >= 0
        readonly property bool offering: root.dropHot && base.length > 0
        readonly property bool running: root.daemon.acted !== null && !offering

        // Judged together on each move: going down from a tile into its choices
        // leaves the tile and enters a choice in the same step.
        function aim() {
            const tile = cell(strip, base.length);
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

        function cell(band, count) {
            if (!offering || count === 0 || band.height < 20 || at.x < 0 || at.x >= width || at.y < band.y || at.y >= band.y + band.height)
                return -1;
            return Math.min(count - 1, Math.floor(at.x / (width / count)));
        }

        anchors.top: head.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.margins: Theme.spacingM
        anchors.topMargin: height > 0 ? Theme.spacingS : 0
        height: running ? live.height : offering ? strip.height + more.height : 0
        visible: height > 0
        clip: true

        onBaseChanged: spread = -1
        onAtChanged: aim()

        Behavior on height {
            Spatial {}
        }

        Timer {
            id: hold

            interval: 550
            onTriggered: {
                if (tiles.hot >= 0 && tiles.base[tiles.hot].choices.length > 1)
                    tiles.spread = tiles.hot;
            }
        }

        Row {
            id: strip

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
                    readonly property bool lit: index === tiles.hot || index === tiles.spread
                    readonly property color ink: lit ? Theme.primaryText : Theme.surfaceText
                    // The lit tile takes a little room from the others, as M3 button groups do
                    readonly property real share: (tiles.width - strip.spacing * (tiles.base.length - 1)) / tiles.base.length
                    readonly property bool anyLit: tiles.hot >= 0 || tiles.spread >= 0

                    width: !anyLit ? share : lit ? share + Theme.spacingL : share - Theme.spacingL / Math.max(1, tiles.base.length - 1)
                    height: strip.height
                    radius: lit ? Math.min(height / 2, Theme.cornerRadiusFull) : Theme.cornerRadiusM
                    color: lit ? Theme.primary : Theme.surfaceContainerHighest

                    Behavior on width {
                        Spatial {}
                    }
                    Behavior on radius {
                        Spatial {}
                    }
                    Behavior on color {
                        Tint {}
                    }

                    Row {
                        anchors.centerIn: parent
                        spacing: Theme.spacingS

                        // The aimed tile's icon comes alive: it grows and sways
                        DIcon {
                            anchors.verticalCenter: parent.verticalCenter
                            name: tile.modelData.icon
                            size: Theme.iconSize
                            filled: tile.lit
                            color: tile.lit ? Theme.primaryText : Theme.primary
                            scale: tile.lit ? 1.2 : 1

                            Behavior on scale {
                                Spatial {}
                            }
                            SequentialAnimation on rotation {
                                running: tile.lit && Theme.currentAnimationBaseDuration > 0
                                alwaysRunToEnd: true
                                loops: Animation.Infinite

                                NumberAnimation {
                                    to: -10
                                    duration: 220
                                    easing.type: Easing.InOutSine
                                }
                                NumberAnimation {
                                    to: 10
                                    duration: 440
                                    easing.type: Easing.InOutSine
                                }
                                NumberAnimation {
                                    to: 0
                                    duration: 220
                                    easing.type: Easing.InOutSine
                                }
                            }
                        }

                        Column {
                            anchors.verticalCenter: parent.verticalCenter

                            StyledText {
                                text: tile.modelData.label
                                font.pixelSize: Theme.fontSizeMedium
                                font.weight: Font.Medium
                                color: tile.ink
                            }

                            // What a drop here does right away; a chevron says there are other choices
                            Row {
                                visible: tile.modelData.choices.length > 0
                                spacing: 2

                                StyledText {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: tile.modelData.choices[0] ?? ""
                                    font.pixelSize: Theme.fontSizeSmall
                                    color: tile.ink
                                    opacity: 0.8
                                }

                                DIcon {
                                    anchors.verticalCenter: parent.verticalCenter
                                    name: "keyboard_arrow_down"
                                    size: Theme.fontSizeMedium
                                    color: tile.ink
                                    opacity: 0.8
                                }
                            }
                        }
                    }
                }
            }
        }

        // The open tile's choices, added under the tiles: one more row to aim at
        Row {
            id: more

            anchors.top: strip.bottom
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
                    readonly property bool lit: index === tiles.hotChoice
                    readonly property color ink: lit ? Theme.primaryText : Theme.surfaceText

                    width: (tiles.width - more.spacing * (tiles.choices.length - 1)) / tiles.choices.length
                    height: Theme.buttonHeightS
                    radius: lit ? Math.min(height / 2, Theme.cornerRadiusFull) : Theme.cornerRadiusS
                    color: lit ? Theme.primary : Theme.withAlpha(Theme.primary, 0.14)

                    Behavior on radius {
                        Spatial {}
                    }
                    Behavior on color {
                        Tint {}
                    }

                    Row {
                        anchors.centerIn: parent
                        spacing: Theme.spacingXS

                        // The choice a quick drop on the tile applies
                        DIcon {
                            anchors.verticalCenter: parent.verticalCenter
                            visible: choice.index === 0
                            name: "check"
                            size: Theme.fontSizeLarge
                            color: choice.ink
                        }

                        StyledText {
                            anchors.verticalCenter: parent.verticalCenter
                            text: choice.modelData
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

            readonly property bool over: root.daemon.actedDone !== ""
            readonly property color tone: !over ? Theme.primary : root.daemon.actedOk ? Theme.success : Theme.error
            // Progress arrives in steps; this glides between them
            property real shown: over ? 1 : root.daemon.actedProgress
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
                NumberAnimation {
                    duration: 160
                }
            }
            Behavior on slosh {
                Effect {}
            }

            FrameAnimation {
                running: live.visible && live.slosh > 0 && Theme.currentAnimationBaseDuration > 0
                onTriggered: live.phase = (live.phase + frameTime * 6) % (Math.PI * 2)
            }

            // A small breath when the result lands
            Spatial {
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
                        Tint {}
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

                    NumberAnimation on sweep {
                        from: 0
                        to: 1
                        duration: 1800
                        loops: Animation.Infinite
                        running: live.visible && live.slosh > 0 && Theme.currentAnimationBaseDuration > 0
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
                    name: !live.over ? root.daemon.acted?.icon ?? "" : root.daemon.actedOk ? "check_circle" : "error"
                    filled: live.over
                    size: Theme.fontSizeLarge
                    color: live.tone
                    scale: live.over ? 1.25 : 1

                    Behavior on scale {
                        Spatial {}
                    }
                }

                StyledText {
                    anchors.verticalCenter: parent.verticalCenter
                    text: live.over ? root.daemon.actedDone : (root.daemon.acted?.label ?? "") + "  " + Math.round(live.shown * 100) + " %"
                    font.pixelSize: Theme.fontSizeSmall
                    font.weight: Font.Medium
                    color: Theme.surfaceText
                }
            }
        }
    }

    Item {
        id: body

        // Where the list ends and the pane starts; the pane takes it all while previewing
        readonly property real split: Math.round(width * 0.44)
        property real edge: root.previewing ? 0 : split
        // Top of the current row, as far as it shows
        property real tab: list.currentItem ? Math.max(0, Math.min(height - root.rowHeight, list.currentItem.y - list.contentY)) : 0

        anchors.top: tiles.bottom
        anchors.bottom: hint.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.margins: Theme.spacingM
        anchors.topMargin: Theme.spacingS
        anchors.bottomMargin: Theme.spacingS

        Behavior on edge {
            Spatial {}
        }
        Behavior on tab {
            Spatial {}
        }

        // The shared surface, in the colour of what it shows
        Shape {
            anchors.fill: parent
            visible: root.it !== null
            preferredRendererType: Shape.CurveRenderer

            ShapePath {
                fillColor: Theme.withAlpha(root.accent, 0.1)
                strokeColor: "transparent"

                Behavior on fillColor {
                    Tint {}
                }

                PathSvg {
                    path: root.outline(body.width, body.height, body.edge, body.tab, body.tab + root.rowHeight, root.bend)
                }
            }
        }

        DListView {
            id: list

            anchors.top: parent.top
            anchors.bottom: parent.bottom
            anchors.left: parent.left
            width: body.split
            opacity: root.previewing ? 0 : 1
            enabled: !root.previewing
            clip: true
            model: root.items
            delegate: row

            Behavior on opacity {
                Effect {}
            }
            add: Transition {
                Effect {
                    property: "opacity"
                    from: 0
                    to: 1
                }
                Spatial {
                    property: "scale"
                    from: 0.8
                    to: 1
                }
            }
            remove: Transition {
                Effect {
                    properties: "opacity,scale"
                    to: 0
                }
            }
            displaced: Transition {
                Spatial {
                    properties: "y"
                }
            }
            onCurrentIndexChanged: {
                pop.restart();
                swell.restart();
            }
        }

        Item {
            id: pane

            anchors.fill: parent
            anchors.leftMargin: body.edge
            visible: root.it !== null
            clip: true

            // Keeps clicks away from the list while the pane covers it
            MouseArea {
                anchors.fill: parent
            }

            Row {
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.leftMargin: root.previewing ? Theme.spacingS : Theme.spacingM
                height: root.rowHeight
                spacing: Theme.spacingS

                DActionButton {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: root.previewing
                    buttonSize: Theme.buttonHeightS
                    iconSize: Theme.iconSize
                    iconName: "arrow_back"
                    iconColor: Theme.surfaceText
                    tooltipText: "Revenir à la liste"
                    onClicked: root.previewing = false
                }

                StyledText {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: root.previewing
                    width: Math.min(implicitWidth, pane.width - actions.width - mark.width - Theme.buttonHeightS * 2)
                    text: !root.it ? "" : root.it.title || root.it.sub
                    elide: Text.ElideMiddle
                    font.pixelSize: Theme.fontSizeLarge
                    font.weight: Font.Medium
                    color: Theme.surfaceText
                }

                // The one word about this item: its format, or what to watch out for
                Rectangle {
                    id: mark

                    readonly property var said: Actions.badge[root.kind] ?? ["", ""]
                    readonly property color tone: said[1] === "error" ? Theme.error : said[1] === "warning" ? Theme.warning : said[1] === "success" ? Theme.success : root.accent

                    anchors.verticalCenter: parent.verticalCenter
                    visible: said[0] !== ""
                    width: word.implicitWidth + Theme.spacingM * 2
                    height: word.implicitHeight + Theme.spacingXS * 2
                    radius: Math.min(height / 2, Theme.cornerRadiusFull)
                    color: Theme.withAlpha(tone, 0.18)

                    StyledText {
                        id: word

                        anchors.centerIn: parent
                        text: mark.said[0]
                        font.pixelSize: Theme.fontSizeSmall
                        font.weight: Font.Medium
                        color: mark.tone
                    }
                }
            }

            // The actions of this kind of item, always at the same place
            Row {
                id: actions

                anchors.top: parent.top
                anchors.right: parent.right
                anchors.rightMargin: Theme.spacingS
                height: root.rowHeight

                Repeater {
                    model: Actions.actions(root.kind)

                    DActionButton {
                        required property var modelData

                        anchors.verticalCenter: parent.verticalCenter
                        buttonSize: Theme.buttonHeightS - Theme.spacingXS
                        iconSize: Theme.iconSize - 4
                        iconName: modelData.icon
                        iconColor: Theme.surfaceText
                        tooltipText: modelData.label
                        enabled: !root.busy
                        onClicked: root.daemon.run(root.items, list.currentIndex, modelData, modelData.choices[0] ?? "")
                        onPressedChanged: {
                            if (modelData.icon === "visibility")
                                root.items.setProperty(list.currentIndex, "revealed", pressed);
                        }
                    }
                }

                DActionButton {
                    anchors.verticalCenter: parent.verticalCenter
                    buttonSize: Theme.buttonHeightS - Theme.spacingXS
                    iconSize: Theme.iconSize - 4
                    iconName: "more_vert"
                    iconColor: Theme.surfaceVariantText
                    tooltipText: "Plus d'actions"
                }
            }

            Preview {
                id: hero

                anchors.top: actions.bottom
                anchors.bottom: foot.top
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.margins: Theme.spacingM
                anchors.topMargin: 0
                it: root.it
                accent: root.accent
                spatial: spatial

                Spatial {
                    id: pop

                    target: hero
                    property: "scale"
                    from: 0.94
                    to: 1
                }
                Spatial {
                    id: swell

                    target: root
                    property: "heft"
                    from: 300
                    to: 700
                }
            }

            // Figures first, the Depot way: a large value, a small word under it
            Column {
                id: foot

                anchors.bottom: parent.bottom
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.margins: Theme.spacingM
                spacing: Theme.spacingS
                // The landing label takes this place while something is dragged
                opacity: root.dropHot ? 0 : 1

                Row {
                    spacing: Theme.spacingL

                    component Figure: Column {
                        property string value
                        property string caption
                        property color ink: Theme.surfaceText

                        StyledText {
                            text: parent.value
                            font.pixelSize: Theme.fontSizeXLarge
                            font.variableAxes: ({
                                    "wght": root.heft
                                })
                            font.weight: Font.Bold
                            color: parent.ink
                        }

                        StyledText {
                            text: parent.caption
                            font.pixelSize: Theme.fontSizeSmall
                            color: Theme.surfaceVariantText
                        }
                    }

                    Figure {
                        visible: (root.it?.ttl ?? 0) > 0
                        value: Actions.countdown(root.it?.left ?? 0)
                        caption: "avant effacement"
                        ink: (root.it?.left ?? 1) / Math.max(1, root.it?.ttl ?? 1) < 0.2 ? Theme.error : root.accent
                    }

                    Repeater {
                        model: Actions.stats[root.kind] ?? []

                        Figure {
                            required property var modelData
                            required property int index

                            value: modelData[0]
                            caption: modelData[1]
                            ink: index === 0 ? root.accent : Theme.surfaceText
                        }
                    }
                }

                // A running action: what it does, how far, and a thin wavy bar
                Column {
                    width: parent.width
                    visible: root.busy
                    spacing: Theme.spacingXS

                    StyledText {
                        text: (root.it?.op ?? "") + "  ·  " + Math.round((root.it?.progress ?? 0) * 100) + " %"
                        font.pixelSize: Theme.fontSizeSmall
                        color: Theme.surfaceVariantText
                    }

                    M3WaveProgress {
                        width: parent.width
                        height: Theme.spacingM
                        value: root.it?.progress ?? 0
                        isPlaying: root.busy
                        fillColor: root.accent
                        playheadColor: root.accent
                    }
                }

                StyledText {
                    width: parent.width
                    visible: !root.busy && text !== ""
                    elide: Text.ElideRight
                    font.pixelSize: Theme.fontSizeSmall
                    font.weight: Font.Medium
                    text: root.it?.done ?? ""
                    color: root.it?.ok ?? true ? Theme.success : Theme.error
                }
            }
        }

        // Says where a drag lands when it is not on a tile. Light on purpose.
        Item {
            id: land

            // Over a tile the drop goes to that tile: the plain landing steps back
            readonly property bool here: !tiles.aimed

            anchors.fill: parent
            opacity: root.dropHot ? 1 : 0
            visible: opacity > 0

            Behavior on opacity {
                Effect {}
            }

            Shape {
                anchors.fill: parent
                visible: !root.leaving
                opacity: land.here ? 1 : 0.3
                preferredRendererType: Shape.CurveRenderer

                ShapePath {
                    strokeColor: Theme.withAlpha(Theme.primary, 0.7)
                    strokeWidth: 1.5
                    strokeStyle: ShapePath.DashLine
                    dashPattern: [4, 3]
                    fillColor: Theme.withAlpha(Theme.primary, 0.05)

                    PathRectangle {
                        x: 1
                        y: 1
                        width: body.width - 2
                        height: body.height - 2
                        radius: root.bend
                    }
                }
            }

            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: Theme.spacingM
                width: landing.width + Theme.spacingM * 2
                height: Theme.buttonHeightS - Theme.spacingS
                radius: Math.min(height / 2, Theme.cornerRadiusFull)
                color: Theme.primary
                opacity: land.here ? 1 : 0

                Behavior on opacity {
                    Effect {}
                }

                Row {
                    id: landing

                    anchors.centerIn: parent
                    spacing: Theme.spacingXS

                    DIcon {
                        anchors.verticalCenter: parent.verticalCenter
                        name: root.leaving ? "north_east" : "south"
                        size: Theme.fontSizeLarge
                        color: Theme.primaryText
                    }

                    StyledText {
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.leaving ? "Sors de l'Island pour déposer ailleurs" : "Lâche ici pour déposer"
                        font.pixelSize: Theme.fontSizeSmall
                        font.weight: Font.Medium
                        color: Theme.primaryText
                    }
                }
            }
        }
    }

    // The keys that matter, shown as keys
    Row {
        id: hint

        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.margins: Theme.spacingM
        anchors.bottomMargin: Theme.spacingS
        spacing: Theme.spacingM

        Repeater {
            model: root.previewing ? [["Espace", "revenir"], ["↑↓", "suivant"], ["↵", "coller"]] : [["Espace", "agrandir"], ["↵", "coller"], ["Tab", "onglet"]]

            Row {
                required property var modelData

                spacing: Theme.spacingXS

                DKeycap {
                    anchors.verticalCenter: parent.verticalCenter
                    text: parent.modelData[0]
                }

                StyledText {
                    anchors.verticalCenter: parent.verticalCenter
                    text: parent.modelData[1]
                    font.pixelSize: Theme.fontSizeSmall
                    color: Theme.surfaceVariantText
                }
            }
        }
    }

    // What flies from the pointer to the list when something is dropped
    Rectangle {
        id: flyer

        width: Theme.buttonHeightS
        height: width
        radius: Theme.cornerRadiusM
        color: Theme.primary
        opacity: 0

        DIcon {
            anchors.centerIn: parent
            name: Actions.glyph[root.daemon.dragKind] ?? "draft"
            size: Theme.iconSize - 4
            color: Theme.primaryText
        }

        ParallelAnimation {
            id: fly

            Spatial {
                id: flyX

                target: flyer
                property: "x"
            }
            Spatial {
                id: flyY

                target: flyer
                property: "y"
            }
            SequentialAnimation {
                PropertyAction {
                    target: flyer
                    property: "opacity"
                    value: 1
                }
                PauseAnimation {
                    duration: Theme.expressiveDurations.expressiveDefaultSpatial * 0.6
                }
                Effect {
                    target: flyer
                    property: "opacity"
                    to: 0
                }
            }
        }
    }

    Component {
        id: row

        Item {
            id: line

            // Named here: nested views have a "model" and an "index" of their own
            readonly property var entry: model
            readonly property int at: index
            readonly property bool shown: search.text === "" || model.title.toLowerCase().includes(search.text.toLowerCase())
            readonly property bool secret: model.kind === "secret" || model.kind === "otp"
            readonly property bool busy: model.op !== ""
            readonly property color accent: root.accentOf(model)
            // The row's picture, grabbed on press; kept so its url still loads when the drag starts
            property var shot: null

            width: ListView.view.width
            height: shown ? root.rowHeight : 0
            visible: shown

            // The current row has no background of its own: the shared surface draws it
            Rectangle {
                anchors.fill: parent
                radius: root.bend
                color: Theme.withAlpha(Theme.surfaceText, hover.hovered && !line.ListView.isCurrentItem ? 0.04 : 0)
            }

            HoverHandler {
                id: hover

                onHoveredChanged: {
                    if (!hovered || line.ListView.isCurrentItem)
                        return;
                    dwell.at = line.at;
                    dwell.restart();
                }
            }

            // A click pastes; a drag takes the row out of the shelf, to a tile or to another app.
            // The daemon carries the drag: this row can be unloaded before the drag ends.
            MouseArea {
                id: press

                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                drag.target: ghost
                onPressed: line.grabToImage(result => line.shot = result)
                onClicked: root.daemon.paste(root.items, line.at)
                drag.onActiveChanged: {
                    if (!press.drag.active)
                        return;
                    // shortcut: a made-up row has no file, so it leaves as its name; real rows carry their file
                    root.daemon.grab(root.items, line.at, model.url !== "" ? {
                        "text/uri-list": model.url
                    } : {
                        "text/plain": line.secret ? model.plain : model.title
                    }, line.shot?.url ?? "");
                }
            }

            // Moved by the MouseArea only, so the MouseArea sees the drag start
            Item {
                id: ghost
            }

            // Leading visual: a swatch, the dropped picture, or the kind's icon.
            // A secret wears the ring of the time it has left; a running action, a wavy ring.
            DRingGauge {
                id: lead

                anchors.left: parent.left
                anchors.leftMargin: Theme.spacingS
                anchors.verticalCenter: parent.verticalCenter
                width: Theme.buttonHeightS
                height: width
                strokeWidth: 3
                value: model.ttl > 0 ? model.left / model.ttl : -1
                ringColor: value < 0.2 ? Theme.error : line.accent

                ClippingRectangle {
                    anchors.fill: parent
                    radius: model.kind === "color" || model.ttl > 0 || line.busy ? width / 2 : Theme.cornerRadiusM
                    color: model.tint !== "" ? model.tint : Theme.withAlpha(line.accent, 0.16)

                    Behavior on radius {
                        Spatial {}
                    }

                    Image {
                        anchors.fill: parent
                        visible: model.src !== ""
                        source: model.src
                        sourceSize: Qt.size(80, 80)
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                    }

                    DIcon {
                        anchors.centerIn: parent
                        visible: model.tint === "" && model.src === ""
                        name: Actions.glyph[model.kind] ?? "draft"
                        size: Theme.iconSize - 4
                        color: line.accent
                    }
                }
            }

            DCircularWavyProgress {
                anchors.fill: lead
                anchors.margins: -2
                visible: line.busy
                progress: model.progress
                color: line.accent
            }

            Column {
                anchors.left: lead.right
                anchors.leftMargin: Theme.spacingM
                anchors.right: seal.left
                anchors.rightMargin: Theme.spacingXS
                anchors.verticalCenter: parent.verticalCenter
                spacing: 2

                StyledText {
                    width: parent.width
                    text: line.secret && !model.revealed ? Actions.mask(model.plain, model.kind) : line.secret ? model.plain : model.title
                    isMonospace: Actions.mono.includes(model.kind)
                    wrapMode: Text.NoWrap
                    elide: Text.ElideRight
                    font.pixelSize: Theme.fontSizeMedium
                    color: Theme.surfaceText
                }

                StyledText {
                    width: parent.width
                    wrapMode: Text.NoWrap
                    elide: Text.ElideRight
                    font.pixelSize: Theme.fontSizeSmall
                    text: line.busy ? model.op + "  ·  " + Math.round(model.progress * 100) + " %" : model.done !== "" ? model.done : model.ttl > 0 ? "Effacé dans " + Actions.countdown(model.left) : model.sub
                    color: line.busy ? line.accent : model.done === "" ? Theme.surfaceVariantText : model.ok ? Theme.success : Theme.error
                }
            }

            // The check that lands when an action ends, or when the row was dropped elsewhere
            DMaterialShape {
                id: seal

                readonly property bool landed: model.done !== ""

                anchors.right: parent.right
                anchors.rightMargin: Theme.spacingS
                anchors.verticalCenter: parent.verticalCenter
                width: landed ? 24 : 0
                height: 24
                shape: model.ok ? "cookie9" : "burst"
                color: model.ok ? Theme.success : Theme.error
                visible: scale > 0
                scale: landed ? 1 : 0
                rotation: landed ? 0 : -90

                Behavior on scale {
                    Spatial {}
                }
                Behavior on rotation {
                    Spatial {}
                }

                DIcon {
                    anchors.centerIn: parent
                    name: model.ok ? "check" : "close"
                    size: Theme.fontSizeLarge
                    weight: 700
                    color: Theme.surface
                }
            }
        }
    }
}
