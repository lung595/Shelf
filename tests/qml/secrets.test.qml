import QtQuick
import Quickshell.Wayland
import qs.Services
import "store"
import "core/Actions.js" as Actions

// store/Secrets.qml against a fake DMSService: a detected secret leaves DMS's history only when it is
// new and unpinned, lives in memory with its mask, expires on its deadline, goes back with "not
// sensitive", is held again with "mark sensitive", and its plain text reaches no request, row, property or toast on the way. The timer
// runs only while a secret is held. Made-up secrets only. Run with tests/qml/run.sh.
Item {
    id: h

    // Made-up: the right shape for Detect, never a real key
    readonly property string token: "ghp_" + "Ab1".repeat(12)
    readonly property string code: "482913"
    readonly property string password: "made-up pass phrase 7"
    readonly property int toastsBefore: ToastService.shown
    property string tokenId: ""

    QtObject {
        id: fake
        property var calls: []
        property bool fail: false
        function sendRequest(method, params, callback) {
            calls = calls.concat([{ method, params }]);
            callback(fail ? { error: "made-up failure" } : { result: { success: true } });
        }
    }
    Secrets {
        id: secrets
        service: fake
        loadRevision: 10
        otpSeconds: 0.3
    }

    // DMS's history as follow() and check() see it: newest first, the full text by getEntry
    QtObject {
        id: live
        signal clipboardStateUpdate(var data)
        property int revision: 20
        property var entries: []
        property var texts: ({})
        property var calls: []
        property bool refuse: false
        function sendRequest(method, params, callback) {
            calls = calls.concat([{ method, params }]);
            if (method === "clipboard.deleteEntry" && refuse)
                callback({ error: "made-up failure" });
            else if (method === "clipboard.getState")
                callback({ result: { revision } });
            else if (method === "clipboard.search")
                callback({ result: { entries: entries.slice(params.offset, params.offset + params.limit), total: entries.length, hasMore: false } });
            else if (method === "clipboard.getEntry")
                callback({ result: { id: params.id, data: Actions.toBase64(texts[params.id]) } });
            else {
                entries = entries.filter(e => e.id !== params.id);
                callback({ result: { success: true } });
            }
        }
        // A new copy lands in the history, then DMS says so
        function copied(id, text, extra) {
            texts[id] = text;
            entries = [Object.assign({ id, pinned: false, isImage: false, size: text.length, preview: "" }, extra ?? {})].concat(entries);
            clipboardStateUpdate({ revision: ++revision });
        }
        function deleted() {
            return calls.filter(c => c.method === "clipboard.deleteEntry").map(c => c.params.id);
        }
    }
    Secrets {
        id: followed
        service: live
        onReleased: h.released++
    }
    property int released: 0
    // DMS's socket, down when the plugin loads; once up, its backend restarts and counts from 0 again
    QtObject {
        id: down
        signal clipboardStateUpdate(var data)
        property bool isConnected: false
        property int revision: 30
        property var calls: []
        function sendRequest(method, params, callback) {
            calls = calls.concat([method]);
            if (!isConnected)
                callback({ error: "not connected to DMS socket" });
            else if (method === "clipboard.getState")
                callback({ result: { revision } });
            else
                callback({ result: { entries: [], total: 0, hasMore: false } });
        }
    }
    Secrets {
        id: late
        service: down
    }
    Tally {
        id: tally
    }

    // Everything a secret could leak through, outside the plain text it must hand out on purpose
    function leaks(secret, calls) {
        const rows = [];
        for (let i = 0; i < secrets.items.count; i++)
            rows.push(secrets.items.get(i));
        const props = ["otpSeconds", "otherSeconds", "neverOnDisk", "loadRevision", "armed", "nextId"].map(k => secrets[k]);
        return JSON.stringify([calls, rows, props]).includes(secret);
    }

    readonly property var steps: [() => {
            tally.check("idle: nothing held, the timer is off", [secrets.items.count, secrets.armed], [0, false]);
            tally.check("an entry present at load is kept in the history", secrets.catchEntry({ id: 1, pinned: false }, token, 10), false);
            tally.check("a pinned entry is kept in the history", secrets.catchEntry({ id: 2, pinned: true }, token, 11), false);
            tally.check("plain text is not caught", secrets.catchEntry({ id: 3, pinned: false }, "hello there", 11), false);
            tally.check("so no request went out", fake.calls.length, 0);
            fake.fail = true;
            secrets.catchEntry({ id: 4, pinned: false }, token, 11);
            tally.check("a failed delete keeps no copy", secrets.items.count, 0);
            fake.fail = false;
            fake.calls = [];
            tally.check("a new secret is caught", secrets.catchEntry({ id: 5, pinned: false }, token, 12), true);
            tally.check("it is deleted from DMS's history by id only", fake.calls, [{ method: "clipboard.deleteEntry", params: { id: 5 } }]);
            const row = secrets.items.get(0);
            h.tokenId = row.id;
            tally.check("the row holds the mask and the label, and no app when none is known", [row.type, row.label, row.masked, row.revealed, row.source, row.from], ["github", "GitHub token", "••••••••" + token.slice(-3), false, "5", ""]);
            tally.check("the deadline is five minutes away", Math.abs(row.deadline - Date.now() - 300000) < 2000, true);
            tally.check("the same entry caught twice is held once", [secrets.add(token, "github", 5), secrets.items.count], [h.tokenId, 1]);
            tally.check("plainOf hands the text out for a paste", secrets.plainOf(h.tokenId), token);
            secrets.add(code, "otp", "");
            tally.check("two secrets without a source are both held", secrets.add(code + "1", "otp") !== secrets.items.get(1).id && secrets.items.count === 3, true);
            secrets.forget(secrets.items.get(2).id);
            tally.check("a 2FA code is masked whole", secrets.items.get(1).masked, "••••••");
            tally.check("the timer runs while secrets are held", secrets.armed, true);
            tally.check("neither secret leaked", [leaks(token, fake.calls), leaks(code, fake.calls)], [false, false]);
        }, () => {
            tally.check("the 2FA code expired on its deadline", [secrets.items.count, secrets.items.get(0).id], [1, h.tokenId]);
            tally.check("its plain text is gone", secrets.plainOf("s1"), "");
            tally.check("the timer now aims at the token", secrets.armed, true);
            fake.calls = [];
            fake.fail = true;
            secrets.notSensitive(h.tokenId);
            tally.check("a failed store keeps the secret", secrets.plainOf(h.tokenId), token);
            fake.fail = false;
            fake.calls = [];
            tally.check("not sensitive is sent", secrets.notSensitive(h.tokenId), true);
            tally.check("it goes back to DMS's history as raw text", fake.calls, [{ method: "clipboard.store", params: { data: token, mimeType: "text/plain;charset=utf-8" } }]);
            tally.check("and is forgotten here; the timer stops", [secrets.items.count, secrets.plainOf(h.tokenId), secrets.armed], [0, "", false]);
            secrets.add(token, "github", 9);
            secrets.clear();
            tally.check("clear forgets everything and stops the timer", [secrets.items.count, secrets.armed, leaks(token, [])], [0, false, false]);

            // The row menu's "Mark sensitive" (lot 6), on a text marked not sensitive before
            let answer = null;
            fake.calls = [];
            fake.fail = true;
            secrets.markSensitive(21, token, ok => answer = ok);
            tally.check("mark sensitive: a failed delete keeps no copy", [answer, secrets.items.count], [false, 0]);
            fake.fail = false;
            fake.calls = [];
            tally.check("mark sensitive is sent", secrets.markSensitive(21, token, ok => answer = ok), true);
            tally.check("its entry leaves DMS's history by id only", fake.calls, [{ method: "clipboard.deleteEntry", params: { id: 21 } }]);
            tally.check("held like a caught one, with its source", [answer, secrets.items.count, secrets.items.get(0).type, secrets.items.get(0).source], [true, 1, "github", "21"]);
            secrets.clear();
            tally.check("no longer trusted: a new copy is caught again", secrets.catchEntry({ id: 22, pinned: false }, token, 13), true);
            secrets.clear();

            fake.calls = [];
            const held = secrets.hold(h.password);
            const row = secrets.items.get(0);
            tally.check("a text with no history entry is held as a password", [row.type, row.label, row.source, secrets.plainOf(held)], ["password", "Password", "", h.password]);
            tally.check("a 2FA code held that way keeps its short life", secrets.items.get(secrets.indexOf(secrets.hold(h.code))).type, "otp");
            tally.check("the same text held twice is held once", [secrets.hold(h.password), secrets.items.count], [held, 2]);
            tally.check("no request went out for it", fake.calls.length, 0);
            secrets.clear();
            tally.check("no toast was shown", ToastService.shown, h.toastsBefore);

            live.texts = { "7": h.token };
            live.entries = [{ id: 7, pinned: false, isImage: false, size: 40, preview: "" }];
            live.clipboardStateUpdate({ revision: 99 });
            tally.check("before follow() no change is read", live.calls.length, 0);
            followed.follow();
            tally.check("follow() reads the revision, then the newest entry", [followed.loadRevision, live.calls.map(c => c.method)], [20, ["clipboard.getState", "clipboard.search"]]);
            live.calls = [];
            live.clipboardStateUpdate({ revision: 20 });
            tally.check("the load revision itself reads nothing", live.calls.length, 0);
            live.clipboardStateUpdate({ revision: ++live.revision });
            tally.check("an entry present at load, a secret, is never deleted", [live.deleted(), followed.items.count, live.calls.some(c => c.method === "clipboard.getEntry")], [[], 0, false]);
            live.copied(8, h.token + "x", { pinned: true });
            tally.check("a pinned new entry is never deleted, nor read", [live.deleted(), live.calls.some(c => c.method === "clipboard.getEntry")], [[], false]);
            live.copied(9, h.token);
            tally.check("a new secret leaves the history and is held", [live.deleted(), followed.items.count, followed.items.get(0).label, followed.items.get(0).source], [[9], 1, "GitHub token", "9"]);
            live.copied(10, "made up words, nothing secret");
            tally.check("a new plain text stays", live.deleted(), [9]);
            live.copied(11, "", { isImage: true, size: 9 });
            tally.check("a picture is not read", live.calls.filter(c => c.method === "clipboard.getEntry").map(c => c.params.id), [9, 10]);
            followed.hold(h.password);
            live.copied(12, h.password);
            tally.check("a held password pasted back leaves the history too, still held once", [live.deleted(), followed.items.count], [[9, 12], 2]);
            live.copied(13, "big".repeat(30000));
            tally.check("a big entry is not read", live.calls.some(c => c.params.id === 13), false);
            tally.check("no request carries a secret", [JSON.stringify(live.calls).includes(h.token), JSON.stringify(live.calls).includes(h.password)], [false, false]);
            followed.notSensitive(followed.items.get(0).id);
            live.copied(14, h.token);
            tally.check("a secret called not sensitive comes back as a new entry and stays", [live.deleted(), followed.items.count], [[9, 12], 1]);
            followed.clear();

            // Pasted in its last moment: it outlives the paste's way back into the history
            const last = followed.hold(h.password);
            followed.items.setProperty(followed.indexOf(last), "deadline", Date.now() + 50);
            followed.aim();
            tally.check("a paste hands out the text", followed.pasteOf(last), h.password);

            late.follow();
            tally.check("follow() before DMS's socket is up gives up quietly", [late.loadRevision, down.calls], [null, ["clipboard.getState"]]);
            down.isConnected = true;
            tally.check("the socket up: it follows", [late.loadRevision, down.calls.slice(1)], [30, ["clipboard.getState", "clipboard.search"]]);
            down.calls = [];
            down.revision = 2;
            down.clipboardStateUpdate({ revision: 2 });
            tally.check("the backend restarted, its revision lower: it follows again", [late.loadRevision, down.calls], [2, ["clipboard.getState", "clipboard.search"]]);
            down.calls = [];
            down.revision = 3;
            down.clipboardStateUpdate({ revision: 3 });
            tally.check("and reads the next copy", down.calls, ["clipboard.search"]);
        }, () => {
            live.copied(15, h.password);
            tally.check("past its deadline, the pasted password still leaves the history", [live.deleted(), followed.items.count], [[9, 12, 15], 1]);
            followed.clear();
            // Never on disk off: a new secret stays in the history, but a held one pasted back never
            // lands there for good (a password manager's copy DMS itself never saved)
            followed.neverOnDisk = false;
            followed.hold(h.password);
            live.copied(16, h.password);
            live.copied(17, h.token);
            tally.check("Never on disk off: the held secret's echo still leaves, a new secret stays", [live.deleted(), followed.items.count], [[9, 12, 15, 16], 1]);
            followed.neverOnDisk = true;
            followed.clear();

            // What the feed leaves out, judged on the preview before the full text is read
            const fresh = text => ({ id: 18, pinned: false, isImage: false, size: text.length, preview: text });
            tally.check("a new secret not read yet is left out of the feed", followed.claims(fresh(h.token)), true);
            tally.check("a new plain text is shown", followed.claims(fresh("made up words")), false);
            tally.check("a new pinned secret is shown", followed.claims(Object.assign(fresh(h.token), { pinned: true })), false);
            tally.check("an entry read and kept is shown", followed.claims({ id: 17, pinned: false, isImage: false, size: 40, preview: h.token }), false);
            live.refuse = true;
            live.copied(18, h.token, { preview: h.token });
            tally.check("its delete refused: kept in the history, shown again", [followed.items.count, followed.claims(live.entries[0]), h.released], [0, false, 1]);
            live.refuse = false;
            live.copied(19, "made up words", { preview: "made up words" });
            tally.check("a plain text read changes nothing", h.released, 1);
        }, () => {
            // Ignore copies from: judged on the focused window's app id when DMS announces the copy
            const before = live.deleted().length;
            const gone = () => live.deleted().slice(before);
            ToplevelManager.activeToplevel = { appId: "org.keepassxc.KeePassXC" };
            live.copied(20, "made up words");
            tally.check("an empty list ignores no app", gone(), []);
            followed.ignoreApps = ["org.keepassxc.keepassxc"];
            tally.check("an ignored app's new copy is left out of the feed before it is read", followed.claims({ id: 21, pinned: false, isImage: false, size: 5, preview: "words" }), true);
            live.copied(21, "made up words");
            live.copied(22, "made-up picture", { isImage: true });
            live.copied(23, "made up pin", { pinned: true });
            tally.check("its copies leave, case aside, a picture too, unread and unheld; a pinned one stays", [gone(), followed.items.count, live.calls.some(c => c.method === "clipboard.getEntry" && c.params.id >= 21), h.released], [[21, 22], 0, false, 1]);
            ToplevelManager.activeToplevel = { appId: "kitty" };
            live.copied(24, "made up words");
            tally.check("another app's copy stays, and is shown", [gone(), followed.claims({ id: 25, pinned: false, isImage: false, size: 5, preview: "words" })], [[21, 22], false]);
            ToplevelManager.activeToplevel = { appId: "org.keepassxc.KeePassXC" };
            followed.notSensitive(followed.hold(h.token));
            live.copied(25, h.token, { preview: h.token });
            tally.check("a text put back by Not sensitive stays, even with an ignored app focused", gone(), [21, 22]);
            // The app a secret was copied in, by its name: a password manager's copy (hold), a caught one
            followed.ignoreApps = [];
            followed.clear();
            ToplevelManager.activeToplevel = { appId: "proton-pass" };
            const pass = followed.hold("hT7pVxa3QmK9dE4r", followed.focused());
            const dropped = followed.hold("zT7pVxa3QmK9dE4x");
            const at = id => followed.items.get(followed.indexOf(id));
            tally.check("a password manager's copy says its app and its last three characters; a dropped secret names no app", [at(pass).from, at(pass).masked, at(dropped).from], ["Proton Pass", "••••••••E4r", ""]);
            ToplevelManager.activeToplevel = { appId: "firefox" };
            live.copied(26, h.token.slice(0, -3) + "x7Q", { preview: "made up" });
            tally.check("a secret caught from the history says the app focused when it was copied", [followed.items.get(followed.items.count - 1).from, followed.items.get(followed.items.count - 1).masked], ["Firefox", "••••••••x7Q"]);
            ToplevelManager.activeToplevel = null;
            followed.clear();
        }]

    Timer {
        property int step: 0
        interval: 500
        running: true
        repeat: true
        onTriggered: step < h.steps.length ? h.steps[step++]() : (stop(), tally.finish())
    }
}
