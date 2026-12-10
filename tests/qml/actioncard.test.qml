import QtQuick
import qs.Common
import "ui"

// ui/ActionCard.qml against a made-up face and daemon: running with a known share (percent and
// time left), with none (DMS's indeterminate ring, no percent, no time), a checksum that matches
// the copied hash and one that does not, a hash with nothing to compare, before and after, an
// error in plain words with its Details folded (a long log scrolls in the room the pane has), a
// USB drive's line in a short pane, the pane's figures on the card's grid, the foot's buttons in
// each state of a write (Cancel, Verify, Flash again) and in a narrow card, a cancel said in
// grey, a long error cut, and no card where no action ran.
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

        property var picked: []
        property var verified: []
        // The shelf's store, as far as the card asks: where a row is
        property var store: ({
                "indexOf": id => id === "s1" ? 3 : -1
            })

        function copyHash(id) {
            copied = copied.concat([id]);
        }
        function flashPick(index) {
            picked = picked.concat([index]);
        }
        function flashVerify(id) {
            verified = verified.concat([id]);
        }
        function flashCancel(id) {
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
        // The panel surface's corner, as ShelfFace gives it
        property real bend: Theme.cornerRadiusL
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
    // A positioner lays out when the scene is polished: now, the inner ones first
    function settle(o) {
        for (const child of o.children ?? [])
            settle(child);
        if (o.forceLayout)
            o.forceLayout();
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
        tally.check("the card's corner is the panel surface's", find(card, "cardSurface").radius, face.bend);
        tally.check("running: percent and time left", [shows("cardProgress"), text("cardProgress"), shows("cardSpin")], [true, "50 % · 10 s left", false]);
        tally.check("running: no outcome yet, no time taken", [shows("cardDone"), shows("cardError"), facts()], [false, false, []]);

        // Running, no share told: DMS's indeterminate ring, no percent, no time
        show(record({}), -1);
        tally.check("indeterminate: the ring, no percent, no time left", [shows("cardSpin"), find(card, "cardSpin").indeterminate, shows("cardProgress")], [true, true, false]);
        // The ring's track and wave stay inside its box: DMS's 4 px track spilled past a 2 px line
        const spin = find(card, "cardSpin");
        const edge = (Math.min(spin.width, spin.height) - spin.strokeWidth) / 2 + Math.max(spin.strokeWidth, spin.trackStrokeWidth) / 2;
        tally.check("indeterminate: the ring fits its box, a wave no taller than M3's", [edge <= Math.min(spin.width, spin.height) / 2, spin.maxWaveAmplitude <= 0.4 * spin.strokeWidth], [true, true]);

        // A checksum against the copied hash: a filled check, the hash in its well, Copy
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
        tally.check("match: the verdict with a check, alone: it says it all", [shows("cardTitle"), shows("cardVerdict"), find(card, "cardVerdict").name, text("cardDone")], [false, true, "check", "Checksum verified"]);
        tally.check("match: green, its badge filled", [Qt.colorEqual(find(card, "cardDone").color, Theme.success), Qt.colorEqual(find(card, "cardBadge").color, Theme.success)], [true, true]);
        const hash = find(card, "cardHash");
        tally.check("the whole hash on one line, cut in the middle where it does not fit", [shows("cardHash"), hash.text, hash.elide === Text.ElideMiddle, hash.lineCount, hash.truncated], [true, h.sha, true, 1, true]);
        const copy = find(card, "cardCopy");
        tally.check("Copy stays inside the hash's well, beside the hash", [copy.x >= hash.x + hash.width, copy.x + copy.width <= copy.parent.width], [true, true]);
        find(card, "cardCopy").clicked();
        tally.check("Copy goes through the daemon, for the item shown", daemon.copied, ["s1"]);

        show(record(Object.assign({}, sum, {
            "id": "j3",
            "verdict": "different",
            "algo": "sha512",
            "hash": "3c".repeat(64)
        })));
        tally.check("mismatch: a cross, and the hash the copied one's length chose", [shows("cardTitle"), find(card, "cardVerdict").name, text("cardDone"), Qt.colorEqual(find(card, "cardDone").color, Theme.error)], [false, "close", "Does not match", true]);

        show(record(Object.assign({}, sum, {
            "id": "j4",
            "verdict": "",
            "iso": {
                "label": "MADE_UP",
                "bootable": true,
                "date": "2026-10-31 12:05"
            }
        })));
        tally.check("nothing to compare: only the computed hash, quiet words, the badge every outcome wears", [Qt.colorEqual(find(card, "cardBadge").color, Theme.success), Qt.colorEqual(find(card, "cardDone").color, Theme.surfaceText), text("cardDone"), shows("cardHash")], [true, true, "SHA-256 computed", true]);
        tally.check("an ISO's facts", facts(), ["Volume label: MADE_UP", "Created: 2026-10-31 12:05", "Bootable: Yes"]);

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
        tally.check("done: the outcome, then before and after", [text("cardDone"), facts()], ["Converted to WebP", ["Size: 2 MiB  →  512 KiB", "File type: PNG  →  WEBP"]]);
        const gain = find(card, "cardGain");
        const done = find(card, "cardDone");
        tally.check("the share it lost: a green pill at the head's end, clear of the outcome", [shows("cardGain"), gain.children[0].text, Qt.colorEqual(gain.ink, Theme.success), done.x + done.width <= gain.x], [true, "−75\u00a0%", true, true]);
        // The pane's figures stand first on the card's grid; one the card tells already is not said twice
        card.stats = [["512 KiB", "size"], ["640 × 480", "pixels"]];
        tally.check("the pane's figures on the card's grid, the size said once", facts(), ["Pixels: 640 × 480", "Size: 2 MiB  →  512 KiB", "File type: PNG  →  WEBP"]);
        tally.check("nothing to do next: the tool and its time in the foot, beside the fold", [shows("cardTool"), /^ffmpeg · /.test(text("cardTool")), shows("cardFold"), find(card, "cardFold").text], [true, true, true, "Details"]);
        card.stats = [];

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
        tally.check("unfolded: each command as a list, stderr; the tool and the time stay in the foot", [facts(), text("cardTool"), shows("cardToolMore")], [['Command: ["udisksctl", "loop-setup", "-f", "/made/up/a.iso"]', '["udisksctl", "mount", "-b", "/dev/loop4"]', "Log: Object loop4 is not a mountable filesystem."], "udisksctl · 1.4 s", false]);
        show(record({
            "id": "j7",
            "ended": Date.now(),
            "ok": false,
            "error": "Cancelled."
        }));
        tally.check("another record folds them again", shows("cardDetails"), false);

        // The user's own Cancel is no failure: grey, not red
        show(record({
            "id": "j7b",
            "ended": Date.now(),
            "ok": false,
            "cancelled": true,
            "error": "Cancelled."
        }));
        tally.check("cancelled: said in grey, its badge quiet", [find(card, "cardVerdict").name, Qt.colorEqual(find(card, "cardError").color, Theme.surfaceText), Qt.colorEqual(find(card, "cardBadge").color, Theme.error)], ["block", true, false]);

        // A long error keeps to six lines; whole under Details
        const long = "The drive is not the one you chose any more: it was unplugged, swapped or changed. Nothing was written. ".repeat(6).trim();
        show(record({
            "id": "j7c",
            "ended": Date.now(),
            "error": long
        }));
        const wrong = find(card, "cardError");
        tally.check("a long error: six lines, cut, its badge at its first lines", [wrong.lineCount, wrong.truncated, facts(), find(card, "cardBadge").y], [6, true, [], 0]);
        find(card, "cardFold").clicked();
        tally.check("unfolded: the error whole, first", facts()[0], long);

        // A long log in a pane with little room: the Details scroll, the card stays in the room
        card.room = 300;
        show(record({
            "id": "j8",
            "ended": Date.now(),
            "error": "Cancelled.",
            "log": Array.from({
                "length": 40
            }, (_, i) => "line " + i)
        }));
        find(card, "cardFold").clicked();
        tally.check("a long log scrolls inside the room the pane has", [card.height <= 300, facts().length > 40], [true, true]);
        card.room = Infinity;

        // A write to a USB drive: its line in the card, under Details once done in a short pane
        const usb = {
            "id": "j9",
            "label": "Verify",
            "action": "",
            "choiceId": "verify",
            "choice": "Verify",
            "ended": Date.now(),
            "ok": true,
            "hash": h.sha,
            "verdict": "identical",
            "flash": {
                "drive": "Made Up Stick · 14 GiB · /dev/sdz",
                "speed": "",
                "left": -1
            }
        };
        show(record(usb));
        tally.check("a drive: its line, whole, under the hash; found identical, nothing to do next: Verify again in the hash's well", [find(card, "cardDrive").value, shows("cardDrive"), shows("cardVerify"), shows("cardReread"), shows("cardAgain"), shows("cardCancel"), shows("cardTitle")], ["Made Up Stick · 14 GiB · /dev/sdz", true, false, true, false, false, false]);
        const reread = find(card, "cardReread");
        const well = find(card, "cardHash");
        tally.check("it stands between the hash and its copy", [well.x + well.width <= reread.x, reread.x + reread.width <= find(card, "cardCopy").x], [true, true]);
        reread.clicked();
        tally.check("Verify goes through the daemon, for the item shown", daemon.verified, ["s1"]);
        show(record(Object.assign({}, usb, {
            "id": "j9b",
            "verdict": "different"
        })));
        tally.check("found different: Flash again, filled, and Verify", [shows("cardAgain"), find(card, "cardAgain").variant, shows("cardVerify"), find(card, "cardVerify").variant], [true, "filled", true, "outlined"]);
        find(card, "cardAgain").clicked();
        tally.check("Flash again lists the drives for the row shown", daemon.picked, [3]);
        // The foot: the fold always with its word; beside the buttons where all fits, under
        // them where it does not; nothing overlaps, nothing leaves the card
        const foot = find(card, "cardFoot");
        const fold = find(card, "cardFold");
        const laid = () => {
            const verify = find(card, "cardVerify");
            const again = find(card, "cardAgain");
            settle(foot);
            const end = verify.mapToItem(foot, verify.width, verify.height);
            return [foot.split, fold.text, shows("cardFold"), again.iconName !== "", verify.iconName !== "", verify.y === again.y, foot.split ? end.y <= fold.y : end.x <= fold.x, end.x <= foot.width, fold.x + fold.width <= foot.width + Theme.spacingXS, fold.y + fold.height <= foot.height];
        };
        tally.check("a wide card: both buttons whole with their icons, the fold beside them", laid(), [false, "Details", true, true, true, true, true, true, true, true]);
        tally.check("its line is the buttons': the tool and its time are the Details' first line", [shows("cardTool"), find(card, "cardToolMore").text], [false, text("cardTool")]);
        card.width = 242;
        tally.check("a narrower card: the fold under the buttons, with the tool; both buttons bare, as one group, never an icon alone", [laid(), shows("cardTool"), find(card, "cardVerify").text, find(card, "cardAgain").text], [[true, "Details", true, false, false, true, true, true, true, true], true, "Verify", "Flash again"]);
        card.width = 150;
        tally.check("too narrow for both on a line: the second under the first, whole", [laid().slice(5), find(card, "cardVerify").y > 0], [[false, true, true, true, true], true]);
        card.width = 220;
        card.width = 400;
        show(record(Object.assign({}, usb, {
            "id": "j9c",
            "choiceId": "flash",
            "hash": "",
            "verdict": ""
        })));
        tally.check("written: Verify is the next thing to do, filled", [shows("cardVerify"), find(card, "cardVerify").variant, shows("cardAgain")], [true, "filled", false]);
        show(record(Object.assign({}, usb, {
            "id": "j9d",
            "choiceId": "flash",
            "ok": false,
            "error": "The drive reported an I/O error.",
            "hash": "",
            "verdict": ""
        })));
        tally.check("a write that failed is no dead end: Flash again, no Verify", [shows("cardAgain"), shows("cardVerify"), shows("cardError")], [true, false, true]);
        show(record(Object.assign({}, usb, {
            "id": "j9e",
            "ok": false,
            "error": "The drive could not be read.",
            "hash": "",
            "verdict": ""
        })));
        tally.check("a Verify that failed: Retry, filled", [shows("cardVerify"), find(card, "cardVerify").variant, find(card, "cardVerify").text, shows("cardAgain"), shows("cardReread")], [true, "filled", "Retry", false, false]);
        show(record(usb));
        tally.check("its size and its path never break", find(card, "cardDrive").text, "Made Up Stick\u00a0· 14\u00a0GiB\u00a0· /\u2060dev/\u2060sdz");
        // Named apart: the name, then its size and device, dimmer; beside it where they fit,
        // on the next line where they do not, never broken inside
        const named = Object.assign({}, usb, {
            "flash": Object.assign({}, usb.flash, {
                "drive": "Made Up Stick With A Long Name 3.0 · 14 GiB · /dev/sdz",
                "name": "Made Up Stick With A Long Name 3.0",
                "path": "/dev/sdz"
            })
        });
        show(record(named));
        const line = find(card, "cardDrive");
        const keys = card.keys;
        tally.check("a drive named apart: its name, then the rest beside it", [line.text, line.tail, line.abreast, line.height < Theme.fontSizeSmall * 2], ["Made Up Stick With A Long Name 3.0", "14 GiB · /dev/sdz", true, true]);
        card.width = 220;
        settle(line);
        tally.check("a narrow card: the rest on its own line, under the name", [line.abreast, line.children[1].children[1].x, line.children[1].children[1].y > 0], [false, 0, true]);
        card.width = 400;
        show(record(Object.assign({}, named, {
            "id": "j9f",
            "choiceId": "flash",
            "hash": "",
            "verdict": ""
        })));
        tally.check("one column of words from a write to its Verify", card.keys, keys);
        show(record(usb));
        card.tight = true;
        card.stats = [["2 GiB", "size"]];
        const drive = find(card, "cardDrive");
        settle(drive);
        tally.check("a short pane: the drive on one line, the size under Details", [shows("cardDrive"), drive.oneLine, drive.height < Theme.fontSizeSmall * 2, facts()], [true, true, true, ["Drive: Made Up Stick · 14 GiB · /dev/sdz"]]);
        find(card, "cardFold").clicked();
        tally.check("unfolded: the size and the drive whole, on the card's one column", [facts().slice(1, 3), shows("cardReread")], [["Size: 2 GiB", "Drive: Made Up Stick · 14 GiB · /dev/sdz"], true]);
        // A short pane: every button bare; two lines of foot, or a failure to tell, and the
        // drive waits under Details
        show(record(Object.assign({}, usb, {
            "id": "j9g",
            "verdict": "different"
        })));
        card.width = 242;
        settle(card);
        tally.check("a short pane, found different: the buttons bare, the fold under them, the drive under Details", [find(card, "cardAgain").iconName, find(card, "cardVerify").iconName, find(card, "cardFoot").split, shows("cardDrive"), facts()], ["", "", true, false, []]);
        find(card, "cardFold").clicked();
        tally.check("unfolded: the drive whole", facts().slice(0, 2), ["Size: 2 GiB", "Drive: Made Up Stick · 14 GiB · /dev/sdz"]);
        show(record(Object.assign({}, usb, {
            "id": "j9h",
            "choiceId": "flash",
            "ok": false,
            "error": "The drive reported an I/O error.",
            "hash": "",
            "verdict": ""
        })));
        settle(card);
        tally.check("a short pane, a write that failed: Flash again bare beside the fold, no line for the drive", [find(card, "cardAgain").iconName, find(card, "cardFoot").split, shows("cardFold"), shows("cardDrive")], ["", false, true, false]);
        card.width = 400;
        card.stats = [];
        show(record(Object.assign({}, usb, {
            "id": "j10",
            "ended": 0,
            "ok": false,
            "hash": "",
            "verdict": ""
        })), 0.4);
        tally.check("while it runs the drive stays in sight, short pane or not; Cancel alone", [shows("cardDrive"), shows("cardCancel"), shows("cardVerify"), shows("cardAgain")], [true, true, false, false]);
        show(record(Object.assign({}, usb, {
            "id": "j11",
            "ended": 0,
            "ok": false,
            "hash": "",
            "verdict": "",
            "flash": Object.assign({}, usb.flash, {
                "speed": "76 MiB/s",
                "name": "Made Up Stick",
                "path": "/dev/sdz"
            })
        })), 0.4);
        settle(drive);
        tally.check("a short pane: the speed at the head's end, the drive's name and device", [shows("cardPace"), text("cardPace"), shows("cardSpeed"), find(card, "cardDrive").text, find(card, "cardDrive").tail, find(card, "cardDrive").height < Theme.fontSizeSmall * 2], [true, "76 MiB/s", false, "Made Up Stick", "/dev/sdz", true]);
        card.tight = false;
        tally.check("room again: the speed on its own line", [shows("cardPace"), shows("cardSpeed")], [false, true]);
        card.tight = true;
        card.tight = false;

        // No card for a clipboard row or a made-up one
        face.onShelf = false;
        tally.check("a clipboard row: no card", card.visible, false);
        face.onShelf = true;
        daemon.mock = true;
        tally.check("mock on: no card", card.visible, false);
    }
}
