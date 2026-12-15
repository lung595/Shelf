import QtQuick
import qs.Common
import qs.DCommon.Widgets
// As Ui: ui/Row.qml would hide QtQuick's Row
import ".." as Ui
import "../../core/Actions.js" as Actions
import "../../core/Details.js" as Details
import "../../core/Parse.js" as Parse
import "../../core/peek/Box.js" as Box

// The Box family's Space preview (core/Peek.js loaded): an ISO image, an archive or a package,
// over the plain preview once it read something; narrow, the plain one stays alone. An ISO: its
// system's logo (run/Os.qml), volume label, whether it boots and its size (file -b), and its
// SHA-256 on demand through scripts/hash.py, as the Checksum action hashes. An archive: its
// entries as a tree whose folders fold, how many and how large unpacked (7z l). A package: what
// rpm -qip, a .deb's control file (ar and tar, no dpkg-deb) or a .flatpakref says, an RPM's file
// list; a .flatpak bundle or an AppImage only what file says of it, never run. Every argv is
// core/peek/Box.js's, the path last; every read is bounded; the runs stop when the file changes.
Item {
    id: box

    property var host: null
    // What was read of the file, null until then: { title, glyph, system (an image: its logo),
    // lines: [{ label, value }], tree, total, size, encrypted, cut, files, filesCut }
    property var facts: null
    // The archive's folders shown open: path -> true
    property var open: ({})
    // The image's SHA-256 once computed, and its progress: 0..1, -1 when none runs
    property string hash: ""
    property real progress: -1

    readonly property bool wide: host?.face.previewing ?? false
    readonly property string path: wide ? host.path : ""
    readonly property var tools: host?.tools ?? null
    readonly property var rows: facts?.tree ? Box.rows(facts.tree, open) : facts?.files ?? []
    readonly property bool covers: facts !== null
    readonly property real natural: covers ? head.height + (list.visible ? list.contentHeight + Theme.spacingM : 0) + Theme.spacingL * 2 : 0
    property string fault: ""

    Runs {
        id: runs

        tools: box.tools
    }

    // Reads stdout up to cap bytes: past it the run is killed and done says it cut
    function read(argv, cap, done) {
        let out = "", err = "", cut = false, run = null;
        run = runs.start(argv, {
            "chunks": true,
            "stdout": chunk => {
                if (cut)
                    return;
                out += chunk;
                if (!cut && out.length > cap) {
                    cut = true;
                    out = out.slice(0, cap);
                    run?.kill();
                }
            },
            "stderr": line => err = (err + line + "\n").slice(0, 4096),
            "exit": code => done(code, out, cut, err)
        });
    }

    function lines(fields, names) {
        return fields.map(f => ({
                    "label": names[f.key] ?? f.key,
                    "value": f.key === "Size" && /^\d+$/.test(f.value) ? Parse.size(Number(f.value)) : f.value
                }));
    }

    function load() {
        runs.stop();
        facts = null;
        fault = "";
        hash = "";
        progress = -1;
        open = {};
        if (path === "" || tools === null)
            return;
        const at = path, it = host.it, form = host.form;
        const size = (it.size ?? 0) > 0 ? [{
                "label": I18n.trFor("shelf", "Size"),
                "value": Parse.size(it.size)
            }] : [];
        const base = {
            "title": it.name || at.slice(at.lastIndexOf("/") + 1),
            "glyph": Actions.glyph[it.kind] ?? "draft",
            "system": false,
            "lines": size
        };
        if (form === "iso") {
            host.daemon.os?.ask(at);
            facts = Object.assign({}, base, { "system": true });
            if (tools.has("file"))
                read(Box.fileArgv(at), 4096, (code, out) => {
                    const iso = code === 0 ? Details.iso(out, "") : null;
                    if (iso)
                        facts = Object.assign({}, facts, {
                            "lines": (iso.label === "" ? [] : [{
                                        "label": I18n.trFor("shelf", "Label"),
                                        "value": iso.label
                                    }]).concat([{
                                        "label": I18n.trFor("shelf", "Boot"),
                                        "value": iso.bootable ? I18n.trFor("shelf", "Bootable") : I18n.trFor("shelf", "Not bootable")
                                    }], size)
                        });
                });
            return;
        }
        if (form === "archive")
            return read(Box.listArgv(at), Box.most.list, (code, out, cut, err) => {
                const got = Box.archive(out, cut);
                if (code !== 0 && !cut && got.entries.length === 0)
                    return fault = Box.locked(out + err) ? I18n.trFor("shelf", "This archive is encrypted: even its names are hidden") : I18n.trFor("shelf", "7z cannot read this archive");
                const tree = Box.tree(got.entries);
                open = Box.opened(tree);
                facts = Object.assign({}, base, got, {
                    "tree": tree,
                    "lines": [{
                            "label": I18n.trFor("shelf", "Entries"),
                            "value": String(got.total)
                        }, {
                            "label": I18n.trFor("shelf", "Unpacked"),
                            "value": (got.cut ? "≥ " : "") + Parse.size(got.size)
                        }].concat(size)
                });
            });
        parcel(at, base, size);
    }

    function parcel(at, base, size) {
        const unread = I18n.trFor("shelf", "This package cannot be read");
        const sort = Box.sort(host.it.name || at);
        base.glyph = "package_2";
        if (sort === "rpm")
            return read(Box.rpmInfoArgv(at), Box.most.control, (code, out) => {
                if (code !== 0)
                    return fault = unread;
                facts = Object.assign({}, base, {
                    "lines": lines(Box.pick(out, Box.rpmKeys), names).concat(size)
                });
                // Each path is a line: far more bytes than most.files paths need
                read(Box.rpmFilesArgv(at), Box.most.files * 4096, (code, out) => {
                    const got = Box.fileList(out);
                    if (got.files.length > 0)
                        facts = Object.assign({}, facts, {
                            "files": got.files.map(f => ({
                                        "name": f,
                                        "path": f,
                                        "folder": false,
                                        "size": -1,
                                        "depth": 0,
                                        "more": 0
                                    })),
                            "filesCut": got.cut
                        });
                });
            });
        if (sort === "deb")
            return read(Box.arArgv(at), 4096, (code, out) => {
                const m = code === 0 ? Box.debMember(out) : null;
                if (!m)
                    return fault = unread;
                // tar fails for the one of ./control and control a package lacks: its output decides
                read(Box.debArgv(at, m.member, m.flag), Box.most.control, (code, out) => {
                    const fields = Box.pick(out, Box.debKeys);
                    if (fields.length === 0)
                        return fault = unread;
                    facts = Object.assign({}, base, {
                        "lines": lines(fields, debNames).concat(size)
                    });
                });
            });
        if (sort === "ref")
            return read(Box.headArgv(at), Box.most.ini, (code, out) => {
                const fields = Box.pick(out, Box.refKeys);
                if (fields.length === 0)
                    return fault = unread;
                facts = Object.assign({}, base, {
                    "lines": lines(fields, refNames).concat(size)
                });
            });
        facts = base;
        if (tools.has("file"))
            read(Box.fileArgv(at), 4096, (code, out) => {
                if (code === 0 && out.trim() !== "")
                    facts = Object.assign({}, facts, {
                        "lines": [{
                                "label": I18n.trFor("shelf", "Type"),
                                "value": out.trim().slice(0, Box.most.value)
                            }].concat(size)
                    });
            });
    }

    // The image's SHA-256 through the Checksum action's helper, its "P <pct>" lines moving the bar
    function checksum() {
        const argv = Box.hashArgv(host.daemon.jobs.script, path);
        if (argv === null || progress >= 0)
            return;
        progress = 0;
        let got = "";
        runs.start(argv, {
            "stdout": line => {
                const h = Parse.hashLine(line);
                if (h?.pct !== undefined)
                    progress = h.pct / 100;
                else if (h?.algo === "sha256")
                    got = h.hex;
            },
            "exit": code => {
                progress = -1;
                if (code !== 0 || got === "")
                    return fault = I18n.trFor("shelf", "The image could not be read.");
                hash = got;
            }
        });
    }

    readonly property var names: ({
            "Name": I18n.trFor("shelf", "Name"),
            "Version": I18n.trFor("shelf", "Version"),
            "Release": I18n.trFor("shelf", "Release"),
            "Architecture": I18n.trFor("shelf", "Architecture"),
            "Summary": I18n.trFor("shelf", "Summary"),
            "Size": I18n.trFor("shelf", "Installed size"),
            "License": I18n.trFor("shelf", "License"),
            "URL": I18n.trFor("shelf", "Website")
        })
    readonly property var debNames: ({
            "Package": names.Name,
            "Version": names.Version,
            "Architecture": names.Architecture,
            "Description": names.Summary,
            "Depends": I18n.trFor("shelf", "Depends on")
        })
    readonly property var refNames: ({
            "Name": I18n.trFor("shelf", "Application"),
            "Branch": I18n.trFor("shelf", "Branch"),
            "Title": I18n.trFor("shelf", "Title"),
            "Url": I18n.trFor("shelf", "Repository"),
            "Homepage": names.URL
        })

    // Another file or Space let go: what still runs for the last one stops at once
    onPathChanged: {
        runs.stop();
        Qt.callLater(load);
    }
    Component.onCompleted: load()

    Rectangle {
        id: card

        // The lowest a note may reach: the drop pane's cards shrink the card from its top, and
        // a note that no longer fits whole steps back instead of running past the card's edge
        readonly property real reach: height - Theme.spacingL

        anchors.fill: parent
        visible: box.covers
        radius: Theme.cornerRadiusM
        color: Theme.surface
        clip: true

        Column {
            id: head

            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.margins: Theme.spacingL
            spacing: Theme.spacingM

            Row {
                width: parent.width
                spacing: Theme.spacingM

                // An image's system (run/Os.qml), when the icon theme draws its logo; else the glyph
                Ui.OsLogo {
                    id: logo

                    anchors.verticalCenter: parent.verticalCenter
                    size: Theme.iconSize * 2
                    color: box.host?.face.accent ?? Theme.primary
                    glyph: box.facts?.glyph ?? "draft"
                    os: box.facts?.system === true ? box.host.daemon.os?.of(box.path) ?? "" : ""
                }

                StyledText {
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - logo.width - Theme.spacingM
                    text: box.facts?.title ?? ""
                    textFormat: Text.PlainText
                    elide: Text.ElideMiddle
                    font.pixelSize: Theme.fontSizeXLarge
                    font.weight: Theme.fontWeightMedium
                    color: Theme.surfaceText
                }
            }

            // Notes in the order read: what the tool said, then the file's size
            Grid {
                id: notes

                columns: 2
                columnSpacing: Theme.spacingM
                rowSpacing: Theme.spacingXS

                Repeater {
                    model: (box.facts?.lines ?? []).length * 2

                    StyledText {
                        required property int index

                        readonly property var line: box.facts.lines[Math.floor(index / 2)]

                        width: index % 2 === 0 ? Math.min(implicitWidth, head.width * 0.3) : Math.min(implicitWidth, head.width * 0.7 - Theme.spacingM)
                        text: index % 2 === 0 ? line.label : line.value
                        textFormat: Text.PlainText
                        elide: Text.ElideRight
                        font.pixelSize: Theme.fontSizeMedium
                        color: index % 2 === 0 ? Theme.surfaceVariantText : Theme.surfaceText
                        opacity: head.y + notes.y + y + height <= card.reach ? 1 : 0
                    }
                }
            }

            StyledText {
                width: parent.width
                visible: box.facts?.encrypted === true
                opacity: head.y + y + height <= card.reach ? 1 : 0
                text: I18n.trFor("shelf", "Its contents are encrypted")
                font.pixelSize: Theme.fontSizeSmall
                color: Theme.surfaceVariantText
            }

            // An image's SHA-256: computed on demand, then copied with a click
            Row {
                width: parent.width
                visible: box.host?.form === "iso" && (box.tools?.has("python3") ?? false)
                opacity: head.y + y + height <= card.reach ? 1 : 0
                // Stepped back, its button takes no click
                enabled: opacity > 0
                spacing: Theme.spacingS

                DActionButton {
                    id: sum

                    anchors.verticalCenter: parent.verticalCenter
                    buttonSize: Theme.buttonHeightS
                    iconSize: Theme.iconSizeMedium
                    iconName: box.hash === "" ? "fingerprint" : told.running ? "check" : "content_copy"
                    iconColor: enabled ? Theme.surfaceText : Theme.onSurface_38
                    tooltipText: box.hash === "" ? I18n.trFor("shelf", "Checksum") : told.running ? I18n.trFor("shelf", "Copied") : I18n.trFor("shelf", "Copy")
                    enabled: box.progress < 0
                    onClicked: {
                        if (box.hash === "")
                            return box.checksum();
                        box.host.daemon.feed.put(box.hash, () => told.restart());
                    }

                    Timer {
                        id: told

                        interval: 1500
                    }
                }

                StyledText {
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - sum.width - Theme.spacingS
                    text: box.hash !== "" ? "SHA-256  " + box.hash : box.progress >= 0 ? I18n.trFor("shelf", "SHA-256… %1 %").arg(Math.round(box.progress * 100)) : "SHA-256"
                    textFormat: Text.PlainText
                    elide: Text.ElideMiddle
                    font.pixelSize: Theme.fontSizeSmall
                    color: box.hash !== "" ? Theme.surfaceText : Theme.surfaceVariantText
                }
            }
        }

        // An archive's tree (a click folds a folder) or an RPM's files
        DListView {
            id: list

            anchors.top: head.bottom
            anchors.topMargin: Theme.spacingM
            anchors.bottom: parent.bottom
            anchors.bottomMargin: Theme.spacingL
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: Theme.spacingL
            anchors.rightMargin: Theme.spacingL
            visible: box.rows.length > 0
            clip: true
            model: box.rows
            footer: StyledText {
                width: ListView.view.width
                height: visible ? Theme.buttonHeightS : 0
                visible: box.facts?.filesCut === true
                verticalAlignment: Text.AlignVCenter
                text: I18n.trFor("shelf", "First %1 files").arg(Box.most.files)
                font.pixelSize: Theme.fontSizeSmall
                color: Theme.surfaceVariantText
            }

            delegate: Item {
                id: entry

                required property var modelData

                width: ListView.view.width
                height: Theme.buttonHeightS

                DIcon {
                    id: mark

                    x: entry.modelData.depth * Theme.spacingL
                    anchors.verticalCenter: parent.verticalCenter
                    name: entry.modelData.more > 0 ? "more_horiz" : !entry.modelData.folder ? Actions.glyph[Actions.kindOf(entry.modelData.name)] ?? "draft" : entry.modelData.open ? "folder_open" : "folder"
                    size: Theme.iconSizeMedium
                    color: box.host?.face.accent ?? Theme.primary
                }

                // A name may hold a newline: one line here all the same
                StyledText {
                    anchors.left: mark.right
                    anchors.leftMargin: Theme.spacingS
                    anchors.right: weight.left
                    anchors.rightMargin: Theme.spacingS
                    anchors.verticalCenter: parent.verticalCenter
                    text: entry.modelData.more > 0 ? I18n.trFor("shelf", "%1 more").arg(entry.modelData.more) : entry.modelData.name.replace(/[\n\r\t]/g, " ")
                    textFormat: Text.PlainText
                    wrapMode: Text.NoWrap
                    elide: Text.ElideMiddle
                    font.pixelSize: Theme.fontSizeMedium
                    color: entry.modelData.more > 0 ? Theme.surfaceVariantText : Theme.surfaceText
                }

                StyledText {
                    id: weight

                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    text: entry.modelData.size >= 0 && entry.modelData.more === 0 ? Parse.size(entry.modelData.size) : ""
                    font.pixelSize: Theme.fontSizeSmall
                    color: Theme.surfaceVariantText
                }

                MouseArea {
                    anchors.fill: parent
                    enabled: entry.modelData.folder && entry.modelData.count > 0
                    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                    onClicked: {
                        const next = Object.assign({}, box.open);
                        next[entry.modelData.path] = !entry.modelData.open;
                        box.open = next;
                    }
                }
            }
        }
    }
}
