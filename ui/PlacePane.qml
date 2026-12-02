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
    readonly property real button: Theme.buttonHeightS - Theme.spacingXS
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

    Row {
        id: top

        anchors.top: parent.top
        anchors.left: parent.left
        anchors.leftMargin: pane.face.previewing ? Theme.spacingS : Theme.spacingM
        height: pane.face.rowHeight
        spacing: Theme.spacingS

        DActionButton {
            anchors.verticalCenter: parent.verticalCenter
            visible: pane.face.previewing
            buttonSize: Theme.buttonHeightS
            iconSize: Theme.iconSize
            iconName: "arrow_back"
            iconColor: Theme.surfaceText
            tooltipText: I18n.trFor("shelf", "Back to the list")
            onClicked: pane.face.previewing = false
        }

        StyledText {
            anchors.verticalCenter: parent.verticalCenter
            visible: pane.face.previewing
            width: Math.min(implicitWidth, pane.width - actions.width - mark.width - Theme.buttonHeightS * 2)
            text: pane.it?.title ?? ""
            wrapMode: Text.NoWrap
            maximumLineCount: 1
            elide: Text.ElideMiddle
            font.pixelSize: Theme.fontSizeLarge
            font.weight: Font.Medium
            color: Theme.surfaceText
        }

        Rectangle {
            id: mark

            readonly property color ink: pane.may.dim ? Theme.surfaceVariantText : pane.face.accent

            anchors.verticalCenter: parent.verticalCenter
            visible: pane.said !== ""
            width: word.implicitWidth + Theme.spacingM * 2
            height: word.implicitHeight + Theme.spacingXS * 2
            radius: Math.min(height / 2, Theme.cornerRadiusFull)
            color: Theme.withAlpha(ink, 0.18)

            StyledText {
                id: word

                anchors.centerIn: parent
                text: pane.said
                font.pixelSize: Theme.fontSizeSmall
                font.weight: Font.Medium
                color: mark.ink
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
                "run": () => pane.source.keep(pane.current)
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
                "icon": "delete",
                "label": pane.cloud ? I18n.trFor("shelf", "Delete from the drive (Del)") : I18n.trFor("shelf", "Move to the Trash (Del)"),
                "on": !!pane.it && pane.source.changing,
                "can": pane.source.changeable(pane.it),
                "run": () => pane.source.remove(pane.current)
            }, {
                "icon": "captive_portal",
                "label": I18n.trFor("shelf", "Open drive.proton.me"),
                "on": pane.cloud,
                "can": !pane.source.offline,
                "run": () => pane.source.web()
            }].filter(d => d.on)

        anchors.top: parent.top
        anchors.right: parent.right
        anchors.rightMargin: Theme.spacingS
        height: pane.face.rowHeight

        Repeater {
            // Those that do not fit beside the pill wait: the keys still do them
            model: actions.deeds.slice(0, Math.max(1, Math.floor((pane.width - mark.width - Theme.spacingM * 2 - Theme.spacingS) / pane.button)))

            DActionButton {
                required property var modelData

                anchors.verticalCenter: parent.verticalCenter
                buttonSize: pane.button
                iconSize: Theme.iconSize - 4
                iconName: modelData.icon
                iconColor: modelData.can ? Theme.surfaceText : Theme.onSurface_38
                tooltipText: modelData.label
                enabled: modelData.can
                onClicked: modelData.run()
            }
        }
    }

    Preview {
        id: hero

        anchors.top: top.bottom
        anchors.bottom: foot.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.margins: Theme.spacingM
        anchors.topMargin: 0
        opacity: pane.may.dim ? 0.4 : 1
        visible: !peek.shows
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
        place: true
        face: pane.face
        current: pane.current
    }

    Column {
        id: foot

        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.margins: Theme.spacingM
        spacing: Theme.spacingM
        // The landing label takes this place while something is dragged
        opacity: pane.face.dropHot ? 0 : 1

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
                        size: Theme.iconSize - 4
                        filled: true
                        color: pane.tone
                    }

                    StyledText {
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - sign.width - parent.spacing
                        text: pane.card?.title ?? ""
                        elide: Text.ElideRight
                        font.pixelSize: Theme.fontSizeMedium
                        font.weight: Font.Medium
                        color: Theme.surfaceText
                    }
                }

                M3WaveProgress {
                    width: parent.width
                    height: Theme.spacingM
                    visible: pane.card?.progress !== undefined
                    value: pane.card?.progress ?? 0
                    lineWidth: 1.5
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
        Row {
            spacing: Theme.spacingL
            visible: !pane.may.dim || pane.source.offline

            component Figure: Column {
                property string value
                property string caption
                property color ink: Theme.surfaceText

                visible: value !== ""

                StyledText {
                    text: parent.value
                    font.pixelSize: Theme.fontSizeXLarge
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
}
