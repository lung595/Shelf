import QtQuick
import qs.Services
import "store"

// store/Secrets.qml against a fake DMSService: a detected secret leaves DMS's history only when it is
// new and unpinned, lives in memory with its mask, expires on its deadline, goes back with "not
// sensitive", and its plain text reaches no request, row, property or toast on the way. The timer
// runs only while a secret is held. Made-up secrets only. Run with tests/qml/run.sh.
Item {
    id: h

    // Made-up: the right shape for Detect, never a real key
    readonly property string token: "ghp_" + "Ab1".repeat(12)
    readonly property string code: "482913"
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
            tally.check("the row holds the mask and the label", [row.type, row.label, row.masked, row.revealed, row.source], ["github", "GitHub token", "gh********b1", false, "5"]);
            tally.check("the deadline is five minutes away", Math.abs(row.deadline - Date.now() - 300000) < 2000, true);
            tally.check("the same entry caught twice is held once", [secrets.add(token, "github", 5), secrets.items.count], [h.tokenId, 1]);
            tally.check("plainOf hands the text out for a paste", secrets.plainOf(h.tokenId), token);
            secrets.add(code, "otp", "");
            tally.check("two secrets without a source are both held", secrets.add(code + "1", "otp") !== secrets.items.get(1).id && secrets.items.count === 3, true);
            secrets.forget(secrets.items.get(2).id);
            tally.check("a 2FA code is masked whole", secrets.items.get(1).masked, "******");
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
            tally.check("no toast was shown", ToastService.shown, h.toastsBefore);
        }]

    Timer {
        property int step: 0
        interval: 500
        running: true
        repeat: true
        onTriggered: step < h.steps.length ? h.steps[step++]() : (stop(), tally.finish())
    }
}
