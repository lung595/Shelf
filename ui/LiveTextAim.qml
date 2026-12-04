import QtQuick
import qs.Common
import "../core/Ocr.js" as Ocr

// Tells the reader (run/Ocr.qml) which picture the pane shows, for ui/LiveText.qml to lay its
// text over it: only a real picture row, never a made-up one, a held secret or a vanished
// file; or the PDF page ui/FilePreview.qml shows. It also hands the reader what is typed in
// the face's search, and holds what the Text button (ui/LiveTextButton.qml) says in its
// tooltip: how much was found, how many words the search finds. It draws nothing and takes
// no room, so the picture never changes size when its words arrive.
Item {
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
    // Nothing is greyed before Shelf knows which programs are there, nor with Live Text
    // turned off in the settings: no picture then asks for tesseract
    readonly property bool lacking: live.on && tools.present !== null && !page && !tools.has("tesseract")
    readonly property bool fetching: lacking && tools.installing === live.pkg
    // One face tells the reader what to read: the last one built (the preview harness has none)
    readonly property bool leads: daemon.face === face || daemon.face === null
    // A hidden face reads nothing. Without tesseract, zbarimg alone still finds a picture's codes
    readonly property var want: leads && face.visible && live.on && (tools.has(tool) || !page && tools.has("zbarimg")) ? subject : null
    readonly property var scan: live.done && live.done.key === key ? live.done.scan : null
    readonly property bool found: scan !== null && scan.words.length > 0
    readonly property bool mine: live.target !== null && live.target.key === key
    property bool aimed: false
    // What was found, in figures: "3 blocks · 84 words"
    readonly property string count: {
        if (!found)
            return "";
        const b = Ocr.blocks(scan), w = scan.words.length;
        return (b === 1 ? I18n.trFor("shelf", "1 block") : I18n.trFor("shelf", "%1 blocks").arg(b)) + " · " + (w === 1 ? I18n.trFor("shelf", "1 word") : I18n.trFor("shelf", "%1 words").arg(w));
    }
    // What the face's search found in the picture, in words; "" when nothing is typed
    readonly property string hits: {
        if (!found || live.query.trim() === "")
            return "";
        const n = live.hits.length;
        return n === 0 ? I18n.trFor("shelf", "No match in this picture") : n === 1 ? I18n.trFor("shelf", "1 match in this picture") : I18n.trFor("shelf", "%1 matches in this picture").arg(n);
    }

    objectName: "liveAim"
    visible: false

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
}
