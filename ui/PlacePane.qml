import QtQuick
import qs.Common
import qs.DCommon.Widgets
import "../core/Drive.js" as Drive
import "../core/Parse.js" as Parse
import "../core/Places.js" as Rules

// The pane beside the list while a place is browsed (ui/Places.qml), in the shelf pane's own
// frame: one pill and the actions on top (Keep puts the file on the shelf), the preview in the
// middle (a folder shows what it holds before it is entered), then the Depot's figures. When the
// row has something to settle, a card says it in one sentence above the figures, with the one
// button that settles it: a cloud file coming down, a local copy changed (sent back to the drive
// only after a second yes), a file that went, a folder that may not be read, a file too large
// to come down for a mere preview.
Item {
    id: pane

    required property var face
    // The current row's index in the face's list
    required property int current
    readonly property var source: pane.face.daemon.places
    readonly property var it: pane.face.it
    readonly property bool cloud: source.at === "proton"
    readonly property var may: Rules.can({
        "folder": it?.folder === true,
        "missing": it?.missing === true,
        "denied": it?.denied === true,
        "partial": it?.partial === true,
        "cloud": it?.cloud ?? "",
        "busy": (it?.op ?? "") !== "",
        "offline": source.offline
    })
    readonly property real button: Theme.buttonHeightS
    // The one word about this row: where a cloud file is, else its format. What there is to
    // settle is the card's to say, not the pill's.
    readonly property string said: {
        if (!it)
            return "";
        if (it.folder)
            return I18n.trFor("shelf", "Folder");
        if (it.cloud === "online" && pane.card === null)
            return I18n.trFor("shelf", "Online only");
        if (it.cloud === "local" && pane.card === null)
            return I18n.trFor("shelf", "Downloaded");
        const name = it.title.replace(/\.(part|crdownload)$/i, "");
        const dot = name.lastIndexOf(".");
        return dot > 0 ? name.slice(dot + 1).toUpperCase() : "";
    }
    // What the card says and offers, or null: { tone, icon, title, line, yes: [label, icon, deed],
    // no: [label, deed], progress }
    readonly property var card: {
        if (!it)
            return null;
        if (source.ask?.id === it.id)
            return {
                "tone": "warn",
                "icon": "cloud_upload",
                "title": I18n.trFor("shelf", "Replace the online version?"),
                "line": I18n.trFor("shelf", "The file on Proton will be replaced by this computer's copy."),
                "yes": [I18n.trFor("shelf", "Replace"), "cloud_upload", "replace"],
                "no": [I18n.trFor("shelf", "Cancel"), "keep"]
            };
        if (it.missing)
            return {
                "tone": "error",
                "icon": "search_off",
                "title": I18n.trFor("shelf", "Not found"),
                "line": I18n.trFor("shelf", "It was moved or deleted since this list was read."),
                "yes": [I18n.trFor("shelf", "Read again"), "refresh", "refresh"]
            };
        if (it.denied)
            return {
                "tone": "",
                "icon": "lock",
                "title": I18n.trFor("shelf", "No permission"),
                "line": I18n.trFor("shelf", "Your account may not read this folder.")
            };
        if (it.partial)
            return {
                "tone": "",
                "icon": "downloading",
                "title": I18n.trFor("shelf", "Still downloading"),
                "line": I18n.trFor("shelf", "It opens and leaves by drag once it is whole.")
            };
        if (it.op !== "")
            return {
                "tone": "",
                "icon": "cloud_sync",
                "title": pane.face.progressText(it.op, it.progress),
                "line": it.cloud === "online" ? I18n.trFor("shelf", "Then it opens, and leaves with your next drag.") : "",
                "progress": it.progress
            };
        if (it.cloud === "changed")
            return {
                "tone": "warn",
                "icon": "sync_problem",
                "title": I18n.trFor("shelf", "Local copy changed"),
                "line": I18n.trFor("shelf", "Edited here after it was opened. The file on Proton is older."),
                "yes": [I18n.trFor("shelf", "Send back to Proton"), "cloud_upload", "back"]
            };
        if (source.offline && it.cloud === "online" && !it.folder)
            return {
                "tone": "",
                "icon": "cloud_off",
                "title": I18n.trFor("shelf", "Offline"),
                "line": I18n.trFor("shelf", "Not downloaded yet: it opens once Proton answers.")
            };
        // Space on a large file of the drive: its figures stay, nothing comes down
        if (pane.face.previewing && it.cloud === "online" && !it.folder && it.size > Drive.previewMax)
            return {
                "tone": "",
                "icon": "visibility_off",
                "title": I18n.trFor("shelf", "Too large for a preview"),
                "line": I18n.trFor("shelf", "Over %1, a file comes down only to be opened.").arg(Parse.size(Drive.previewMax)),
                "yes": [I18n.trFor("shelf", "Download and open"), "download", "open"]
            };
        return null;
    }
    readonly property color tone: pane.card?.tone === "error" ? Theme.error : pane.card?.tone === "warn" ? Theme.warning : pane.face.accent
    // Space: the preview takes the whole pane, inside a glass margin, between two floating bars
    readonly property bool wide: pane.face.previewing
    readonly property real gap: Theme.spacingL
    // A bar and its thin inset: a picture or a page fits between the bars and scrolls
    // under them; any other preview stays between them
    readonly property real room: Theme.buttonHeightS + Theme.spacingXS
    readonly property real under: pane.stage !== null ? 0 : pane.room
    // The bottom of the header (name, pill, actions): the drop pane opens under it
    readonly property real head: top.y + top.height
    // What the drop pane's cards take under the header: the content's top comes down by it, its
    // bottom stays, as the cards open and close (a picture stops running under the top bar)
    // (never more than the content has: a family taller than the frame scrolls in its place)
    readonly property real push: Math.min(pane.face.dropPane.room, pane.face.dropPane.spare)
    // The content's bottom, which the drop pane never moves: what it may take is above it
    // (as the hero's bottom anchors say: read off the hero, it would follow push)
    readonly property real floor: !pane.wide ? foot.y - (foot.height > 0 ? Theme.spacingM : 0) : pane.card === null ? pane.height - pane.gap - pane.under : foot.y - Theme.spacingS
    // Wide, a picture or a page starts under its stage's top room (Zoomable roomTop), less than
    // the header's height: what more it comes down so it starts under the cards, growing with them
    readonly property real shield: pane.wide && pane.stage !== null ? Math.min(pane.push, Math.max(0, pane.head - pane.gap - pane.stage.roomTop)) : 0
    // A folder's columns first (ui/Columns.qml), as on the shelf; never the pane's stage
    readonly property Item shown: cols.item ?? (editing.item?.visible ? editing.item : peek.shows ? peek : hero)
    readonly property Item stage: wide && !cols.active ? shown?.stage ?? null : null
    readonly property alias columns: cols.item
    // The columns show a folder below the row's, or a file of it: the bar's buttons, which are
    // the row's, stand down, so none of them (Delete least of all) leaves a doubt about its target
    readonly property bool away: cols.item?.away ?? false

    // Ctrl+E: a code file's card turned into its editor, as on the shelf; false when there is none
    function edit() {
        return editing.item?.begin() ?? false;
    }

    function settle(deed) {
        if (deed === "replace" || deed === "keep")
            source.answer(deed === "replace");
        else if (deed === "refresh")
            source.refresh();
        else if (deed === "open")
            pane.face.openRow(pane.current);
        else if (deed === "back")
            source.sendBack(pane.current);
    }

    visible: pane.face.browsing && it !== null && !pane.face.formatting
    clip: true

    Component {
        id: spatial

        Motion.Spatial {}
    }

    // Keeps clicks away from the list while the pane covers it
    MouseArea {
        anchors.fill: parent
    }

    // Built only while wide or fading out: live effects in the list slowed every row change
    Loader {
        anchors.fill: parent
        opacity: pane.wide ? 1 : 0
        visible: opacity > 0
        active: visible
        // Built in the background, not in Space's first frame: it joins the fade where it is
        asynchronous: true
        sourceComponent: Ambient {
            radius: pane.face.bend
            on: true
            accent: pane.face.accent
        }

        Behavior on opacity {
            id: ambientFade

            Motion.Fade {
                out: ambientFade.targetValue === 0
            }
        }
    }

    // The wide preview's top bar: back, the name, the pill and the actions, on glass
    Loader {
        id: glass

        // The glass's ink (Glass.ink), read by the words and icons over it
        readonly property color ink: Theme.surfaceText

        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.margins: pane.gap + Theme.spacingS
        anchors.topMargin: pane.gap + Theme.spacingXS
        height: Theme.buttonHeightS
        // Over the preview, which runs under it: a scrolled page or a zoomed picture never covers it
        z: 2
        opacity: pane.wide ? 1 : 0
        visible: opacity > 0
        active: visible
        // Built in the background, not in Space's first frame: it joins the fade where it is
        asynchronous: true
        sourceComponent: Glass {
            look: pane.shown
        }

        Behavior on opacity {
            id: glassFade

            Motion.Fade {
                out: glassFade.targetValue === 0
            }
        }
    }

    // The middle of what the wide bar leaves free between the name and the buttons: the Shelf pill
    // comes there for a file kept from the columns (ShelfFace.shelfSpot)
    readonly property point barSpot: Qt.point((top.x + top.width + actions.x) / 2, top.y + top.height / 2)

    Row {
        id: top

        // What the name and the pill share beside the buttons
        readonly property real roomy: pane.width - actions.width - Theme.buttonHeightS * 2 - pane.gap * 2 - Theme.spacingL

        z: 2
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.topMargin: pane.wide ? pane.gap + Theme.spacingXS : 0
        anchors.leftMargin: pane.wide ? pane.gap + Theme.spacingS + Theme.spacingXS : Theme.spacingM
        height: pane.wide ? Theme.buttonHeightS : pane.face.rowHeight
        spacing: Theme.spacingS

        DActionButton {
            anchors.verticalCenter: parent.verticalCenter
            visible: pane.face.previewing
            buttonSize: pane.button
            iconSize: Theme.iconSize
            iconName: "arrow_back"
            iconColor: glass.ink
            tooltipText: I18n.trFor("shelf", "Back to the list")
            onClicked: pane.face.narrow()
        }

        StyledText {
            id: title

            anchors.verticalCenter: parent.verticalCenter
            visible: pane.face.previewing
            width: Math.max(0, Math.min(implicitWidth, top.roomy - mark.width))
            text: pane.it?.title ?? ""
            wrapMode: Text.NoWrap
            maximumLineCount: 1
            elide: Text.ElideMiddle
            font.pixelSize: Theme.fontSizeMedium
            font.weight: Theme.fontWeightMedium
            color: glass.ink
        }

        Rectangle {
            id: mark

            readonly property color ink: pane.may.dim ? Theme.surfaceVariantText : pane.face.accent
            readonly property real natural: word.implicitWidth + Theme.spacingM * 2

            anchors.verticalCenter: parent.verticalCenter
            visible: pane.said !== ""
            // Wide, the name comes first: the pill takes what it leaves, never under a third
            width: pane.wide ? Math.min(natural, Math.max(top.roomy - title.implicitWidth, top.roomy * 0.3)) : natural
            height: word.implicitHeight + Theme.spacingXS * 2
            radius: Math.min(height / 2, Theme.cornerRadiusFull)
            // On the dark glass of the wide preview: a light pill whatever the theme's accent
            color: pane.wide ? Theme.withAlpha(glass.ink, 0.16) : Theme.withAlpha(ink, 0.18)

            StyledText {
                id: word

                anchors.centerIn: parent
                width: Math.min(implicitWidth, mark.width - Theme.spacingM * 2)
                elide: Text.ElideRight
                wrapMode: Text.NoWrap
                maximumLineCount: 1
                text: pane.said
                font.pixelSize: Theme.fontSizeSmall
                font.weight: Theme.fontWeightMedium
                color: pane.wide ? glass.ink : mark.ink
            }
        }
    }

    // Always at the same place: Keep, copy, open, delete; on Proton, the file's page on the web (rclone
    // makes no public link there). A folder only opens.
    Row {
        id: actions

        readonly property var deeds: [{
                "icon": "inventory_2",
                "label": I18n.trFor("shelf", "Keep on the shelf (Ctrl+S)"),
                "on": !!pane.it && !pane.it.folder,
                "can": pane.may.keep,
                "run": () => pane.face.keepRows([pane.current])
            }, {
                "icon": "content_copy",
                "label": I18n.trFor("shelf", "Copy the file (Ctrl+C)"),
                "on": !!pane.it && !pane.it.folder,
                "can": pane.may.keep,
                "run": () => pane.source.copy(pane.current)
            }, {
                "icon": pane.it?.folder ? "folder_open" : pane.may.fetch ? "download" : "open_in_new",
                "label": pane.it?.folder ? I18n.trFor("shelf", "Open the folder (Enter)") : pane.may.fetch ? I18n.trFor("shelf", "Download and open (Enter)") : I18n.trFor("shelf", "Open (Enter)"),
                "on": true,
                "can": pane.may.open,
                "run": () => pane.face.openRow(pane.current)
            }, {
                "icon": "captive_portal",
                "label": I18n.trFor("shelf", "Open drive.proton.me"),
                "on": pane.cloud,
                "can": !pane.source.offline,
                "run": () => pane.source.web()
            }, {
                // Last, away from the others; in the error colour under the pointer
                "icon": "delete",
                "label": pane.cloud ? I18n.trFor("shelf", "Delete from the drive (Del)") : I18n.trFor("shelf", "Move to the Trash (Del)"),
                "on": !!pane.it && pane.source.changing,
                "can": pane.source.changeable(pane.it),
                "run": () => pane.source.remove(pane.current),
                "danger": true
            }].filter(d => d.on)

        // How many buttons fit; from the pill's own width, never its shown one (that one follows this)
        readonly property int fit: Math.max(1, Math.floor((pane.width - (mark.visible ? mark.natural : 0) - Theme.spacingM * 2 - Theme.spacingS - (pane.wide ? pane.button + Math.min(title.implicitWidth, pane.button * 3) + Theme.spacingS * 2 + (pane.gap + Theme.spacingS) * 2 : 0)) / pane.button))

        z: 2
        enabled: !pane.away
        opacity: pane.away ? 0.38 : 1
        anchors.top: parent.top
        anchors.right: parent.right
        anchors.topMargin: pane.wide ? pane.gap + Theme.spacingXS : 0
        anchors.rightMargin: pane.wide ? pane.gap + Theme.spacingS + Theme.spacingXS : Theme.spacingS

        Behavior on opacity {
            enabled: pane.face.moving

            Motion.Effect {}
        }
        height: pane.wide ? Theme.buttonHeightS : pane.face.rowHeight

        Repeater {
            // Those that do not fit beside the pill (and, wide, the back button and a little of the
            // name) wait: the keys still do them. The last, delete, always stays.
            model: actions.deeds.length <= actions.fit ? actions.deeds : actions.deeds.slice(0, actions.fit - 1).concat(actions.deeds.slice(-1))

            DActionButton {
                required property var modelData

                anchors.verticalCenter: parent.verticalCenter
                buttonSize: pane.button
                iconSize: Theme.iconSizeMedium
                iconName: modelData.icon
                readonly property color ink: pane.wide ? glass.ink : Theme.surfaceText

                iconColor: !modelData.can ? Theme.withAlpha(ink, 0.38) : modelData.danger && danger.hovered ? Theme.error : ink
                tooltipText: modelData.label
                enabled: modelData.can
                onClicked: modelData.run()

                HoverHandler {
                    id: danger
                }
            }
        }
    }

    // A picture or a page keeps its bottom where it was while the drop pane takes the content's
    // top (Zoomable.lift)
    Binding {
        target: pane.shown?.stage ?? null
        property: "lift"
        value: pane.push + pane.shield
        when: target !== null
    }

    Preview {
        id: hero

        // Wide, under the bars, but above a card to settle
        anchors.top: pane.wide ? parent.top : top.bottom
        anchors.bottom: pane.wide && pane.card === null ? parent.bottom : foot.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.margins: pane.wide ? pane.gap : Theme.spacingM
        anchors.topMargin: pane.wide ? pane.gap + pane.under + pane.push + pane.shield : pane.push
        // An empty foot (the music card has no figures under it) asks for no gap over it
        anchors.bottomMargin: !pane.wide ? (foot.height > 0 ? Theme.spacingM : 0) : pane.card === null ? pane.gap + pane.under : Theme.spacingS
        opacity: pane.may.dim ? 0.4 : 1
        visible: !peek.shows && !cols.active
        it: pane.it
        accent: pane.face.accent
        moving: pane.face.moving
        spatial: spatial
        // What a folder holds: on the drive, when it is known without asking it; on this
        // computer, read as the shelf's folders and archives are (run/Files.qml)
        listing: pane.it?.folder && pane.cloud ? pane.source.peek(pane.current) : pane.face.listing
        wide: pane.face.previewing

        Behavior on opacity {
            Motion.Effect {}
        }
    }

    // The file's own preview over the plain one, as on the shelf (ui/FilePreview.qml): Markdown,
    // text, a PDF page, an office document; for a file of the drive, once it is downloaded
    FilePreview {
        id: peek

        anchors.fill: hero
        visible: !(editing.item?.visible ?? false) && !cols.active
        place: true
        face: pane.face
        current: pane.current
        editable: editing.item?.can ?? false
        onAsked: at => editing.item?.begin(at)
    }

    // A folder seen wide (Space): its columns, as on the shelf (ui/Columns.qml). A folder of
    // the drive is listed by the places' source; one that may not be read keeps its card
    Loader {
        id: cols

        // Within the bars' own width, a breath away from each: here they float (pane.room)
        anchors.fill: hero
        anchors.leftMargin: Theme.spacingS
        anchors.rightMargin: Theme.spacingS
        anchors.topMargin: Theme.spacingXS
        anchors.bottomMargin: Theme.spacingXS
        active: pane.wide && pane.it?.folder === true && !pane.it.denied && !pane.it.missing && (pane.cloud || (pane.it.path ?? "") !== "")

        sourceComponent: Columns {
            face: pane.face
            cloud: pane.cloud
            root: ({
                    "id": pane.it?.id ?? "",
                    "name": pane.it?.title ?? "",
                    "path": pane.it?.path ?? "",
                    // A folder found by a search names its own path (dest)
                    "where": (pane.it?.dest ?? "") !== "" ? pane.it.dest.split("/") : pane.source.path.concat([pane.it?.title ?? ""])
                })
        }
    }

    // A text or code file of this computer edited in the preview's place, as on the shelf
    // (ui/Editor.qml); Copy is the file's own above (Ctrl+C). Never a file of the drive: what is
    // here is only its downloaded copy, which the drive's own would replace. Built only while a
    // place is browsed: on the shelf the pane's own editor has the row.
    Loader {
        id: editing

        // Inside the Editor, `peek` would be its own property: the pane's is handed through this
        readonly property Item view: peek

        anchors.fill: hero
        active: pane.face.browsing && !pane.cloud

        sourceComponent: Editor {
            visible: shows && !pane.may.dim
            face: pane.face
            peek: editing.view
        }
    }

    Column {
        id: foot

        anchors.bottom: pane.wide ? wideBar.top : parent.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.margins: pane.wide ? pane.gap + Theme.spacingS : Theme.spacingM
        anchors.bottomMargin: pane.wide ? Theme.spacingS : Theme.spacingM
        spacing: Theme.spacingM
        // The landing label takes this place while something is dragged; the drop pane's cards
        // too when they need more than the content has and reach it (narrow, its gap above them
        // is theirs first: the figures stay while the cards end over that gap)
        opacity: pane.face.dropHot || pane.face.dropPane.room > pane.face.dropPane.spare + (pane.wide ? 0 : foot.y - pane.floor) ? 0 : 1

        // What there is to settle about this row, and the one button that does
        Rectangle {
            objectName: "placeCard"
            width: parent.width
            height: said.implicitHeight + Theme.spacingM * 2
            visible: pane.card !== null
            radius: Theme.cornerRadiusL
            color: Theme.withAlpha(pane.tone, 0.12)

            Behavior on color {
                Motion.Tint {}
            }

            Column {
                id: said

                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: Theme.spacingM
                spacing: Theme.spacingXS

                Row {
                    width: parent.width
                    spacing: Theme.spacingS

                    DIcon {
                        id: sign

                        anchors.verticalCenter: parent.verticalCenter
                        name: pane.card?.icon ?? ""
                        size: Theme.iconSizeMedium
                        filled: true
                        color: pane.tone
                    }

                    StyledText {
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - sign.width - parent.spacing
                        text: pane.card?.title ?? ""
                        elide: Text.ElideRight
                        font.pixelSize: Theme.fontSizeMedium
                        font.weight: Theme.fontWeightMedium
                        color: Theme.surfaceText
                    }
                }

                M3WaveProgress {
                    width: parent.width
                    height: Theme.spacingM
                    visible: pane.card?.progress !== undefined
                    value: pane.card?.progress ?? 0
                    isPlaying: visible && pane.face.moving
                    fillColor: pane.tone
                    playheadColor: pane.tone
                }

                StyledText {
                    width: parent.width
                    visible: text !== ""
                    text: pane.card?.line ?? ""
                    wrapMode: Text.WordWrap
                    font.pixelSize: Theme.fontSizeSmall
                    color: Theme.surfaceVariantText
                }

                Row {
                    topPadding: Theme.spacingXS
                    spacing: Theme.spacingXS
                    visible: pane.card?.yes !== undefined

                    DButton {
                        objectName: "placeYes"
                        variant: pane.source.ask ? "filled" : "tonal"
                        iconName: pane.card?.yes?.[1] ?? ""
                        text: pane.card?.yes?.[0] ?? ""
                        onClicked: pane.settle(pane.card.yes[2])
                    }

                    DButton {
                        objectName: "placeNo"
                        visible: pane.card?.no !== undefined
                        variant: "text"
                        text: pane.card?.no?.[0] ?? ""
                        onClicked: pane.settle(pane.card.no[1])
                    }
                }
            }
        }

        // Figures, the Depot way: a large value, a small word under it
        // Wide, they are one small line in the bar (wideBar)
        Row {
            spacing: Theme.spacingL
            visible: (!pane.may.dim || pane.source.offline) && !pane.wide && !peek.whole

            component Figure: Column {
                property string value
                property string caption
                property color ink: Theme.surfaceText

                visible: value !== ""

                StyledText {
                    text: parent.value
                    font.pixelSize: Theme.fontSizeXLarge
                    font.weight: Theme.fontWeightBold
                    color: parent.ink
                }

                StyledText {
                    text: parent.caption
                    font.pixelSize: Theme.fontSizeSmall
                    color: Theme.surfaceVariantText
                }
            }

            Figure {
                id: amount

                value: !pane.it ? "" : pane.it.folder ? (hero.listing ? String(hero.listing.total) : "") : pane.it.passing ? "" : Parse.size(pane.it.size)
                caption: pane.it?.folder ? I18n.trFor("shelf", "items") : I18n.trFor("shelf", "size")
                ink: pane.face.accent
            }

            Figure {
                value: pane.it?.age ?? ""
                caption: I18n.trFor("shelf", "modified")
            }
        }
    }

    // The wide preview's foot: pages, zoom, then size and age in one small line (ui/WideBar.qml)
    // Built only while wide or fading out, as the glass above
    Loader {
        id: wideBar

        z: 2
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.margins: pane.gap + Theme.spacingS
        anchors.bottomMargin: pane.gap + Theme.spacingXS
        height: Theme.buttonHeightS
        // Only faded while the drop pane's cards run over it: its bindings on the stage stay
        opacity: pane.wide && !pane.face.dropHot && !pane.face.dropPane.over ? 1 : 0
        visible: opacity > 0 || pane.wide && !pane.face.dropHot
        active: visible
        // Built in the background, not in Space's first frame: it joins the fade where it is
        asynchronous: true
        sourceComponent: WideBar {
            look: pane.shown
            roomTop: pane.room
            roomBottom: pane.room
            stage: pane.stage
            pager: peek
            // A folder's columns say how many entries the folder on view lists;
            // the row's age is said only while the folder on view is the row's
            facts: [cols.item ? cols.item.facts : pane.it?.folder && amount.value !== "" ? amount.value + " " + amount.caption : amount.value, pane.away ? "" : pane.it?.age ?? ""].filter(f => f !== "").join(" · ")
        }

        Behavior on opacity {
            id: barFade

            Motion.Fade {
                out: barFade.targetValue === 0
            }
        }
    }
}
