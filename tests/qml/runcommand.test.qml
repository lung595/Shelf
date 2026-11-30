import QtQuick
import Quickshell

// Run command hands the copied command to the terminal through its environment, never its argv:
// a terminal's argv (/proc/<pid>/cmdline) is readable by every local account for the life of
// its window, its environment only by the user. Made-up command. Run with tests/qml/run.sh.
Item {
    id: h

    ShelfDaemon {
        id: daemon

        mock: true
    }
    Tally {
        id: tally
    }

    Component.onCompleted: {
        try {
            const command = "curl -H 'Authorization: Bearer made-up' https://example.org";
            daemon.runCommand("$ " + command);
            const call = Quickshell.detached[Quickshell.detached.length - 1];
            tally.check("one terminal started", Quickshell.detached.length, 1);
            tally.check("the command is not in its argv", JSON.stringify(call.command ?? call).includes("made-up"), false);
            tally.check("the command is in its environment", call.environment?.SHELF_RUN, command);
            tally.check("the terminal runs the script, no question for a safe command", (call.command ?? []).slice(0, 4).concat((call.command ?? []).slice(5)), ["xterm", "-e", "sh", "-c", "sh", ""]);
            daemon.runCommand("rm -rf build");
            const risky = Quickshell.detached[1];
            tally.check("a risky command still asks", /\S/.test(risky.command?.[6] ?? ""), true);
        } catch (e) {
            tally.check("no exception", String(e), "");
        }
        tally.finish();
    }
}
