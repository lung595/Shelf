import QtQuick
import qs.Common
import qs.DCommon.Widgets
import ".."
import "../../core/Actions.js" as Actions
import "../../core/Parse.js" as Parse
import "../../core/peek/Misc.js" as Misc

// The Misc family's preview (core/Peek.js loaded). A font: its names (fc-scan) and a sample drawn
// in it at a few sizes, Qt loading the file itself once fc-scan named it. A folder: how many folders and files it holds
// (the daemon's listing, ui/Preview.qml's too), its whole size (du, given up after 5 s) and its
// entries. Any other file: what it is (file), its size and its first 256 bytes in hex (od). Every
// program goes through Runs, its path last after "--" as core/peek/Misc.js builds it, and stops
// when the selection moves. The contract is ui/FilePreview.qml's (its kin Loader).
Item {
    id: view

    property var host: null
    // A font once Qt drew it, a folder at once, any other file once file or od answered
    readonly property bool covers: form === "font" ? sample.item?.status === FontLoader.Ready : form === "folder" || mime !== "" || hex !== ""
    property real natural: wide && covers && form !== "folder" ? body.height + Theme.spacingM * 2 : 0
    property string fault: ""

    readonly property string path: host?.path ?? ""
    readonly property string form: host?.form ?? ""
    readonly property bool wide: host?.face.previewing ?? false
    // Misc.fontNames of a font, null until fc-scan answered
    property var names: null
    // A folder's size in bytes: -1 while du weighs it, -2 once it gave up
    property real bytes: -1
    readonly property var counted: form === "folder" ? Misc.counts(host?.face.listing) : null
    // Any other file: its mime type, file's description, od's lines
    property string mime: ""
    property string about: ""
    property string hex: ""

    clip: true

    Runs {
        id: runs

        tools: view.host ? view.host.tools : null
    }

    // du past Misc.most.weigh: a huge folder or a slow disk is not weighed
    Timer {
        id: weighing

        interval: Misc.most.weigh
        onTriggered: {
            runs.stop();
            view.bytes = -2;
        }
    }

    // Lines up to a bound, for programs whose answer could be long
    function reader(most) {
        let out = "";
        return {
            "add": line => out.length < most && (out += line + "\n"),
            "out": () => out
        };
    }

    function load() {
        runs.stop();
        weighing.stop();
        names = null;
        bytes = -1;
        mime = "";
        about = "";
        hex = "";
        fault = "";
        if (path === "")
            return;
        if (form === "font") {
            const fc = reader(Misc.most.names);
            runs.start(Misc.fontArgv(path), {
                "stdout": fc.add,
                "exit": code => {
                    names = code === 0 ? Misc.fontNames(fc.out()) : null;
                    if (!names)
                        fault = I18n.trFor("shelf", "This font cannot be shown");
                }
            });
        } else if (form === "folder") {
            weighing.start();
            runs.start(Misc.duArgv(path), {
                "stdout": line => bytes = bytes >= 0 ? bytes : Misc.weighed(line),
                "exit": () => {
                    weighing.stop();
                    if (bytes < 0)
                        bytes = -2;
                }
            });
        } else if (form === "binary") {
            let failed = 0;
            const gone = code => code !== 0 && ++failed === 3 && (fault = I18n.trFor("shelf", "This file cannot be read"));
            runs.start(Misc.mimeArgv(path), {
                "stdout": line => mime = mime || line.trim(),
                "exit": gone
            });
            const desc = reader(Misc.most.about);
            runs.start(Misc.aboutArgv(path), {
                "stdout": desc.add,
                "exit": code => {
                    about = Misc.about(desc.out());
                    gone(code);
                }
            });
            const od = reader(Misc.most.hex * 6);
            runs.start(Misc.hexArgv(path), {
                "stdout": od.add,
                "exit": code => {
                    hex = code === 0 ? Misc.hex(od.out()) : "";
                    gone(code);
                }
            });
        }
    }

    // What ran for the last file stops at once; the next is read once host's bindings settled
    onPathChanged: {
        runs.stop();
        weighing.stop();
        names = null;
        Qt.callLater(load);
    }

    // Qt reads the font itself, only once fontconfig named it; one it cannot read is said, the
    // plain preview kept. Made anew for each font: a FontLoader emptied again warns
    Loader {
        id: sample

        readonly property string family: item?.font.family ?? ""
        readonly property string styleName: item?.font.styleName ?? ""
        active: view.form === "font" && view.names !== null

        sourceComponent: FontLoader {
            source: Misc.fileUrl(view.path)
            onStatusChanged: {
                if (status === FontLoader.Error)
                    view.fault = I18n.trFor("shelf", "This font cannot be shown");
            }
        }
    }

    Rectangle {
        anchors.fill: parent
        visible: view.covers
        radius: Theme.cornerRadiusM
        color: Theme.surface

        EdgeFade {
            id: edges

            target: sheet
        }

        DFlickable {
            id: sheet

            fadeEdges: false
            // Its edges melt into the glass when it scrolls (ui/EdgeFade.qml)
            layer.enabled: edges.needed
            layer.effect: edges.effect

            anchors.fill: parent
            anchors.margins: Theme.spacingM
            contentWidth: width
            contentHeight: body.height
            boundsBehavior: Flickable.StopAtBounds
            clip: true

            Column {
                id: body

                width: sheet.width
                spacing: Theme.spacingS

                // The font's full name, the folder's or the file's description
                StyledText {
                    width: parent.width
                    text: view.form === "font" ? view.names?.full ?? "" : view.form === "binary" ? view.about : view.host?.it?.name ?? ""
                    wrapMode: Text.Wrap
                    font.pixelSize: Theme.fontSizeLarge
                    color: Theme.surfaceText
                }

                StyledText {
                    width: parent.width
                    wrapMode: Text.Wrap
                    font.pixelSize: Theme.fontSizeSmall
                    color: Theme.surfaceVariantText
                    text: {
                        if (view.form === "font")
                            return !view.names ? "" : [view.names.family, view.names.style, view.names.version ? I18n.trFor("shelf", "Version %1").arg(view.names.version) : ""].filter(w => w).join(" · ");
                        if (view.form === "binary")
                            return [view.mime, Parse.size(view.host?.it?.size ?? 0)].filter(w => w).join(" · ");
                        const c = view.counted;
                        const holds = !c ? "" : c.more > 0 ? I18n.trFor("shelf", "%1 items").arg(c.folders + c.files + c.more) : I18n.trFor("shelf", "%1 folders, %2 files").arg(c.folders).arg(c.files);
                        const size = view.bytes >= 0 ? Parse.size(view.bytes) : view.bytes === -1 ? I18n.trFor("shelf", "Measuring…") : I18n.trFor("shelf", "Too large to measure in 5 s");
                        return [holds, size].filter(w => w).join(" · ");
                    }
                }

                // A font's sample, larger and larger, then its digits and a few accents
                Repeater {
                    model: view.form === "font" ? [Theme.fontSizeMedium, Theme.fontSizeXLarge, Theme.fontSizeXLarge * 1.6, Theme.fontSizeXLarge * 2.4] : []

                    StyledText {
                        required property real modelData

                        width: body.width
                        text: I18n.trFor("shelf", "The quick brown fox jumps over the lazy dog")
                        wrapMode: Text.Wrap
                        font.family: sample.family
                        font.styleName: sample.styleName
                        font.pixelSize: modelData
                        color: Theme.surfaceText
                    }
                }

                StyledText {
                    width: parent.width
                    visible: view.form === "font"
                    text: "0123456789  àâçéèêëîïôûüÿ ÀÇÉÑÜ ßæœø ¿¡ € & @"
                    wrapMode: Text.Wrap
                    font.family: sample.family
                    font.styleName: sample.styleName
                    font.pixelSize: Theme.fontSizeXLarge
                    color: Theme.surfaceText
                }

                // A file's first bytes: offsets, hex, text; wider than the pane, it scrolls sideways
                Flickable {
                    width: parent.width
                    height: dump.implicitHeight
                    visible: view.form === "binary" && view.hex !== ""
                    contentWidth: dump.implicitWidth
                    flickableDirection: Flickable.HorizontalFlick
                    boundsBehavior: Flickable.StopAtBounds
                    clip: true

                    StyledText {
                        id: dump

                        text: view.hex
                        isMonospace: true
                        wrapMode: Text.NoWrap
                        elide: Text.ElideNone
                        font.pixelSize: Theme.fontSizeSmall
                        color: Theme.surfaceText
                    }
                }

                // A folder's entries as the daemon read them (at most Files.js's cap)
                Repeater {
                    model: view.form === "folder" ? view.host?.face.listing?.entries ?? [] : []

                    Item {
                        id: entry

                        required property var modelData

                        width: body.width
                        height: Theme.buttonHeightS

                        DIcon {
                            id: mark

                            anchors.left: parent.left
                            anchors.verticalCenter: parent.verticalCenter
                            name: entry.modelData.folder ? "folder" : Actions.glyph[Actions.kindOf(entry.modelData.name)] ?? "draft"
                            size: Theme.iconSize - 4
                            color: Theme.primary
                        }

                        // A name may hold a newline: one line here all the same
                        StyledText {
                            anchors.left: mark.right
                            anchors.leftMargin: Theme.spacingS
                            anchors.right: weight.left
                            anchors.rightMargin: Theme.spacingS
                            anchors.verticalCenter: parent.verticalCenter
                            text: entry.modelData.name.replace(/[\n\r\t]/g, " ")
                            wrapMode: Text.NoWrap
                            elide: Text.ElideMiddle
                            font.pixelSize: Theme.fontSizeMedium
                            color: Theme.surfaceText
                        }

                        StyledText {
                            id: weight

                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            text: entry.modelData.folder ? "" : Parse.size(entry.modelData.size)
                            font.pixelSize: Theme.fontSizeSmall
                            color: Theme.surfaceVariantText
                        }
                    }
                }
            }
        }
    }
}
