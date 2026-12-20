import QtQuick
import qs.Common
import qs.Services
import "run"

// run/Activity.qml: one Island activity per kind of work, published by one Timer that runs only
// while an activity shows, a generic title, Cancel back to the kind's source, a short word when a
// kind ends, and nothing at all in private mode. Run with tests/qml/run.sh.
Item {
    id: h

    property var job: null
    property int cancels: 0
    property int failures: 0

    function entry(id) {
        return IslandActivityService.entries.find(e => e.source === "shelf" && e.id === id) ?? null;
    }

    Tally {
        id: tally
    }

    Activity {
        id: act

        sources: ({
                "convert": {
                    "summary": () => h.job,
                    "cancel": () => h.cancels++,
                    "failedSince": since => h.failures
                }
            })
    }

    Component.onCompleted: {
        try {
            IslandActivityService.reset();
            act.publish();
            tally.check("idle: nothing shown, the Timer stopped", [IslandActivityService.entries.length, act.tick.running], [0, false]);
            h.job = { "title": "Converting", "count": 2, "progress": 0.42 };
            act.poke();
            const e = entry("convert");
            tally.check("a job runs: one activity for its kind, kept while it runs, with its mean progress and count", [e?.title, e?.persistent, e?.progress, e?.value, e?.subtitle, e?.icon, act.tick.running], ["Converting", true, 0.42, "42 %", "2 running", "autorenew", true]);
            tally.check("…announced once, then updated quietly", [e?.announce, (act.publish(), entry("convert").announce)], [true, false]);
            tally.check("…with a Cancel that reaches the kind's source", [e?.actions.map(a => [a.id, a.role]), (IslandActivityService.invoke("shelf", "convert", "cancel"), h.cancels)], [[["cancel", "destructive"]], 1]);
            IslandActivityService.invoke("someone-else", "convert", "cancel");
            tally.check("another plugin's action is not ours", h.cancels, 1);
            act.hidden = true;
            tally.check("private mode: taken back, the Timer stopped", [entry("convert"), act.tick.running], [null, false]);
            act.hidden = false;
            tally.check("private mode over: shown again", entry("convert")?.title, "Converting");
            h.job = null;
            act.publish();
            tally.check("it ends: the activity goes, a short Done shows, the Timer stops", [entry("convert"), entry("convert-end")?.subtitle, entry("convert-end")?.persistent, act.tick.running], [null, "Done", false, false]);
            h.job = { "title": "Converting", "count": 1, "progress": -1 };
            h.failures = 1;
            act.poke();
            tally.check("one job, progress unknown: no count, no value", [entry("convert")?.subtitle, entry("convert")?.value, entry("convert")?.progress], ["", "", -1]);
            h.job = null;
            act.publish();
            tally.check("ended with a failure: said as an error", [entry("convert-end")?.subtitle, entry("convert-end")?.severity], ["Failed", "error"]);
        } catch (err) {
            tally.check("no exception", String(err), "");
        }
        tally.finish();
    }
}
