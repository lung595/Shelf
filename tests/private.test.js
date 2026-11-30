// core/Private.js: private mode lasts 10 minutes, the header counts whole minutes up, and the
// mode is over at its deadline, never while off. Run from the plugin root: gjs tests/private.test.js
imports.searchPath.unshift(imports.system.programPath ? imports.system.programPath.replace(/\/[^\/]*$/, "") : "tests");
const { load, eq, done } = imports.lib;

const Private = load("Private.js");
const t0 = 1764500000000;
const deadline = Private.until(t0);

eq("lasts 10 minutes, or the minutes set", [deadline - t0, Private.until(t0, 30) - t0, Private.until(t0, 0) - t0], [600000, 1800000, 600000]);
eq("shows 10 min at the start", Private.minutes(deadline, t0), 10);
eq("9 min once a minute went", Private.minutes(deadline, t0 + 60000), 9);
eq("a started minute still counts", Private.minutes(deadline, t0 + 61000), 9);
eq("the last minute shows 1 min", [Private.minutes(deadline, deadline - 59000), Private.minutes(deadline, deadline - 1)], [1, 1]);
eq("0 at the deadline and after, and while off", [Private.minutes(deadline, deadline), Private.minutes(deadline, deadline + 5000), Private.minutes(0, t0)], [0, 0, 0]);
eq("over at its deadline, not before", [Private.over(deadline, deadline - 1), Private.over(deadline, deadline), Private.over(deadline, deadline + 1)], [false, true, true]);
eq("off is never over", Private.over(0, t0), false);

done();
