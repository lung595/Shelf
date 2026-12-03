import QtQuick

// The programs one ui/peek/ view runs, through Tools.spawn: start() keeps each until it ends,
// stop() kills what still goes. A view calls stop() when its file changes, and it goes with the
// view. ticket tells a late answer from the one awaited: start() hands out the current one.
QtObject {
    id: runs

    required property var tools
    property var going: []
    property var ticket: ({})

    // A new ticket, everything still running killed
    function stop() {
        going.forEach(run => run.kill());
        going = [];
        ticket = {};
    }

    // on: as Tools.spawn's; exit(code) is called only while the ticket it started with is current
    function start(argv, on) {
        const mine = ticket;
        let run = null;
        let ended = false;
        run = tools.spawn(argv, Object.assign({}, on, {
            "exit": code => {
                ended = true;
                going = going.filter(r => r !== run);
                if (ticket === mine && on.exit)
                    on.exit(code);
            }
        }));
        if (!ended)
            going.push(run);
        return run;
    }

    Component.onDestruction: stop()
}
