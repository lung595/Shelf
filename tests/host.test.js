// core/Host.js: the Island or the shelf's window, and the window's size for each of DMS's
// clipboardSize values. DMS is asked for the Island only when nothing rules it out first.
// Run from the plugin root: gjs tests/host.test.js (or every file: sh tests/run.sh)
imports.searchPath.unshift(imports.system.programPath ? imports.system.programPath.replace(/\/[^\/]*$/, "") : "tests");
const { load, eq, done } = imports.lib;
const Host = load("Host.js");

// A route() that records whether DMS was asked, and answers `yes`
function asking(yes) {
    const r = () => (r.asked = true, yes);
    r.asked = false;
    return r;
}

let route = asking(true);
eq("an Island that DMS routes to hosts the face", Host.useWindow(false, 1, route), false);
eq("DMS was asked", route.asked, true);

route = asking(false);
eq("DMS would not route: the window", Host.useWindow(false, 2, route), true);

route = asking(true);
eq("no Island passed the probe: the window", Host.useWindow(false, 0, route), true);
eq("DMS is not asked then (asking would open its own sheet)", route.asked, false);

route = asking(true);
eq("the Advanced setting forces the window", Host.useWindow(true, 1, route), true);
eq("DMS is not asked then either", route.asked, false);

eq("micro", Host.sheet("micro"), [500, 480]);
eq("compact is the default size", Host.sheet("compact"), [650, 550]);
eq("medium", Host.sheet("medium"), [720, 720]);
eq("large", Host.sheet("large"), [860, 860]);
eq("an unknown size falls back to the default", Host.sheet("huge"), [650, 550]);
eq("no setting at all: the default", Host.sheet(undefined), [650, 550]);

done();
