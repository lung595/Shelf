import QtQuick
import qs.Services
import "run"
import "." as Plugin

// ShelfLauncher.qml with run/Activity.qml: the jobs that run are cards in DMS's launcher, one per
// kind, read from DMS's shared variables; the launcher is asked to rebuild only when a kind comes
// or goes; a card's Cancel reaches the kind's source. Run with tests/qml/run.sh.
Item {
    id: h

    property var job: null
    property int cancels: 0

    Tally {
        id: tally
    }

    Activity {
        id: act

        sources: ({
                "convert": {
                    "summary": () => h.job,
                    "cancel": () => h.cancels++
                }
            })
    }

    Plugin.ShelfLauncher {
        id: launcher
    }

    Loader {
        id: card

        sourceComponent: launcher.sectionCard
        onLoaded: item.launcherItem = launcher.getSectionItems("")[0]
        active: false
    }

    Component.onCompleted: {
        try {
            IslandActivityService.reset();
            tally.check("nothing runs: no card", launcher.getSectionItems(""), []);
            const before = PluginService.updates;
            h.job = { "title": "Converting", "count": 2, "progress": 0.25 };
            act.poke();
            tally.check("a job runs: one card for its kind, its generic title and count", launcher.getSectionItems("").map(i => [i.id, i.name, i.comment, i.icon]), [["shelf-convert", "Converting", "2 running", "material:autorenew"]]);
            tally.check("the launcher is asked to rebuild once", PluginService.updates - before, 1);
            h.job = { "title": "Converting", "count": 2, "progress": 0.5 };
            act.publish();
            tally.check("progress only: no rebuild, the shared value moves", [PluginService.updates - before, launcher.jobs[0].progress], [1, 0.5]);
            tally.check("the same cards under the trigger", launcher.getItems("shelf").length, 1);
            card.active = true;
            tally.check("the card shows the work, its share and Cancel", [card.item.job.title, card.item.job.progress, card.item.job.cancel], ["Converting", 0.5, true]);
            IslandActivityService.invoke("shelf", card.item.launcherItem.kind, "cancel");
            tally.check("its Cancel reaches the kind's source", h.cancels, 1);
            card.active = false;
            h.job = null;
            act.publish();
            tally.check("it ends: no card, one more rebuild", [launcher.getSectionItems(""), PluginService.updates - before], [[], 2]);
        } catch (err) {
            tally.check("no exception", String(err), "");
        }
        tally.finish();
    }
}
