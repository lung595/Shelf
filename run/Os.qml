import QtQuick
import "../core/Os.js" as Rules

// Which system an image holds, and which one runs here, for the logo the face draws
// (ui/OsLogo.qml). An image is never mounted: its volume label is read by blkid (or isoinfo, or
// file), the few files that name its system by 7z (or bsdtar, or isoinfo) straight to stdout,
// each tool tried in turn so a missing one costs nothing. core/Os.js turns that into an id as
// /etc/os-release writes one, tested there. What was found is kept in memory under the file's
// path and the time it last changed; until it answers, and for an image nothing could be read
// of, the file's name says. Everything is started through tools.spawn, so tests play the tools.
QtObject {
    id: root

    required property var tools                  // run/Tools.qml
    // The running system, from /etc/os-release: { id, like, logo }
    property var host: Rules.release("")
    // path -> { key, id }: key is Rules.key (path and mtime), id "" when nothing told
    property var known: ({})
    // The images being looked at, so a row drawn twice asks once
    property var asking: ({})

    // The system the image at path holds, "" when unknown
    function of(path) {
        const k = known[path];
        return k && k.id !== "" ? k.id : Rules.detect({
            "name": path
        });
    }

    // Looks at the image unless it has not changed since the last look
    function ask(path) {
        if (typeof path !== "string" || !path.startsWith("/") || asking[path])
            return;
        asking[path] = true;
        read(Rules.stamp(path), (code, out) => {
            const key = code === 0 ? Rules.key(path, out) : "";
            if (key === "" || known[path]?.key === key)
                return delete asking[path];
            first(Rules.labels(path), 0, (tool, text) => Rules.label(tool, text), label => first(Rules.insides(path), 0, (tool, text) => text.trim(), inside => {
                    delete asking[path];
                    known = Object.assign({}, known, {
                        [path]: {
                            key,
                            "id": Rules.detect({
                                inside,
                                label,
                                "name": path
                            })
                        }
                    });
                }));
        });
    }

    // The commands in turn until one answers something: done(what it said), "" when none did
    function first(list, k, said, done) {
        if (k >= list.length)
            return done("");
        const tool = list[k][0].slice(list[k][0].lastIndexOf("/") + 1);
        read(list[k], (code, out) => {
            const got = code === 0 ? said(tool, out) : "";
            got !== "" ? done(got) : first(list, k + 1, said, done);
        });
    }

    function read(argv, done) {
        let text = "";
        tools.spawn(argv, {
            "stdout": t => text += t + "\n",
            "exit": code => done(code, text)
        });
    }

    // One read through the runner the tests fake, not a FileView: nothing is kept or watched
    Component.onCompleted: read(["cat", "/etc/os-release"], (code, out) => {
        if (code === 0)
            host = Rules.release(out);
    })
}
