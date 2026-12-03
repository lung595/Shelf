import QtQuick
import "run" as Run
import "core/Os.js" as Rules

// Which system an image holds (run/Os.qml), on a fake runner that plays stat, blkid, isoinfo,
// file, 7z, bsdtar and cat: the label and the files inside are asked without a mount, a missing
// tool passes to the next, what was found is kept under the path and the time the file last
// changed, and the file's name says until then. Made-up paths. Run with tests/qml/run.sh.
Item {
    id: h

    property var ran: []
    property var answers: ({})

    QtObject {
        id: fake

        // answers: program -> [exit code, stdout]; a program not listed fails to start (-1)
        function spawn(argv, on) {
            h.ran = h.ran.concat([argv]);
            const name = argv[0].slice(argv[0].lastIndexOf("/") + 1);
            const a = h.answers[argv[0]] ?? h.answers[name] ?? [-1, ""];
            if (a[1] !== "")
                on.stdout?.(a[1]);
            on.exit?.(a[0]);
            return {
                "kill": () => {}
            };
        }
    }

    Tally {
        id: tally
    }

    Component {
        id: maker

        Run.Os {
            tools: fake
        }
    }

    function count(program) {
        return h.ran.filter(a => a[0] === program).length;
    }

    Component.onCompleted: {
        try {
            const iso = "/d/Downloads/install.iso";
            h.answers = {
                "cat": [0, "NAME=\"Fedora Linux\"\nID=fedora\nLOGO=fedora-logo-icon\n"]
            };
            const os = maker.createObject(h);
            tally.check("the running system is read from os-release", [os.host.id, os.host.logo, h.ran[0]], ["fedora", "fedora-logo-icon", ["cat", "/etc/os-release"]]);
            tally.check("before any look, the file's name says", [os.of("/d/ubuntu-24.04-desktop-amd64.iso"), os.of(iso)], ["ubuntu", ""]);

            // blkid knows the label; nothing inside tells more
            h.answers = {
                "stat": [0, "1700000000"],
                "blkid": [0, "PVE"],
                "7z": [0, ""]
            };
            os.ask(iso);
            tally.check("the label names the system", os.of(iso), "proxmox");
            tally.check("the image is read, never mounted", h.ran.some(a => ["mount", "udisksctl", "sudo", "pkexec", "sh"].includes(a[0])), false);
            tally.check("every command names the path whole, once", h.ran.slice(1).every(a => a.filter(x => x === iso).length === 1), true);

            // Asked again unchanged: only its time is read
            const before = h.ran.length;
            os.ask(iso);
            tally.check("unchanged: only stat runs", h.ran.slice(before).map(a => a[0]), ["stat"]);

            // Changed since: looked at again; what is inside wins over the label
            h.answers = {
                "stat": [0, "1800000000"],
                "blkid": [0, "PVE"],
                "7z": [0, "Linux Mint 22 \"Wilma\" - Release amd64"]
            };
            os.ask(iso);
            tally.check("changed: read again, the inside wins", os.of(iso), "linuxmint");

            // No blkid, no isoinfo, no 7z: file and bsdtar answer
            const other = "/d/Downloads/other.iso";
            h.answers = {
                "stat": [0, "1"],
                "file": [0, "ISO 9660 CD-ROM filesystem data 'ARCH_202611' (bootable)"],
                "bsdtar": [1, ""]
            };
            os.ask(other);
            tally.check("a missing tool passes to the next", [os.of(other), count("isoinfo") > 0, count("file")], ["arch", true, 1]);

            // Nothing told: the name is all there is, and the look is not repeated
            const plain = "/d/Downloads/debian-12-netinst.iso";
            h.answers = {
                "stat": [0, "5"]
            };
            os.ask(plain);
            const after = h.ran.length;
            os.ask(plain);
            tally.check("nothing read: the name says, and it is not read twice", [os.of(plain), h.ran.slice(after).map(a => a[0])], ["debian", ["stat"]]);

            // A file that is gone, a path that is none
            h.answers = {};
            const n = h.ran.length;
            os.ask("/d/gone.iso");
            os.ask("");
            os.ask(undefined);
            tally.check("a file that is gone: stat alone, nothing kept", [h.ran.slice(n).map(a => a[0]), os.known["/d/gone.iso"] === undefined], [["stat"], true]);
        } catch (e) {
            tally.check("no exception", String(e), "");
        }
        tally.finish();
    }
}
