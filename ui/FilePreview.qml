import QtQuick
import qs.Common
import qs.DCommon.Widgets
import "../core/Actions.js" as Actions
import "../core/Catalogue.js" as Catalogue
import "../core/Peek.js" as Peek
import "../core/PdfText.js" as PdfText

// The real preview of the selected shelf file, over the pane's plain one: Markdown rendered,
// a text or code file in Source's terminal card, a PDF page as an image with ‹ n / N ›, which
// zooms as a picture does and whose own text is selectable on it (ui/Zoomable.qml), an office
// document made a PDF by soffice and paged as one, else through pandoc as Markdown. It reads only
// the selected row, once selected: stat for its mtime, then head (its first 64 KiB), bat,
// pandoc, soffice, pdfinfo or pdftoppm, every path after "--" (soffice's absolute, as it takes no
// "--"). A run still going when the selection moves is killed. The last 20 previews stay in
// memory; a PDF page stays as a PNG, an office document's PDF beside it, under the cache's
// preview/<row id>/, which goes with the row. A missing program leaves the plain preview with
// its greyed Install.
Item {
    id: peek

    required property var face
    required property int current

    readonly property var it: face.it
    readonly property var daemon: face.daemon
    readonly property var tools: daemon.tools
    readonly property var store: daemon.store
    // A code file's card asks for the editor with a click (ui/Editor.qml begin): the pane wires both
    property bool editable: false
    signal asked(point at)
    // The place pane's own (ui/PlacePane.qml): it previews the rows of a place being browsed
    property bool place: false
    // Only a file of the real shelf, or of a place being browsed that is on this computer (a
    // file of the drive once downloaded): never a dropped text, a made-up row or one gone missing,
    // nor the best match of a path typed before it is chosen (ShelfFace.guessing)
    readonly property bool real: it !== null && face.onShelf && (place ? face.browsing && !daemon.mock && !face.guessing : face.items === store.items) && Actions.files.includes(it.kind)
                                 && it.missing !== true && (it.path ?? "") !== ""
    readonly property string form: !real ? "" : it.folder === true || it.kind === "folder" ? "folder" : Peek.form(it.name || it.path, "")
    readonly property string path: form !== "" ? it.path : ""
    // A family ui/peek/<family>Peek.qml shows ("Media", "Audio", "Box", "Misc", "Text"); "" for
    // the four forms drawn here
    readonly property string family: Peek.loaded[form] ?? ""
    // The package of a missing program: the plain preview stays, with its Install
    readonly property string pkg: tools.present === null ? "" : form === "pdf" && !tools.has("pdftoppm") ? Catalogue.pkgs.pdftoppm
                                   : form === "office" && !tools.has("pandoc") && !sofficeReads ? Catalogue.pkgs.pandoc
                                   : Peek.needs[form] && !tools.has(Peek.needs[form]) ? Catalogue.pkgs[Peek.needs[form]] : ""
    readonly property bool fetching: pkg !== "" && tools.installing === pkg
    property int page: 1
    // LibreOffice cannot import an EPUB: pandoc alone reads one
    readonly property bool sofficeReads: tools.has("soffice") && Peek.extOf(path) !== "epub"
    // An office document soffice makes a PDF, paged as one; else pandoc's Markdown
    readonly property bool converts: form === "office" && sofficeReads
    // What to read now; "" reads nothing. soffice installed reads an office document again
    readonly property string want: path === "" || family !== "" || pkg !== "" || tools.present === null ? "" : [path, form, page, converts].join("|")
    // The preview made: { path, form, key, text, cut } (Markdown, text, office) or
    // { path, form, key, png, file, page, pages, pdf } (PDF, office through soffice: pdf is the
    // file drawn)
    property var done: null
    // What a program said it cannot do, for the selected file, said as the pane says it
    property string fault: ""
    // What the pane says under the preview: this item's fault, or the loaded family's
    readonly property string said: fault !== "" ? fault : kin.item?.says === true ? "" : kin.item?.fault ?? ""
    // When the file shown was last changed, in ms, as stat said; 0 before it answered
    property real modified: 0
    // Another page of the same PDF: the last one stays until the next is drawn
    readonly property bool ready: done !== null && done.path === path && done.form === form
    // A page is shown, with its arrows: a PDF's or an office document's
    readonly property bool paged: ready && done.png !== undefined
    // The PDF page shown, as the Live Text reader names it (run/Ocr.qml reads its words with
    // pdftotext); null for anything else
    readonly property var words: paged ? PdfText.wants({
        "key": done.key,
        "path": done.pdf,
        "page": done.page
    }) : null
    // What aims the reader at that page (ui/LiveTextAim.qml, the pane's), for the Text button
    property var aim: null
    // The pane hides its plain preview under a made one
    readonly property bool shows: ready || family !== "" && (kin.item?.covers ?? false)
    // The music card says the file's size in its own sheet and wants the room for its lyrics:
    // the pane leaves out the large figures under the preview (ui/Pane.qml, ui/PlacePane.qml)
    readonly property bool whole: shows && family === "Audio"
    // The height a Markdown or office document, or a text file, wants to show whole, for the
    // wide preview's growth (ShelfFace.regrow); 0 for anything else
    readonly property real natural: paper.visible ? sheet.contentHeight + Theme.spacingM * 2 : code.visible ? code.item?.natural ?? 0 : kin.visible ? kin.item?.natural ?? 0 : 0
    // A picture's pixels, as its view read them (ui/peek/MediaPeek.qml); none for anything else
    readonly property size pixels: form === "image" ? kin.item?.pixels ?? Qt.size(0, 0) : Qt.size(0, 0)
    property var runs: []
    property var ticket: null
    property var cache: Peek.lru()
    // path|mtime -> its page count, 0 when pdfinfo could not tell
    property var counted: ({})

    // The zooming stage shown (ui/Zoomable.qml): the PDF page's, or the loaded family's (a video's
    // frame); null for anything else
    readonly property Item stage: paged ? pageStage : kin.item?.stage ?? null

    // The loaded family's view takes the keys now (a video whose facts are read): the foot names them
    // The room the hint under the plain preview takes (the Preview's foot)
    readonly property real hint: need.visible ? need.height + Theme.spacingS : 0
    readonly property bool keyed: family !== "" && (kin.item?.keyed ?? false)

    // A key while wide (ShelfFace.key hands over the whole event, modifiers too): a page's own,
    // else the loaded family's view takes it (true) or lets it go (false)
    function key(event) {
        // A page seen wide: PgUp PgDn turn it, Home End go to the first or the last, as in Papers
        const to = paged && (event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.ShiftModifier | Qt.MetaModifier)) === 0 ? ({
                [Qt.Key_PageUp]: page - 1,
                [Qt.Key_PageDown]: page + 1,
                [Qt.Key_Home]: 1,
                [Qt.Key_End]: done.pages || page
            })[event.key] : undefined;
        if (to !== undefined) {
            page = Math.max(1, done.pages > 0 ? Math.min(done.pages, to) : to);
            return true;
        }
        return family !== "" && (kin.item?.key?.(event) ?? false);
    }

    // Shift+Space: the loaded family's view plays or pauses what it shows (a video), true when it did
    function toggle() {
        return family !== "" && (kin.item?.toggle?.() ?? false);
    }

    function stop() {
        runs.forEach(run => run.kill());
        runs = [];
        ticket = null;
    }

    // A run leaves the list once it ended, so stop() kills only what still goes (a stand-in
    // runner may end it before spawn returns)
    function spawn(argv, on) {
        let run = null;
        let ended = false;
        run = tools.spawn(argv, Object.assign({}, on, {
            "exit": code => {
                ended = true;
                runs = runs.filter(r => r !== run);
                on.exit(code);
            }
        }));
        if (!ended)
            runs.push(run);
        return run;
    }

    // Kept for the next time; a PDF page pushed out of memory leaves the disk too, unless a
    // place's row of another listing kept the same file (their folder is shared)
    function keep(value) {
        Peek.put(cache, value.key, value).forEach(old => old.file && !Object.values(cache.values).some(v => v.file === old.file) && store.erase(old.file, () => {}));
        done = value;
    }

    // The file read again (ui/Editor.qml saved it): its new mtime is a new key, nothing kept shows
    function reread() {
        family !== "" ? kin.item?.load?.() : load();
    }

    function load() {
        stop();
        fault = "";
        if (want === "")
            return;
        const mine = ticket = {};
        const at = path, kind = form, wanted = page, name = it.name || it.path, id = it.id;
        let said = "";
        spawn(Peek.statArgv(at), {
            "stdout": line => said += line,
            "exit": code => {
                const st = code === 0 && ticket === mine ? Peek.stamped(said) : null;
                if (!st)
                    return;
                modified = Number(st.stamp) * 1000;
                const paged = kind === "pdf" || converts;
                const key = Peek.key(id, at, st.stamp, paged ? "pdf" : kind, paged ? wanted : 0);
                const kept = Peek.get(cache, key);
                if (kept !== undefined)
                    return done = kept;
                if (kind === "pdf")
                    return pdf(mine, at, id, st.stamp, wanted, key);
                if (paged)
                    return convert(mine, at, id, st.stamp, wanted, key);
                let out = "";
                let over = false;
                const office = kind === "office";
                // pandoc's answer may outgrow the file: past 64 KiB it is stopped, and said cut
                let run = null;
                run = spawn(office ? Peek.pandocArgv(at) : Peek.headArgv(at), {
                    "chunks": true,
                    "stdout": chunk => {
                        out += chunk;
                        if (office && !over && out.length > Peek.most.bytes) {
                            over = true;
                            run?.kill();
                        }
                    },
                    "exit": code => {
                        if (ticket !== mine)
                            return;
                        if (code !== 0 && !over)
                            return fault = office ? I18n.trFor("shelf", "pandoc cannot read this file") : "";
                        const read = office ? Peek.answer(out) : Peek.head(out, st.size);
                        keep({
                            "path": at,
                            "form": kind,
                            "name": name,
                            "key": key,
                            "text": kind === "code" ? read.text : Peek.tame(read.text),
                            "size": st.size,
                            "cut": read.cut || over
                        });
                    }
                });
            }
        });
    }

    // The office document's PDF, made once per mtime: soffice writes it in <pdf>.part, then it
    // takes its kept name, so one killed half way is made again. Then paged as a PDF
    function convert(mine, at, id, stamp, wanted, key) {
        const made = Peek.officePdf(store.cacheRoot, id, at, stamp);
        const part = made + ".part";
        const argv = Peek.officeArgv(at, part, store.cacheRoot + "/lo-profile");
        const cannot = () => fault = I18n.trFor("shelf", "LibreOffice cannot read this file");
        spawn(Peek.statArgv(made), {
            "exit": code => {
                if (ticket !== mine)
                    return;
                if (code === 0)
                    return pdf(mine, at, id, stamp, wanted, key, made);
                if (argv === null)
                    return cannot();
                spawn(["mkdir", "-p", "-m", "700", "--", store.cacheRoot + "/preview", Peek.pagesDir(store.cacheRoot, id), part], {
                    "exit": code => {
                        if (ticket !== mine || code !== 0)
                            return;
                        spawn(argv, {
                            "exit": code => {
                                if (ticket !== mine)
                                    return;
                                // timeout's own code: soffice took longer than Peek.convert
                                if (code === 124)
                                    return fault = I18n.trFor("shelf", "LibreOffice took too long to read this file");
                                if (code !== 0)
                                    return cannot();
                                // soffice may end with 0 having written nothing: mv then fails
                                spawn(["mv", "-T", "--", Peek.officeOut(part, at), made], {
                                    "exit": code => ticket !== mine ? undefined : code === 0 ? pdf(mine, at, id, stamp, wanted, key, made) : cannot()
                                });
                            }
                        });
                    }
                });
            }
        });
    }

    // Its page count once (pdfinfo, when there), then the page to a PNG in the row's folder. src:
    // the PDF drawn when it is not the file itself (an office document's, made by soffice)
    function pdf(mine, at, id, stamp, wanted, key, src) {
        const drawn = src ?? at;
        const counting = at + "|" + stamp;
        if (counted[counting] === undefined && tools.has("pdfinfo")) {
            let info = "";
            return spawn(Peek.pdfinfoArgv(drawn), {
                "stdout": line => info += line + "\n",
                "exit": code => {
                    if (ticket !== mine)
                        return;
                    counted[counting] = code === 0 ? Peek.pages(info) : 0;
                    pdf(mine, at, id, stamp, wanted, key, src);
                }
            });
        }
        const pages = counted[counting] ?? 0;
        const prefix = Peek.pageFile(store.cacheRoot, id, at, stamp, wanted);
        const dir = Peek.pagesDir(store.cacheRoot, id);
        spawn(["mkdir", "-p", "-m", "700", "--", store.cacheRoot + "/preview", dir], {
            "exit": code => {
                if (ticket !== mine || code !== 0)
                    return;
                spawn(Peek.pageArgv(drawn, wanted, prefix), {
                    "exit": code => {
                        if (ticket !== mine)
                            return;
                        // Past the last page of a PDF pdfinfo could not count: back to the one before
                        if (code !== 0)
                            return wanted > 1 && pages === 0 ? (counted[counting] = wanted - 1, page = wanted - 1) : fault = I18n.trFor("shelf", "This PDF cannot be shown");
                        keep({
                            "path": at,
                            "form": src === undefined ? "pdf" : "office",
                            "key": key,
                            "png": "file://" + prefix + ".png",
                            "file": prefix + ".png",
                            "page": wanted,
                            "pages": pages,
                            "pdf": drawn
                        });
                    }
                });
            }
        });
    }

    // A new selection, page or tool: what ran for the last one stops at once
    onWantChanged: {
        stop();
        fault = "";
        Qt.callLater(load);
    }
    onPathChanged: {
        page = 1;
        modified = 0;
    }
    Component.onDestruction: stop()

    // Markdown and office documents: Qt's own Markdown, its HTML and images tamed (Peek.tame)
    Rectangle {
        id: paper

        anchors.fill: parent
        visible: peek.ready && (peek.form === "md" || peek.form === "office") && !peek.paged
        radius: Theme.cornerRadiusM
        color: Theme.surface
        clip: true

        EdgeFade {
            id: sheetEdges

            target: sheet
        }

        DFlickable {
            // Its edges melt into the glass when it scrolls (ui/EdgeFade.qml)
            fadeEdges: false
            id: sheet

            anchors.fill: parent
            anchors.margins: Theme.spacingM
            contentWidth: width
            contentHeight: prose.height + (cut.visible ? cut.height + Theme.spacingS : 0)
            boundsBehavior: Flickable.StopAtBounds
            clip: true

            StyledText {
                id: prose

                width: sheet.width
                textFormat: Text.MarkdownText
                wrapMode: Text.Wrap
                color: Theme.surfaceText
                text: paper.visible ? Peek.ink(peek.done.text, Theme.primary) : ""
                // Only a click opens a link, and only a web or mail one, in its app
                onLinkActivated: url => {
                    const sure = Peek.link(url);
                    if (sure === "")
                        return;
                    peek.daemon.close();
                    peek.daemon.files.open(sure);
                }

                HoverHandler {
                    cursorShape: prose.hoveredLink !== "" ? Qt.PointingHandCursor : Qt.ArrowCursor
                }
            }

            StyledText {
                id: cut

                anchors.top: prose.bottom
                anchors.topMargin: Theme.spacingS
                visible: paper.visible && peek.done.cut === true
                text: I18n.trFor("shelf", "First 64 KiB")
                font.pixelSize: Theme.fontSizeSmall
                color: Theme.surfaceVariantText
            }
        }
    }

    // A text or code file: the clipboard's terminal card, bat reading the file itself. Built on
    // the shelf tab only: there an empty Source shows nothing, elsewhere it would be the clipboard's
    Loader {
        id: code

        anchors.fill: parent
        active: peek.face.onShelf
        visible: peek.ready && peek.form === "code"

        sourceComponent: Source {
            face: peek.face
            current: peek.current
            file: peek.ready && peek.form === "code" ? peek.done : null
            editable: peek.editable
            onAsked: at => peek.asked(at)
            // Wide (Space), its counts stand down: the bars name the file and its size
            wide: peek.face.previewing
        }
    }

    // A PDF page, or an office document's, with its arrows. It zooms as a picture does, and the
    // text the PDF holds lies over it; another page starts fitted
    Item {
        id: sheetPdf

        anchors.fill: parent
        visible: peek.paged

        Zoomable {
            id: pageStage

            anchors.top: parent.top
            anchors.bottom: turn.visible ? turn.top : parent.bottom
            anchors.bottomMargin: turn.visible ? Theme.spacingS : 0
            anchors.left: parent.left
            anchors.right: parent.right
            cache: false
            source: sheetPdf.visible ? peek.done.png : ""
            moving: peek.face.moving
            live: peek.daemon.ocr
            liveKey: peek.words?.key ?? ""
            aim: peek.aim
            // Two fingers or the wheel on a fitted page turn it, as its arrows do
            paged: true
            onTurnPage: way => {
                if (way < 0 ? peek.page > 1 : peek.done.pages === 0 || peek.page < peek.done.pages)
                    peek.page += way;
            }
        }

        Row {
            id: turn

            // The wide preview's bar turns the pages there (ui/WideBar.qml); no arrows under a
            // page with no room left to show (the drop pane took it)
            visible: !peek.face.previewing && sheetPdf.height >= Theme.listItemHeight * 2
            anchors.bottom: parent.bottom
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: Theme.spacingS

            DActionButton {
                anchors.verticalCenter: parent.verticalCenter
                buttonSize: Theme.buttonHeightS
                iconSize: Theme.iconSizeMedium
                iconName: "chevron_left"
                iconColor: enabled ? Theme.surfaceText : Theme.onSurface_38
                tooltipText: I18n.trFor("shelf", "Previous page")
                enabled: peek.page > 1
                onClicked: peek.page -= 1
            }

            StyledText {
                anchors.verticalCenter: parent.verticalCenter
                text: !sheetPdf.visible ? "" : peek.done.pages > 0 ? peek.done.page + " / " + peek.done.pages : String(peek.done.page)
                font.pixelSize: Theme.fontSizeSmall
                color: Theme.surfaceVariantText
            }

            DActionButton {
                anchors.verticalCenter: parent.verticalCenter
                buttonSize: Theme.buttonHeightS
                iconSize: Theme.iconSizeMedium
                iconName: "chevron_right"
                iconColor: enabled ? Theme.surfaceText : Theme.onSurface_38
                tooltipText: I18n.trFor("shelf", "Next page")
                enabled: sheetPdf.visible && (peek.done.pages === 0 || peek.page < peek.done.pages)
                onClicked: peek.page += 1
            }
        }
    }

    // Every other family (core/Peek.js loaded): ui/peek/<family>Peek.qml, made again for each
    // form. Its contract: it gets host (this item: path, form, it, face, tools, store, daemon,
    // and face.previewing for wide); it gives covers (true once it hides the plain preview),
    // natural (the height it wants wide, 0 for any) and fault (what it cannot do, said here
    // unless it says it itself: says).
    // It runs its programs through ui/peek/Runs.qml, which kills them when it goes
    Loader {
        id: kin

        anchors.fill: parent
        // Only once the probe told which programs are there: before it, pkg cannot say one is missing
        active: peek.family !== "" && peek.pkg === "" && peek.tools.present !== null
        visible: active && status === Loader.Ready
        source: active ? "peek/" + peek.family + "Peek.qml" : ""
        onLoaded: item.host = peek
    }

    // No program for it, or one that cannot read it: said under the plain preview, greyed
    Row {
        id: need

        anchors.bottom: parent.bottom
        anchors.horizontalCenter: parent.horizontalCenter
        visible: peek.form !== "" && (peek.pkg !== "" || peek.said !== "")
        spacing: Theme.spacingXS

        DActionButton {
            anchors.verticalCenter: parent.verticalCenter
            buttonSize: Theme.buttonHeightS
            iconSize: Theme.iconSizeMedium
            iconName: peek.fetching ? "downloading" : "preview"
            iconColor: Theme.onSurface_38
            tooltipText: peek.pkg === "" ? peek.said : !peek.tools.can(peek.pkg) ? I18n.trFor("shelf", "Install %1 with your package manager").arg(peek.pkg) : (peek.fetching ? I18n.trFor("shelf", "Installing %1…") : I18n.trFor("shelf", "Install %1")).arg(peek.tools.nameOf(peek.pkg))
            enabled: peek.pkg !== "" && peek.tools.can(peek.pkg) && !peek.fetching && !peek.face.busy
            onClicked: peek.tools.install(peek.pkg)
        }

        StyledText {
            anchors.verticalCenter: parent.verticalCenter
            text: peek.pkg !== "" ? I18n.trFor("shelf", "Preview needs %1").arg(peek.pkg) : peek.said
            font.pixelSize: Theme.fontSizeSmall
            color: Theme.surfaceVariantText
        }
    }
}
