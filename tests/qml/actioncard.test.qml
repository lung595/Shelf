import QtQuick
import qs.Common
import "ui"

// ui/ActionCard.qml against a made-up face and daemon: running with a known share (percent and
// time left), with none (DMS's indeterminate ring, no percent, no time), a checksum that matches
// the copied hash and one that does not, a hash with nothing to compare, before and after, an
// error in plain words with its Details folded, and no card where no action ran.
// Made-up records only. Run with tests/qml/run.sh.
Item {
    id: h
    width: 420
    height: 600

    readonly property string sha: "0f".repeat(32)

    QtObject {
        id: daemon

        property bool mock: false
        property var details: ({})
        property var copied: []

        function copyHash(id) {
            copied = copied.concat([id]);
        }
    }

    QtObject {
        id: face

        property bool onShelf: true
        property var it: ({
                "id": "s1",
                "progress": 0
            })
        property var daemon: daemon
        property color accent: Theme.primary
    }

    ActionCard {
        id: card

        width: 400
        face: face
    }

    Tally {
        id: tally
    }

    // A child by its objectName
    function find(o, name) {
        if (o.objectName === name)
            return o;
        for (const child of o.children ?? []) {
            const hit = find(child, name);
            if (hit)
                return hit;
        }
        return null;
    }
    function shows(name) {
        const o = find(card, name);
        return o !== null && o.visible;
    }
    function text(name) {
        return find(card, name).text;
    }
    // What the visible lines of facts say, in order
    function facts() {
        const out = [];
        const walk = o => {
            if (!o.visible)
                return;
            if (o.label !== undefined && o.value !== undefined && o.value !== "")
                out.push((o.label !== "" ? o.label + ": " : "") + o.value);
            for (const child of o.children ?? [])
                walk(child);
        };
        walk(card);
        return out;
    }
    function record(fields) {
        return Object.assign({
            "id": "j1",
            "label": "Convert",
            "action": "convert",
            "choiceId": "webp",
            "choice": "WebP",
            "kind": "image",
            "tool": "ffmpeg",
            "commands": [["ffmpeg", "-i", "/made/up/a b.png", "/made/up/a b.webp"]],
            "started": Date.now() - 10000,
            "ended": 0,
            "log": [],
            "ok": false,
            "error": "",
            "hash": "",
            "algo": "",
            "verdict": "",
            "count": -1,
            "before": {},
            "after": {},
            "iso": null
        }, fields);
    }
    function show(rec, progress) {
        face.it = {
            "id": "s1",
            "progress": progress ?? 0
        };
        daemon.details = {
            "s1": rec
        };
    }

    Timer {
        running: true
        onTriggered: {
            try {
                h.steps();
            } catch (e) {
                tally.check("no exception", String(e), "");
            }
            tally.finish();
        }
    }

    function steps() {
        tally.check("no action ran: no card", card.visible, false);

        // Running, the share known: percent, time left, the wavy bar
        const run = record({});
        show(run, 0.5);
        card.now = run.started + 10000;
        tally.check("running: the action and its choice", [card.visible, text("cardTitle")], [true, "Convert · WebP"]);
        tally.check("running: percent and time left", [shows("cardProgress"), text("cardProgress"), shows("cardSpin")], [true, "50 %  ·  10 s left", false]);
        tally.check("running: no outcome yet, no time taken", [shows("cardDone"), shows("cardError"), facts()], [false, false, []]);

        // Running, no share told: DMS's indeterminate ring, no percent, no time
        show(record({}), -1);
        tally.check("indeterminate: the ring, no percent, no time left", [shows("cardSpin"), find(card, "cardSpin").indeterminate, shows("cardProgress")], [true, true, false]);

        // A checksum against the copied hash: a large check, the hash cut in the middle, Copy
        const sum = {
            "id": "j2",
            "label": "Checksum",
            "action": "checksum",
            "choiceId": "sha256",
            "choice": "SHA-256",
            "kind": "iso",
            "tool": "python3",
            "ended": Date.now(),
            "ok": true,
            "hash": h.sha,
            "algo": "sha256",
            "verdict": "identical"
        };
        show(record(sum));
        tally.check("match: the verdict with a check", [text("cardTitle"), shows("cardVerdict"), find(card, "cardVerdict").name, text("cardDone")], ["Checksum · SHA-256", true, "check_circle", "Checksum verified"]);
        tally.check("match: green", Qt.colorEqual(find(card, "cardDone").color, Theme.success), true);
        tally.check("the hash cut in the middle", [shows("cardHash"), text("cardHash")], [true, "0f0f0f0f…0f0f0f0f"]);
        find(card, "cardCopy").clicked();
        tally.check("Copy goes through the daemon, for the item shown", daemon.copied, ["s1"]);

        show(record(Object.assign({}, sum, {
            "id": "j3",
            "verdict": "different",
            "algo": "sha512",
            "hash": "3c".repeat(64)
        })));
        tally.check("mismatch: a cross, and the hash the copied one's length chose", [text("cardTitle"), find(card, "cardVerdict").name, text("cardDone"), Qt.colorEqual(find(card, "cardDone").color, Theme.error)], ["Checksum · SHA-512", "cancel", "Does not match", true]);

        show(record(Object.assign({}, sum, {
            "id": "j4",
            "verdict": "",
            "iso": {
                "label": "MADE_UP",
                "bootable": true,
                "date": "2026-10-31 12:05"
            }
        })));
        tally.check("nothing to compare: only the computed hash, no check", [shows("cardVerdict"), text("cardDone"), shows("cardHash")], [false, "SHA-256 computed", true]);
        tally.check("an ISO's facts", facts(), ["Volume label: MADE_UP", "Created: 2026-10-31 12:05", "Bootable"]);

        // Done: before and after, only what is known
        show(record({
            "id": "j5",
            "ended": Date.now(),
            "ok": true,
            "before": {
                "name": "a b.png",
                "size": 2097152
            },
            "after": {
                "name": "a b.webp",
                "size": 524288
            }
        }));
        tally.check("done: the outcome, then before and after", [text("cardDone"), facts()], ["Converted to WebP", ["Size: 2 MiB  →  512 KiB   −75 %", "File type: PNG  →  WEBP"]]);

        // An error in plain words; Details folded, the raw lines under it
        show(record({
            "id": "j6",
            "label": "Mount",
            "action": "mount",
            "choice": "Mount",
            "kind": "iso",
            "tool": "udisksctl",
            "commands": [["udisksctl", "loop-setup", "-f", "/made/up/a.iso"], ["udisksctl", "mount", "-b", "/dev/loop4"]],
            "ended": Date.now() - 1000,
            "started": Date.now() - 2400,
            "error": "The file is not a valid ISO image.",
            "log": ["Object loop4 is not a mountable filesystem."]
        }));
        tally.check("error: a plain sentence, no outcome", [text("cardTitle"), shows("cardError"), text("cardError"), shows("cardDone")], ["Mount", true, "The file is not a valid ISO image.", false]);
        tally.check("error: red", Qt.colorEqual(find(card, "cardError").color, Theme.error), true);
        tally.check("Details are folded at first", [shows("cardFold"), shows("cardDetails"), facts()], [true, false, []]);
        find(card, "cardFold").clicked();
        tally.check("unfolded: the tool, the time, each command as a list, stderr", facts(), ["Tool: udisksctl", "Time taken: 1.4 s", 'Command: ["udisksctl", "loop-setup", "-f", "/made/up/a.iso"]', '["udisksctl", "mount", "-b", "/dev/loop4"]', "Log: Object loop4 is not a mountable filesystem."]);
        show(record({
            "id": "j7",
            "ended": Date.now(),
            "ok": false,
            "error": "Cancelled."
        }));
        tally.check("another record folds them again", shows("cardDetails"), false);

        // No card for a clipboard row or a made-up one
        face.onShelf = false;
        tally.check("a clipboard row: no card", card.visible, false);
        face.onShelf = true;
        daemon.mock = true;
        tally.check("mock on: no card", card.visible, false);
    }
}
