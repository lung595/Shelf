import QtQuick
import qs.Common
import "ui"
import "core/Actions.js" as Actions
import "core/peek/Box.js" as Box

// The Box family's Space preview (ui/peek/BoxPeek.qml) on real store rows, with a fake runner in
// place of 7z, file, rpm, ar, sh, head and scripts/hash.py: narrow nothing of it runs; wide, an
// archive's entries come as a tree whose folders fold, with its count and unpacked size, over the
// plain preview; an ISO says its label and that it boots, and hashes on demand, the hash killed
// when the selection moves; an RPM, a .deb and a .flatpakref say their fields, an AppImage only
// what file says; an archive with encrypted names is said under the plain preview. Every path is
// last in its argv. Every file is made up and nothing is read. Run with tests/qml/run.sh.
Item {
    id: h
    width: 650
    height: 550

    // tools.spawn's stand-in: each run waits for the test to answer it
    property var runs: []
    property var killed: []
    readonly property var ours: ["7z", "file", "rpm", "ar", "sh", "head", "python3"]
    QtObject {
        id: fake
        function spawn(argv, on) {
            h.runs.push({
                "argv": argv,
                "on": on
            });
            return {
                "kill": () => h.killed.push(argv[0])
            };
        }
    }
    // Only the runs of the programs this view uses: the daemon asks run/Os.qml's own too
    function take() {
        const out = h.runs.filter(r => h.ours.includes(r.argv[0]));
        h.runs = [];
        return out;
    }
    function answer(run, out, code, err) {
        if (err && run.on.stderr)
            run.on.stderr(err);
        if (out !== "" && run.on.stdout)
            run.on.stdout(out);
        run.on.exit(code ?? 0);
    }
    function kills() {
        const out = h.killed;
        h.killed = [];
        return out;
    }

    property var ids: ({})
    function add(name) {
        const store = daemon.store;
        const id = store.newId();
        h.ids[name] = id;
        store.items.insert(0, Object.assign(store.row(id, Actions.kindOf(name), name, "/made/up/" + name, 3000, Date.now(), false, ""), {
            "src": ""
        }));
    }
    function pick(name) {
        face.select(daemon.store.indexOf(h.ids[name]));
    }
    function path(name) {
        return "/made/up/" + name;
    }

    ShelfDaemon {
        id: daemon
        mock: false
    }
    ShelfFace {
        id: face
        anchors.fill: parent
        daemon: daemon
    }
    Tally {
        id: tally
    }

    // children and data overlap: each item is visited once
    function walk(node, test, out, seen) {
        seen = seen ?? new Set();
        if (!node || seen.has(node))
            return out;
        seen.add(node);
        if (test(node))
            out.push(node);
        for (const kid of Array.from(node.children ?? []).concat(Array.from(node.data ?? [])))
            walk(kid, test, out, seen);
        return out;
    }
    function find(node, test) {
        return walk(node, test, [])[0] ?? null;
    }
    function box() {
        return find(face, o => o.covers !== undefined && o.facts !== undefined && o.rows !== undefined);
    }
    function lines() {
        return (box()?.facts?.lines ?? []).map(l => l.label + "=" + l.value);
    }
    property var hero: null

    readonly property string slt: "Path = top\nFolder = +\nSize = 0\n\nPath = top/b.txt\nSize = 10\n\nPath = top/sub/a.txt\nSize = 5\nEncrypted = +\n"

    readonly property var steps: [() => {
            h.hero = find(face, o => o.openable !== undefined && o.listing !== undefined);
            daemon.tab = "shelf";
            daemon.tools.runner = fake;
            daemon.files.runner = (argv, done) => {};
            daemon.store.runner = (argv, input, done) => {};
            daemon.tools.present = {
                "dnf": true,
                "7z": true,
                "file": true,
                "python3": true
            };
            ["pack.zip", "disk.iso", "hello.rpm", "hello.deb", "app.flatpakref", "tool.AppImage", "locked.7z"].forEach(n => h.add(n));
            pick("pack.zip");
        }, () => {
            tally.check("narrow, nothing of the view runs and the plain listing stays", [take().length, box()?.covers, hero.visible], [0, false, true]);
            face.previewing = true;
        }, () => {
            const list = take();
            tally.check("wide, 7z lists the archive, the path last after --", list.map(r => r.argv), [Box.listArgv(path("pack.zip"))]);
            answer(list[0], h.slt);
            tally.check("its tree covers the plain preview, the lone top folder open", [box().covers, hero.visible, box().rows.map(r => r.depth + r.name)], [true, false, ["0top", "1sub", "1b.txt"]]);
            tally.check("count, unpacked size and the encrypted entry said", [lines().slice(0, 2), box().facts.encrypted], [["Entries=3", "Unpacked=15 B"], true]);
            const sub = find(box(), o => o.modelData?.path === "top/sub" && o.width > 0);
            find(sub, o => o.cursorShape !== undefined && o.enabled !== undefined)?.clicked(null);
            tally.check("a click opens a folder", box().rows.map(r => r.name), ["top", "sub", "a.txt", "b.txt"]);
            pick("disk.iso");
        }, () => {
            const file = take();
            tally.check("an ISO: file -b, the path after --", file.map(r => r.argv), [Box.fileArgv(path("disk.iso"))]);
            answer(file[0], "ISO 9660 CD-ROM filesystem data (DOS/MBR boot sector) 'Fedora-WS-Live-43' (bootable)\n");
            tally.check("its label, that it boots, its size", lines(), ["Label=Fedora-WS-Live-43", "Boot=Bootable", "Size=2.9 KiB"]);
            find(box(), o => o.tooltipText === "Checksum" && o.iconName !== undefined)?.clicked();
            const hash = take();
            tally.check("Checksum runs the action's helper on the path, last", hash.map(r => r.argv), [["python3", "-I", daemon.jobs.script, path("disk.iso")]]);
            hash[0].on.stdout("P 42");
            tally.check("its progress shows", find(box(), o => o.text !== undefined && String(o.text).includes("42 %")) !== null, true);
            hash[0].on.stdout("sha256 " + "ab".repeat(32));
            hash[0].on.exit(0);
            tally.check("the hash is shown, copyable", [box().hash, find(box(), o => o.tooltipText === "Copy" && o.iconName !== undefined) !== null], ["ab".repeat(32), true]);
            find(box(), o => o.tooltipText === "Copy" && o.iconName !== undefined).clicked();
            box().hash = "";
            box().checksum();
            take();
            pick("hello.rpm");
        }, () => {
            tally.check("moving on kills the hash still going", kills(), ["python3"]);
            const info = take();
            tally.check("an RPM: rpm -qip, the path after --", info.map(r => r.argv), [Box.rpmInfoArgv(path("hello.rpm"))]);
            answer(info[0], "Name        : hello\nVersion     : 2.12\nRelease     : 1\nArchitecture: x86_64\nSize        : 5817\nLicense     : GPL\nURL         : https://example.org\nSummary     : Says hi\n");
            tally.check("its fields", lines(), ["Name=hello", "Version=2.12", "Release=1", "Architecture=x86_64", "Summary=Says hi", "Installed size=5.7 KiB", "License=GPL", "Website=https://example.org", "Size=2.9 KiB"]);
            const files = take();
            tally.check("then its files, rpm -qlp", files.map(r => r.argv), [Box.rpmFilesArgv(path("hello.rpm"))]);
            answer(files[0], "/usr/bin/hello\n/usr/share/doc/hello\n");
            tally.check("listed", box().rows.map(r => r.name), ["/usr/bin/hello", "/usr/share/doc/hello"]);
            pick("hello.deb");
        }, () => {
            const ar = take();
            tally.check("a .deb: ar t, the path after --", ar.map(r => r.argv), [Box.arArgv(path("hello.deb"))]);
            answer(ar[0], "debian-binary\ncontrol.tar.zst\ndata.tar.zst\n");
            const sh = take();
            tally.check("then ar p into tar, through sh's parameters", sh.map(r => r.argv), [Box.debArgv(path("hello.deb"), "control.tar.zst", "--zstd")]);
            answer(sh[0], "Package: hello\nVersion: 1.0\nArchitecture: amd64\nDepends: libc6\nDescription: says hi\n longer\n", 2);
            tally.check("its control fields, tar's exit for the other name aside", lines(), ["Name=hello", "Version=1.0", "Architecture=amd64", "Summary=says hi", "Depends on=libc6", "Size=2.9 KiB"]);
            pick("app.flatpakref");
        }, () => {
            const head = take();
            tally.check("a .flatpakref: its first 16 KiB by head", head.map(r => r.argv), [Box.headArgv(path("app.flatpakref"))]);
            answer(head[0], "[Flatpak Ref]\nName=org.example.App\nBranch=stable\nTitle=Example\nUrl=https://dl.example.org/repo/\n");
            tally.check("its keys", lines(), ["Application=org.example.App", "Branch=stable", "Title=Example", "Repository=https://dl.example.org/repo/", "Size=2.9 KiB"]);
            pick("tool.AppImage");
        }, () => {
            const file = take();
            tally.check("an AppImage: only file -b, never run", file.map(r => r.argv), [Box.fileArgv(path("tool.AppImage"))]);
            answer(file[0], "ELF 64-bit LSB executable, x86-64\n");
            tally.check("what file says", lines(), ["Type=ELF 64-bit LSB executable, x86-64", "Size=2.9 KiB"]);
            pick("locked.7z");
        }, () => {
            const list = take();
            answer(list[0], "", 2, "ERROR: locked.7z\nCan not open encrypted archive. Wrong password?");
            tally.check("encrypted names: said, the plain preview kept", [box().covers, box().fault, hero.visible], [false, "This archive is encrypted: even its names are hidden", true]);
            face.previewing = false;
        }, () => {
            tally.check("Space let go: nothing runs, nothing covers", [take().length, box().covers, box().fault], [0, false, ""]);
        }]

    Timer {
        property int step: 0
        interval: 700
        running: true
        repeat: true
        onTriggered: step < h.steps.length ? h.steps[step++]() : (stop(), tally.finish())
    }
}
