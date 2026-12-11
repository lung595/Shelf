import QtQuick
import qs.Common
import qs.Services

// The format's pill on the closed Island (ShelfDaemon.qml formatPill, ui/FormatPill.qml), on the
// real daemon and a made-up Island whose controller folds and opens as DMS's does: while a format
// runs the Island folds to the clipboard's compact slot, which shows the pill, its step and its
// wave (filled to the share, or the whole line when none is told); a click on it opens the format's
// sheet, not the shelf; something else that takes the Island gets it, and the pill comes back once
// it folds home; done, the Island folds home and DMS's own pill is given back; an Island without the internals the pill needs is left as it was; a
// daemon that goes while a format runs gives the slot back. A "Flash to USB" job (run/Flash.qml,
// its programs played by a fake runner that never answers) takes the pill too: the job, the drive
// and its share, its click left to the Island; ended, the Island folds home. Run with tests/qml/run.sh.
Item {
    id: h

    property var daemon: null
    property var reported: []
    property string flashId: ""

    Component {
        id: stock

        Item {}
    }
    Component {
        id: daemonC

        // DMS's clipboard services, as far as the daemon checks them
        ShelfDaemon {
            mock: false
            dms: QtObject {
                signal clipboardStateUpdate(var data)
                function sendRequest(method, params, callback) {}
            }
            clipboard: QtObject {
                function pasteEntry(entry, done) {}
            }
        }
    }

    // A controller as far as the daemon and the pill use it: requestActivity and requestCollapse
    // set what DMS's would, and the pill's length is kept
    component Controller: QtObject {
        property bool expanded: false
        property string activeActivity: "home"
        property bool isVertical: false
        property var destinationState: ({
                "clipboard": {
                    "pending": false
                }
            })
        signal sessionStarted(string activityId)
        function requestActivity(id, expand, focus) {
            expanded = expand === true;
            activeActivity = id;
            return true;
        }
        function requestCollapse() {
            expanded = false;
            activeActivity = "home";
        }
        function markVisualsReady(id) {}
        function setVisualsReady(id, ready) {}
    }

    Controller {
        id: ctl

        function setDestinationContentLength(id, length) {
            h.reported = h.reported.concat([[id, length]]);
        }
    }
    // A DMS where the pill's internals are named otherwise: fits() still takes the Island
    Controller {
        id: oldCtl
    }

    Item {
        id: surface

        property Item inputMaskItem: Item {}

        Item {
            id: content

            property Component clipboardExpandedComponent: stock
            property Component clipboardCompactComponent: stock
            property var controller: ctl

            // The Island's compact clipboard face: loaded while the closed Island shows the clipboard
            Loader {
                id: compact

                width: 400
                height: 32
                active: !ctl.expanded && ctl.activeActivity === "clipboard"
                sourceComponent: content.clipboardCompactComponent
            }
        }
    }
    Item {
        id: oldSurface

        property Item inputMaskItem: Item {}

        Item {
            id: oldContent

            property Component clipboardExpandedComponent: stock
            property var controller: oldCtl
        }
    }

    function part(name) {
        const find = item => {
            for (const child of item?.children ?? []) {
                if (child.objectName === name)
                    return child;
                const deep = find(child);
                if (deep)
                    return deep;
            }
            return null;
        };
        return find(compact.item);
    }

    Tally {
        id: tally
    }

    readonly property var steps: [() => {
            h.daemon = daemonC.createObject(h);
            IslandHostRegistry.hosts = {
                "a": {
                    "surface": surface,
                    "islandController": ctl
                },
                "b": {
                    "surface": oldSurface,
                    "islandController": oldCtl
                }
            };
            tally.check("both Islands host the shelf", h.daemon.taken.length, 2);
            tally.check("no format: the Islands rest home, DMS's pill in place", [ctl.activeActivity, content.clipboardCompactComponent === stock, oldCtl.activeActivity], ["home", true, "home"]);
            const f = h.daemon.formatter;
            f.step = "erase";
            f.progress = 0.42;
            f.working = true;
            tally.check("a format runs: the closed Island folds to the clipboard's pill", [ctl.expanded, ctl.activeActivity, content.clipboardCompactComponent !== stock], [false, "clipboard", true]);
            tally.check("the pill says the step and its share", h.part("pillStep")?.text, "Erasing…  42 %");
            tally.check("a told share fills the bar to it", [h.part("pillBar")?.known, h.part("pillBar")?.value], [true, 0.42]);
            const last = h.reported[h.reported.length - 1] ?? [];
            tally.check("the Island is told the pill's length", [last[0], last[1] > 0], ["clipboard", true]);
            tally.check("an Island without the pill's internals is left as it was", [oldCtl.activeActivity, oldContent.clipboardCompactComponent === undefined], ["home", true]);
            h.daemon.formatSheet.close();
            h.part("pillClick").clicked(null);
            tally.check("a click on the pill opens the format's sheet, the Island stays closed", [h.daemon.formatSheet.shouldBeVisible, ctl.expanded, ctl.activeActivity], [true, false, "clipboard"]);
            h.daemon.formatSheet.close();
            f.step = "format";
            f.progress = -1;
            tally.check("no share told: no figure, the whole line waves", [h.part("pillStep")?.text, h.part("pillBar")?.known, h.part("pillBar")?.value], ["Formatting…", false, 1]);
            // The launcher opens, then folds home: the pill comes back
            ctl.requestActivity("launcher", true, true);
            tally.check("something else takes the Island", [ctl.expanded, ctl.activeActivity], [true, "launcher"]);
            ctl.requestCollapse();
            tally.check("folded home, the pill comes back", [ctl.expanded, ctl.activeActivity, compact.item !== null], [false, "clipboard", true]);
            f.working = false;
            f.step = "";
            tally.check("done: the Island folds home", [ctl.expanded, ctl.activeActivity], [false, "home"]);
            tally.check("DMS's pill waits for the fold", content.clipboardCompactComponent !== stock, true);
        }, () => {}, () => {
            tally.check("then DMS's pill is given back", [content.clipboardCompactComponent === stock, h.daemon.pillLent.length], [true, 0]);
            // A flash: mkdir answers, the rest (the look at the drive) hangs until killed
            h.daemon.tools.present = {
                "udisksctl": true
            };
            h.daemon.tools.runner = {
                "spawn": (argv, on) => {
                    if (argv[0] === "mkdir")
                        on.exit(0);
                    return {
                        "kill": () => on.exit(-1)
                    };
                }
            };
            h.flashId = h.daemon.jobs.start(h.daemon.usb.writer, "/d/x.iso", {
                "kind": "iso",
                "action": "flash",
                "label": "Flash to USB",
                "drive": {
                    "name": "SanDisk",
                    "path": "/dev/sdz",
                    "size": 8
                },
                "image": {
                    "path": "/d/x.iso",
                    "size": 4
                }
            });
        }, () => {
            tally.check("a flash runs: the closed Island folds to the pill", [ctl.expanded, ctl.activeActivity, content.clipboardCompactComponent !== stock], [false, "clipboard", true]);
            tally.check("the pill says the job and the drive", h.part("pillStep")?.text, "Flash to USB · SanDisk  0 %");
            h.daemon.jobs.set(h.daemon.jobs.live[h.flashId], "progress", 0.42);
            tally.check("its share fills the bar", [h.part("pillStep")?.text, h.part("pillBar")?.value], ["Flash to USB · SanDisk  42 %", 0.42]);
            tally.check("its click is the Island's: the shelf opens on the row's Cancel", h.part("pillClick")?.enabled, false);
            // The look at the drive is no job step Cancel can kill: the flash ends as Flash ends one
            h.daemon.jobs.end(h.daemon.jobs.live[h.flashId], false, "Cancelled.");
            tally.check("ended: the Island folds home", [ctl.activeActivity, h.daemon.flashing], ["home", null]);
        }, () => {}, () => {
            tally.check("then DMS's pill is given back after the flash", [content.clipboardCompactComponent === stock, h.daemon.pillLent.length], [true, 0]);
            // Done while the shelf is open on the Island: it stays open
            const f = h.daemon.formatter;
            f.working = true;
            ctl.requestActivity("clipboard", true, false);
            f.working = false;
            tally.check("done with the shelf open: it stays open", [ctl.expanded, ctl.activeActivity], [true, "clipboard"]);
            ctl.requestCollapse();
            f.working = true;
            tally.check("a second format lends the pill again", [ctl.activeActivity, content.clipboardCompactComponent !== stock], ["clipboard", true]);
            // The daemon goes mid-format (a plugin reload): DMS's pill comes back at once
            h.daemon.destroy();
        }, () => {
            tally.check("a daemon that goes gives DMS's pill back", content.clipboardCompactComponent === stock, true);
        }]

    Timer {
        property int step: 0
        interval: 600
        running: true
        repeat: true
        onTriggered: step < h.steps.length ? h.steps[step++]() : (stop(), tally.finish())
    }
}
