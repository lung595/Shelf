import QtQuick
import qs.Common
import ".."
import "../../core/Peek.js" as Peek
import "../../core/peek/Text.js" as Texts

// The Text family's preview (core/Peek.js loaded): a JSON or log file in Source's terminal card
// (ui/Source.qml), as a text file shows. JSON tidied by jq, or its raw start when jq cannot (not
// there, a file it does not parse, one past 1 MiB); a log's last 500 lines, opened at its end and
// numbered from their real line when wc counts them. stat first, then head and jq on stdin, or
// tail and wc, as core/peek/Text.js builds them; what still runs when the file changes is killed.
// The contract is ui/FilePreview.qml's (its kin Loader).
Item {
    id: view

    property var host: null
    readonly property bool covers: file !== null
    readonly property real natural: covers ? shown.item?.natural ?? 0 : 0
    property string fault: ""

    readonly property string path: host?.path ?? ""
    readonly property bool tail: covers && host.form === "log"
    // What Source shows: { path "" (its text is all there is to colour), name, key, text, size, cut,
    // first (the first line's number, 0 when unknown) }; null while it is read
    property var file: null
    // Source's card: a log opens at its end
    readonly property var card: shown.item ? flickOf(shown.item) : null

    Runs {
        id: runs

        tools: view.host ? view.host.tools : null
    }

    function flickOf(node) {
        for (const kid of node.children) {
            if (kid.contentY !== undefined && kid.flickableDirection !== undefined)
                return kid;
            const found = flickOf(kid);
            if (found)
                return found;
        }
        return null;
    }

    function load() {
        runs.stop();
        file = null;
        fault = "";
        if (path === "")
            return;
        const at = path, form = host.form, id = host.it.id, name = host.it.name || at;
        let said = "";
        runs.start(Peek.statArgv(at), {
            "stdout": line => said += line,
            "exit": code => {
                const st = code === 0 ? Peek.stamped(said) : null;
                if (!st)
                    return;
                const show = (text, cut, first) => file = {
                    "path": "",
                    "name": name,
                    "key": Peek.key(id, at, st.stamp, form, 0),
                    "text": text,
                    "size": st.size,
                    "cut": cut,
                    "first": first
                };
                if (form === "log")
                    log(at, st.size, show);
                else
                    json(at, st.size, show);
            }
        });
    }

    // A JSON file cut at 1 MiB cannot parse: its raw start shows, said cut
    function json(at, size, show) {
        let raw = "";
        runs.start(Texts.headArgv(at), {
            "chunks": true,
            "stdout": chunk => raw += chunk,
            "exit": code => {
                if (code !== 0)
                    return;
                if (size > Texts.most.json)
                    return show(raw, true, 1);
                // jq's answer past what the card shows is stopped, and said cut
                let out = "";
                let over = false;
                let run = null;
                run = runs.start(Texts.jqArgv(), {
                    "input": raw,
                    "chunks": true,
                    "stdout": chunk => {
                        out += chunk;
                        if (!over && out.length > Texts.most.tidy) {
                            over = true;
                            run?.kill();
                        }
                    },
                    "exit": code => code === 0 || over ? show(out, over, 1) : show(raw, false, 1)
                });
            }
        });
    }

    // Past 64 MiB wc would take too long for a number: the lines go unnumbered
    function log(at, size, show) {
        let out = "";
        runs.start(Texts.tailArgv(at), {
            "chunks": true,
            "stdout": chunk => out += chunk,
            "exit": code => {
                if (code !== 0)
                    return;
                const end = Texts.tail(out, size);
                if (size > Texts.most.counted)
                    return show(end.text, false, 0);
                let said = "";
                runs.start(Texts.wcArgv(at), {
                    "stdout": line => said += line,
                    "exit": code => show(end.text, false, code === 0 ? Texts.first(Texts.counted(said), end) : 0)
                });
            }
        });
    }

    onPathChanged: load()

    // Source empties its card for a new file, then fills it: the end is set once laid out
    Timer {
        id: settle

        interval: 0
        onTriggered: {
            if (view.tail && view.card)
                view.card.contentY = Math.max(0, view.card.contentHeight - view.card.height);
        }
    }

    Connections {
        target: shown.item

        function onLinesChanged() {
            settle.restart();
        }
    }

    Connections {
        target: view.card

        function onContentHeightChanged() {
            settle.restart();
        }
    }

    // Built while a file shows only: an empty Source would show the clipboard's row
    Loader {
        id: shown

        anchors.fill: parent
        active: view.covers

        sourceComponent: Source {
            face: view.host.face
            current: view.host.current
            file: view.file
            // A JSON file is edited as a code file is: a click on its card (never a log)
            editable: view.host.editable && !view.tail
            onAsked: at => view.host.asked(at)
            // Wide (Space), its counts stand down: the bars name the file and its size
            wide: view.host.face.previewing
        }
    }
}
