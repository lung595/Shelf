// core/Shots.js: the gio monitor line reader of "Put new screenshots on the shelf".
// Run from the plugin root: gjs tests/shots.test.js (or every file: sh tests/run.sh)
imports.searchPath.unshift(imports.system.programPath ? imports.system.programPath.replace(/\/[^\/]*$/, "") : "tests");
const { root, eq, load, done } = imports.lib;
const GLib = imports.gi.GLib;
const Shots = load("Shots.js");

const dir = "/home/u/Pictures/Screen shots";
const line = (name, event) => dir + ": " + dir + "/" + name + ": " + event;

eq("the watcher argv, folder after --", Shots.argv("-x"), ["gio", "monitor", "--", "-x"]);
eq("a created line", Shots.parse(line("a: b.png", "created"), dir), { "path": dir + "/a: b.png", "event": "created", "to": "" });
eq("changes done hint", Shots.parse(line("a.png", "changes done hint"), dir).event, "done");
eq("a rename", Shots.parse(line(".a.tmp", "renamed to " + dir + "/a.png"), dir), { "path": dir + "/.a.tmp", "event": "renamed", "to": dir + "/a.png" });
eq("another folder's line", Shots.parse("/x: /x/a.png: created", dir), null);
eq("an unknown event", Shots.parse(line("a.png", "attributes changed"), dir), null);

let seen = {};
eq("created: not whole yet", Shots.step(seen, line("a.png", "created"), dir), "");
eq("changed: not whole yet", Shots.step(seen, line("a.png", "changed"), dir), "");
eq("changes done: the picture", Shots.step(seen, line("a.png", "changes done"), dir), dir + "/a.png");
eq("a second changes done: nothing", Shots.step(seen, line("a.png", "changes done"), dir), "");
eq("an older file written again: nothing", Shots.step(seen, line("old.png", "changes done"), dir), "");
eq("an older file renamed: nothing", Shots.step(seen, line("old.png", "renamed to " + dir + "/new.png"), dir), "");
Shots.step(seen, line(".b.tmp", "created"), dir);
eq("a temp name renamed to a picture", Shots.step(seen, line(".b.tmp", "renamed to " + dir + "/b.png"), dir), dir + "/b.png");
Shots.step(seen, line(".f.tmp", "created"), dir);
eq("a temp name written, not whole yet", Shots.step(seen, line(".f.tmp", "changes done"), dir), "");
eq("then renamed to a picture", Shots.step(seen, line(".f.tmp", "renamed to " + dir + "/f.png"), dir), dir + "/f.png");
eq("moved in", Shots.step(seen, line("c.jpg", "moved in"), dir), dir + "/c.jpg");
Shots.step(seen, line("d.txt", "created"), dir);
eq("not a picture", Shots.step(seen, line("d.txt", "changes done"), dir), "");
eq("a hidden picture", Shots.step(seen, line(".e.png", "moved in"), dir), "");
eq("only the non-picture still waits", seen, { [dir + "/d.txt"]: true });
eq("a picture under a subfolder", Shots.isShot(dir + "/sub/a.png", dir), false);

// Static: the daemon starts the watch only with the switch on and hands each picture to accept()
const [, bytes] = GLib.file_get_contents(root + "/ShelfDaemon.qml");
const block = /ShotWatch \{[\s\S]*?\n    \}/.exec(new TextDecoder().decode(bytes))?.[0] ?? "";
eq("the daemon wires the switch and accept()", [/enabled: !root\.mock && root\.settings\.autoShots/.test(block), /dir: places\.shotsDir/.test(block), /root\.accept\(\{ "urls": paths \}\)/.test(block)], [true, true, true]);

done();
