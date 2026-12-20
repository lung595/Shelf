import QtQuick
import QtCore
import Quickshell
import Quickshell.Io
import qs.Common
import qs.Services
import "core/Actions.js" as Actions
import "core/Feed.js" as Feed
import "core/Cloud.js" as Cloud
import "core/Drive.js" as Drive
import "core/Store.js" as Store

// `dms ipc call shelf …`: the commands a script, a key the user binds or a check sends the
// daemon (ShelfDaemon.qml), which holds every bit of state; half of them are mockup and dev tools
// The handler sits inside: a property of IpcHandler itself is offered over IPC, and the daemon
// (a var) cannot be ("Type QVariant cannot be used across IPC")
Item {
    id: ipc

    // ShelfDaemon.qml
    required property var daemon

    // protonCheck's last word, "" before the first run
    property string protonState: ""
    // Shelf's private folder under the session's runtime folder, run/Rclone.qml's own
    readonly property string scratch: String(StandardPaths.writableLocation(StandardPaths.RuntimeLocation)).replace(/^file:\/\//, "").replace(/\/+$/, "") + "/dms-shelf"

    // protonCheck's steps, one process after the other: the folder there already stops it before
    // anything is sent; after a send, a failure still deletes what went up. Nothing of the user's
    // is touched: deletefile names the one file, rmdir leaves a folder with anything else in it
    function protonRun(remote) {
        const up = scratch + "/shelf-test-up.bin", down = scratch + "/shelf-test-down.bin";
        const file = ["shelf-test", "probe.bin"];
        const run = (argv, next) => daemon.tools.spawn(argv, {
                "env": Cloud.env,
                "exit": code => next(code)
            });
        // The shelf's one delete (core/Store.js), inside the private folder only
        const drop = (path, next) => Store.remove(path, scratch, (argv, input, done) => {
                let lines = "";
                daemon.tools.spawn(argv, {
                    "stdout": t => lines += t + "\n",
                    "exit": code => done(code, lines)
                });
            }, next);
        const tidy = (sent, word) => {
            const local = () => drop(up, () => drop(down, () => protonState = word));
            if (!sent)
                return local();
            run(Drive.remove(remote, file, false), () => run(Drive.rmdir(remote, ["shelf-test"]), local));
        };
        const fail = (sent, why) => tidy(sent, "SHELF_FAILED: " + why);
        // The places find the remote when they first load: before that, it is asked of rclone here
        if (remote === "") {
            protonState = "SHELF_RUNNING: finding the remote";
            let out = "";
            daemon.tools.spawn(Drive.remotes(), {
                "stdout": t => out += t + "\n",
                "exit": code => {
                    const found = code === 0 ? Drive.protonOf(out) : "";
                    found === "" ? protonState = "SHELF_NO_REMOTE" : protonRun(found);
                }
            });
            return;
        }
        protonState = "SHELF_RUNNING: looking for shelf-test";
        run(["mkdir", "-p", "-m", "700", "--", scratch], code => code !== 0 ? fail(false, "no private folder") : run(["rclone", "lsf", Drive.at(remote, ["shelf-test"])], code => {
                if (code === 0)
                    return fail(false, "shelf-test is already on the drive");
                if (code !== 3)
                    return fail(false, "the drive did not answer");
                run(["dd", "if=/dev/urandom", "of=" + up, "bs=65536", "count=4", "status=none"], code => {
                    if (code !== 0)
                        return fail(false, "no file made");
                    protonState = "SHELF_RUNNING: sending";
                    const id = daemon.cloud.send(up, {
                        "remote": remote
                    }, "probe.bin", "shelf-test", false);
                    const sent = (done, ok) => {
                        if (done !== id)
                            return;
                        daemon.cloud.finished.disconnect(sent);
                        daemon.cloud.forget(id);
                        if (!ok)
                            return fail(true, "the send failed");
                        protonState = "SHELF_RUNNING: fetching back";
                        run(Drive.download(remote, file, down), code => code !== 0 ? fail(true, "the fetch failed") : run(["cmp", "-s", "--", up, down], code => code !== 0 ? fail(true, "the bytes differ") : tidy(true, "SHELF_OK: sent, fetched back the same 262144 bytes, deleted")));
                    };
                    daemon.cloud.finished.connect(sent);
                });
            }));
    }

    IpcHandler {
        target: "shelf"

        // "New files" as it stands, as JSON: the offers, the folders watched, the files that
        // wait to be whole, and the file the Island's card shows
        function news(): string {
            return JSON.stringify({
                "offers": daemon.arrivals.list,
                "watching": daemon.arrivals._dirs,
                "waiting": Object.keys(daemon.arrivals._state.pending),
                "card": daemon.newCard,
                "shown": daemon.usbShown
            });
        }

        // The new file's card on the Island turns its name into a field, as a click on the
        // name does: for a key the user binds (the card never takes the keys by itself)
        function renameNew(): string {
            if (!daemon.newCard || !daemon.usbShown || daemon.newCard.trashed)
                return "SHELF_NO_CARD";
            daemon.renameAsked();
            return "SHELF_OK";
        }

        function open(tab: string): string {
            return daemon.open(tab, false);
        }

        function toggle(tab: string): string {
            return daemon.open(tab, true);
        }

        // Made-up rows on both tabs for previews and checks, shown instead of the real ones
        function mock(state: string): string {
            if (state !== "on" && state !== "off")
                return "SHELF_USAGE: mock on|off";
            daemon.mock = state === "on";
            return "SHELF_OK";
        }

        function reset(): string {
            if (!daemon.mock)
                return "SHELF_MOCK_ONLY";
            daemon.seed();
            return "SHELF_OK";
        }

        // Starts one made-up action on three shelf rows, to watch progress and both results
        function demo(): string {
            if (!daemon.mock)
                return "SHELF_MOCK_ONLY";
            daemon.seed();
            daemon.open("shelf", false);
            [1, 2, 4].forEach(i => daemon.run(daemon.shelfItems, i, Actions.quick[daemon.shelfItems.get(i).kind][i === 4 ? 2 : 0], ""));
            return "SHELF_OK";
        }

        // Shows or hides the preview of the current row, as the space bar does
        function preview(): string {
            if (!daemon.face)
                return "SHELF_CLOSED";
            daemon.face.previewing = !daemon.face.previewing;
            return "SHELF_OK";
        }

        // Mockup only: shows that row in the pane
        function show(index: string): string {
            daemon.face?.show(parseInt(index));
            return "SHELF_OK";
        }

        // Mockup only: pretends the first shelf row was dropped on its first tile
        function act(): string {
            if (!daemon.mock)
                return "SHELF_MOCK_ONLY";
            daemon.open("shelf", false);
            const action = Actions.tiles(daemon.shelfItems.get(0).kind)[0];
            daemon.run(daemon.shelfItems, 0, action, action.choices[0] ?? "", true);
            return "SHELF_OK";
        }

        // Mockup only: pretends a drag of that kind is at x, y of the face; an empty kind ends it
        function fake(kind: string, x: string, y: string): string {
            daemon.dragKind = kind;
            daemon.dragging = kind !== "";
            daemon.face?.dragAt(parseInt(x), parseInt(y));
            return "SHELF_OK";
        }

        // Reloads the whole shell: a plugin reload keeps the old ShelfFace.qml and Actions.js
        function refresh(): string {
            Quickshell.reload(false);
            return "SHELF_OK";
        }

        // Private mode: for the minutes set the clipboard history keeps nothing (on), or no more (off)
        function private(state: string): string {
            if (state === "on")
                daemon.privateStart();
            else if (state === "off")
                daemon.privateEnd();
            else
                return "SHELF_USAGE: private on|off";
            return "SHELF_OK";
        }

        function status(): string {
            const drop = daemon.taken[0]?.drop;
            return JSON.stringify({
                "islands": daemon.taken.length,
                "incompatible": daemon.incompatible,
                "gaveUp": daemon.gaveUp,
                "mock": daemon.mock,
                "open": daemon.takesSideButtons,
                "window": daemon.shelfWindow.shouldBeVisible,
                "tab": daemon.tab,
                "faceLive": daemon.face !== null,
                "faceSize": daemon.face ? [daemon.face.width, daemon.face.height] : null,
                "dropSize": drop ? [drop.width, drop.height] : null,
                "entries": daemon.feed.total,
                "private": daemon.privateOn,
                "privateMinutes": daemon.privateMinutes,
                // run/Rclone.qml: "off", "starting" or "up"
                "rcd": daemon.rcd.state
            });
        }

        // Saves a picture of the shelf's own face, never of the screen, and only of made-up rows.
        // It takes a bare name and writes only into Shelf's cache folder, answering the path:
        // a path from the command line could overwrite any file of the user's. The "grab-" prefix keeps
        // it off a shelved file's copy, named <id>-<name> with an id starting with "i".
        function grab(name: string): string {
            if (!daemon.mock)
                return "SHELF_MOCK_ONLY";
            if (!/^[\w-]+\.png$/.test(name))
                return "SHELF_USAGE: grab NAME.png";
            if (!daemon.face)
                return "SHELF_CLOSED";
            const path = daemon.store.cacheRoot + "/grab-" + name;
            daemon.face.grabToImage(result => result.saveToFile(path));
            return path;
        }

        // The paste queue: start it (kept as it is when on), stop it, paste its next entry into
        // the focused app, or its counts as JSON (never an entry's text)
        function queue(action: string): string {
            if (action === "start") {
                if (!daemon.queue.on)
                    daemon.startQueue();
                return "SHELF_OK";
            }
            if (action === "stop") {
                daemon.stopQueue();
                return "SHELF_OK";
            }
            if (action === "next")
                return daemon.queueNext() ? "SHELF_OK" : "SHELF_QUEUE_EMPTY";
            if (action === "status")
                return JSON.stringify({
                    "on": daemon.queue.on,
                    "next": daemon.queued ? daemon.queue.at + 1 : 0,
                    "total": daemon.queue.items.length
                });
            return "SHELF_USAGE: queue start|stop|next|status";
        }

        // The format running: its sheet, which shows its step and share. What a click on the
        // Island's activity runs while a format does (run/Activity.qml); nothing when none runs
        // A real round trip with the Proton Drive remote, for a check by hand: 256 KB of random
        // bytes made in Shelf's private folder go to shelf-test/ through the cloud sends (so the
        // Island shows them), come back once, are compared, then are deleted on both sides.
        // Refused in mock mode, without a Proton Drive remote (SHELF_NO_REMOTE, once it looked), and
        // when shelf-test is on the drive already. Asked again, it says
        // where it stands: SHELF_RUNNING: step, then once SHELF_OK or SHELF_FAILED: why; the ask
        // after that starts a new run, so polling until it ends never sends twice
        function protonCheck(): string {
            const word = ipc.protonState;
            if (word.startsWith("SHELF_RUNNING"))
                return word;
            if (word !== "") {
                ipc.protonState = "";
                return word;
            }
            if (daemon.mock)
                return "SHELF_UNAVAILABLE";
            ipc.protonRun(daemon.places.remote);
            return ipc.protonState;
        }

        function formatShown(): string {
            if (!daemon.formatter.working)
                return "SHELF_IDLE";
            daemon.formatSheet.open();
            return "SHELF_OK";
        }

        // The USB drive that is there is read again and shown as one just plugged: its card back
        // after Ignore, without unplugging. Mounts nothing, and waits as a plug does while locked
        function usb(): string {
            daemon.places.usbSeen = "";
            daemon.places.glance(true);
            return "SHELF_OK";
        }

        // Mockup only: the Island's format pill as a format would show it, nothing run and no drive
        // touched: a step of core/Format.js (unmount, erase, table, format, unlock, mount) and its
        // share 0 to 100, "" for none; the step "off" ends it
        function formatting(step: string, share: string): string {
            if (!daemon.mock)
                return "SHELF_MOCK_ONLY";
            if (daemon.formatter.handle)
                return "SHELF_BUSY";
            daemon.formatter.step = step === "off" ? "" : step;
            daemon.formatter.progress = share === "" ? -1 : parseFloat(share) / 100;
            daemon.formatter.working = step !== "off";
            return "SHELF_OK";
        }

        // Shelves a file or folder from a script or a file manager, as a drop of it would (accept():
        // one already there is pointed at, not added twice). An absolute path only; the store's stat
        // (an argv, no shell) says when it does not exist
        function add(path: string): string {
            if (!/^\/[^\0\n]*$/.test(path))
                return "SHELF_USAGE: add /absolute/path";
            daemon.accept({
                "urls": [path]
            });
            return "SHELF_OK";
        }

        // Pastes into the focused app, as a click on its row would. N: the Nth newest, held secrets
        // first, then the history by time, pinned or not (the tab lists pinned ones on top; the
        // backend's search does not); else the pinned entry with that name, the exact name first,
        // else the only one whose name holds it. One held for undo is gone
        function paste(what: string): string {
            const q = String(what ?? "").trim();
            if (q === "")
                return "SHELF_USAGE: paste N|NAME";
            if (!daemon.clipboard || daemon.mock)
                return "SHELF_UNAVAILABLE";
            const go = id => {
                const at = daemon.indexOf(daemon.feed.rows, id);
                if (at >= 0)
                    return daemon.paste(daemon.feed.rows, at, false);
                daemon.clipboard.pasteEntry({
                    "id": id
                }, daemon.close);
            };
            if (!/^[1-9]\d{0,3}$/.test(q)) {
                const names = daemon.feed.names;
                const ids = Feed.byName(names, q).filter(i => !daemon.undo?.ids.includes(i));
                const id = ids.find(i => names[i].trim().toLowerCase() === q.toLowerCase()) ?? (ids.length === 1 ? ids[0] : 0);
                if (!id)
                    return "SHELF_NOT_FOUND";
                go(id);
                return "SHELF_OK";
            }
            const n = Number(q);
            // Newest first: a later secret sits further down the list. One deleted and held for undo is gone
            const held = [];
            for (let i = daemon.secrets.items.count - 1; i >= 0; i--) {
                const sid = daemon.secrets.items.get(i).id;
                if (!daemon.undo?.ids.includes(daemon.rowIdOf(sid)))
                    held.push(sid);
            }
            if (n <= held.length) {
                daemon.feed.put(daemon.secrets.pasteOf(held[n - 1]), daemon.deliver);
                return "SHELF_OK";
            }
            const k = n - held.length;
            // shortcut: entries the tab hides (claimed secrets, removed for undo) past one page shift N; page further if one asks
            daemon.feed.send("clipboard.search", {
                "query": "",
                "limit": k + daemon.feed.pageSize,
                "offset": 0
            }, r => {
                const e = (r.result?.entries ?? []).filter(e => !daemon.feed.hides(e))[k - 1];
                e ? go(e.id) : ToastService.showInfo(I18n.trFor("shelf", "Nothing to paste there"));
            });
            return "SHELF_OK";
        }
    }
}
