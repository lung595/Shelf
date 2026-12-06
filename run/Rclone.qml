import QtQuick
import QtCore
import "../core/Cloud.js" as Cloud
import "../core/Drive.js" as Drive

// One rclone rcd kept running for the drive's lists, quota, deletes, moves and new folders
// (store/PlaceStore.qml asks it through argv()): a warm ask takes 0.1 s where plain rclone
// unlocks the Proton session again each time (0.7 to 3.5 s). Nothing runs before the first
// Proton call. Its socket sits in a folder of the user's alone under the session's runtime
// folder, no TCP port; it ends with the daemon (and with the shell's process, Drive.rcd).
// Until it answers, and whenever it cannot, the places run plain rclone. Every process starts
// through tools.spawn, so tests play them (tests/qml/rclone.test.qml).
QtObject {
    id: rclone

    required property var tools     // run/Tools.qml, or a test's { spawn(argv, on) }
    property string runtime: String(StandardPaths.writableLocation(StandardPaths.RuntimeLocation)).replace(/^file:\/\//, "")
    // "" without a runtime folder: plain rclone only
    readonly property string dir: runtime.startsWith("/") ? runtime.replace(/\/+$/, "") + "/dms-shelf" : ""
    readonly property string sock: dir === "" ? "" : dir + "/rclone.sock"
    // "off" (nothing runs), "starting" (rcd spawned, its socket not answering yet), "up"
    property string state: "off"
    property var process: null
    // Starts since the shell started: one that keeps dying is given up after three
    property int starts: 0
    // Made anew at each start, held in memory only; the folder's mode is the real lock, the
    // password only meets rclone's rule (Drive.rcEnv)
    property string pass: ""
    readonly property var login: Drive.rcEnv(pass, false)

    // The ask as rclone rc's argv once rcd answers; null before (the caller runs plain rclone),
    // and the first such call starts it
    function argv(ask) {
        if (state === "up")
            return Drive.rc(sock, ask);
        start();
        return null;
    }

    // The private folder (made, then narrowed: an older one may be wider), no socket left from
    // a run that died, then rcd and the dial
    function start() {
        if (state !== "off" || sock === "" || starts >= 3)
            return;
        state = "starting";
        starts++;
        pass = Array.from({
            "length": 4
        }, () => Math.floor(Math.random() * 0x100000000).toString(16).padStart(8, "0")).join("");
        // Each step only while this start is still the one under way
        const mine = starts;
        const step = (argv, next) => tools.spawn(argv, {
                "exit": code => state !== "starting" || starts !== mine ? undefined : code !== 0 ? stop() : next()
            });
        step(["mkdir", "-p", "-m", "700", "--", dir], () => step(["chmod", "700", "--", dir], () => step(["rm", "-f", "--", sock], () => {
                        let me = null;
                        me = process = tools.spawn(Drive.rcd(sock), {
                            "env": Object.assign({}, Cloud.env, Drive.rcEnv(pass, true)),
                            // (the daemon's end kills it: by then this object may be gone)
                            "exit": () => rclone?.died(me)
                        });
                        dial.tries = 0;
                        dial.restart();
                    })));
    }

    // rcd ended by itself (killed, crashed, refused to start): the next ask starts it again
    function died(me) {
        if (me !== process)
            return;
        process = null;
        dial.stop();
        state = "off";
    }

    // Also when an ask could not reach rcd: it is let go, the next ask starts a new one
    function stop() {
        dial.stop();
        const run = process;
        process = null;
        state = "off";
        run?.kill();
    }

    // Reconnect: the Fs rcd keeps hold the old session; let go, the next ask logs in anew. then() after
    function clear(then) {
        if (state !== "up")
            return then?.();
        tools.spawn(Drive.rc(sock, Drive.uncache), {
            "env": login,
            "exit": () => then?.()
        });
    }

    // rcd makes its socket a moment after it starts: rc/noop until it answers, six seconds at most
    readonly property Timer dial: Timer {
        property int tries: 0

        interval: 150
        onTriggered: {
            if (rclone.state !== "starting")
                return;
            rclone.dial.tries++;
            rclone.tools.spawn(Drive.rc(rclone.sock, Drive.noop), {
                "env": rclone.login,
                "exit": code => {
                    if (rclone.state !== "starting")
                        return;
                    if (code === 0)
                        rclone.state = "up";
                    else if (rclone.dial.tries < 40)
                        rclone.dial.restart();
                    else
                        rclone.stop();
                }
            });
        }
    }

    Component.onDestruction: stop()
}
