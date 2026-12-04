import QtQuick
import qs.Common
import qs.DCommon.Widgets
import "../core/Ocr.js" as Ocr

// One quiet line under a picture, about the text in it (ui/LiveText.qml lays that text over the
// picture): that it is being read, how much was found (blocks and words), a button that copies it all (or the
// selection), or the greyed Install when tesseract is missing. With a link, an e-mail address or
// a phone number selected, it shows it as it will open or be copied, with its action: open the
// link, write to the address, copy the number. While a search is typed, it counts the words found. It also tells the reader
// (run/Ocr.qml) which picture the pane shows: only a real picture row, never a made-up one, a
// held secret or a vanished file. The line keeps its height whatever it says, so the picture
// above never jumps when its words arrive.
Row {
    id: line

    required property var face

    readonly property var daemon: face.daemon
    readonly property var live: daemon.ocr
    readonly property var tools: daemon.tools
    readonly property string tab: face.items === daemon.store.items ? "shelf" : face.items === daemon.feed.rows ? "clip" : ""
    // The PDF page the pane shows instead of a picture (ui/FilePreview.qml's words): its text
    // is the PDF's own, read with pdftotext, which came with the program that drew the page
    property var page: null
    readonly property string tool: page ? "pdftotext" : "tesseract"
    // The picture this pane shows, as the reader names it; null for any other row
    readonly property var subject: page ?? Ocr.wants(tab, face.it)
    readonly property string key: subject?.key ?? ""
    // Nothing is greyed before Shelf knows which programs are there
    readonly property bool lacking: tools.present !== null && !page && !tools.has("tesseract")
    readonly property bool fetching: lacking && tools.installing === live.pkg
    // One face tells the reader what to read: the last one built (the preview harness has none)
    readonly property bool leads: daemon.face === face || daemon.face === null
    // A hidden face reads nothing
    readonly property var want: leads && face.visible && live.on && tools.has(tool) ? subject : null
    readonly property var scan: live.done && live.done.key === key ? live.done.scan : null
    readonly property bool found: scan !== null && scan.words.length > 0
    readonly property bool mine: live.target !== null && live.target.key === key
    property bool aimed: false
    // The selection's text on one line, and whether the line shows it (a link shows its own value)
    readonly property string chosen: live.chosen.replace(/\s+/g, " ")
    readonly property bool quoting: found && live.picked && live.chosen !== "" && item === null && !lacking
    // What was found, in figures: "3 blocks · 84 words"
    readonly property string count: {
        if (!found)
            return "";
        const b = Ocr.blocks(scan), w = scan.words.length;
        return (b === 1 ? I18n.trFor("shelf", "1 block") : I18n.trFor("shelf", "%1 blocks").arg(b)) + " · " + (w === 1 ? I18n.trFor("shelf", "1 word") : I18n.trFor("shelf", "%1 words").arg(w));
    }

    // The selected link, address or number (run/Ocr.qml), only for this pane's picture
    readonly property var item: found ? live.entity : null
    // What the face's search found in the picture, in words; "" when nothing is typed
    readonly property string hits: {
        if (!found || live.query.trim() === "")
            return "";
        const n = live.hits.length;
        return n === 0 ? I18n.trFor("shelf", "No match in this picture") : n === 1 ? I18n.trFor("shelf", "1 match in this picture") : I18n.trFor("shelf", "%1 matches in this picture").arg(n);
    }

    visible: subject !== null && live.on
    height: Theme.buttonHeightS - Theme.spacingXS
    spacing: Theme.spacingXS
    // The button's icon, not its round hit area, lines up with the figures above
    leftPadding: lacking || found ? -(height - Theme.iconSize + 4) / 2 : 0

    onWantChanged: {
        aimed = want !== null;
        live.aim(want);
    }
    // A closed face reads nothing: what still runs for it is killed, unless another face
    // already took the lead
    Component.onDestruction: {
        if (aimed && (daemon.face === face || daemon.face === null))
            live.aim(null);
    }

    // The reader learns what is typed from the face that leads; a hidden or closed face types nothing
    Binding {
        target: line.live
        property: "query"
        value: line.face.search.text
        when: line.leads && line.face.visible
    }

    // A selected link or address: open it. A number has only the copy button below.
    DActionButton {
        anchors.verticalCenter: parent.verticalCenter
        visible: line.item !== null && line.item.kind !== "phone"
        buttonSize: line.height
        iconSize: Theme.iconSize - 4
        iconName: line.item?.kind === "email" ? "mail" : "open_in_new"
        iconColor: Theme.surfaceText
        tooltipText: line.item?.kind === "email" ? I18n.trFor("shelf", "Write to this address") : I18n.trFor("shelf", "Open the link")
        onClicked: line.live.act()
    }

    // A missing tesseract greys the icon as DMS greys a disabled one; a click installs it
    DActionButton {
        anchors.verticalCenter: parent.verticalCenter
        visible: line.lacking || line.found
        buttonSize: line.height
        iconSize: Theme.iconSize - 4
        iconName: line.fetching ? "downloading" : line.lacking ? "document_scanner" : "content_copy"
        iconColor: line.lacking ? Theme.onSurface_38 : Theme.surfaceText
        tooltipText: line.lacking ? !line.tools.can(line.live.pkg) ? I18n.trFor("shelf", "Install %1 with your package manager").arg(line.live.pkg) : (line.fetching ? I18n.trFor("shelf", "Installing %1…") : I18n.trFor("shelf", "Install %1")).arg(line.tools.nameOf(line.live.pkg))
                                  : line.item?.kind === "link" ? I18n.trFor("shelf", "Copy the link")
                                  : line.item?.kind === "email" ? I18n.trFor("shelf", "Copy the address")
                                  : line.item?.kind === "phone" ? I18n.trFor("shelf", "Copy the number")
                                  : line.live.picked ? I18n.trFor("shelf", "Copy the selection") : I18n.trFor("shelf", "Copy all text")
        enabled: line.lacking ? line.tools.can(line.live.pkg) && !line.fetching && !line.face.busy : true
        onClicked: line.lacking ? line.tools.install(line.live.pkg) : line.live.copy()
    }

    StyledText {
        anchors.verticalCenter: parent.verticalCenter
        width: Math.min(implicitWidth, line.width - (line.lacking || line.found ? line.height + line.spacing : 0) * (line.item !== null && line.item.kind !== "phone" ? 2 : 1) - (size.visible ? size.width + line.spacing : 0))
        // One line: StyledText wraps by default, and a long selection would spill out of the card
        wrapMode: Text.NoWrap
        elide: line.quoting ? Text.ElideMiddle : Text.ElideRight
        font.pixelSize: Theme.fontSizeSmall
        color: line.quoting ? Theme.surfaceText : Theme.surfaceVariantText
        text: line.lacking ? I18n.trFor("shelf", "Text selection needs %1").arg(line.live.pkg)
              // A link is shown as it will open: a misread one is seen before the click
              : line.item !== null ? line.item.value
              // The selection itself, on one line: its start and its end show, however long it is
              : line.found ? (line.live.picked ? line.chosen : line.hits !== "" ? line.hits : line.count)
              : line.scan !== null ? (line.page ? I18n.trFor("shelf", "No text on this page") : I18n.trFor("shelf", "No text in this picture"))
              : !line.mine ? ""
              : line.live.failed ? (line.page ? I18n.trFor("shelf", "pdftotext cannot read this page") : I18n.trFor("shelf", "tesseract cannot read this picture"))
              : line.live.reading ? I18n.trFor("shelf", "Reading the text…") : ""
    }

    // How much is selected: a long block shows only its two ends on the line
    StyledText {
        id: size

        anchors.verticalCenter: parent.verticalCenter
        visible: line.quoting
        font.pixelSize: Theme.fontSizeSmall
        color: Theme.surfaceVariantText
        text: line.live.chosen.length === 1 ? I18n.trFor("shelf", "· 1 character") : I18n.trFor("shelf", "· %1 characters").arg(line.live.chosen.length)
    }
}
