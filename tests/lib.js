// Shared by every tests/*.test.js: loads the plugin's pure ".pragma library" modules
// and counts the checks. Each test file ends with done().
// Copied from orbitBluetooth/tests/lib.js (same author), cut down to what shelf needs.
var GLib = imports.gi.GLib;

var root = GLib.path_get_dirname(GLib.path_get_dirname(GLib.canonicalize_filename(imports.system.programPath ?? "tests/run.test.js", GLib.get_current_dir())));

// A module sits at the plugin root today; the target layout moves them to core/
function pathOf(file) {
    const folder = ["", "core/"].find(f => GLib.file_test(root + "/" + f + file, GLib.FileTest.EXISTS)) ?? "";
    return root + "/" + folder + file;
}

// QML ".pragma library" files are plain JS once the pragma is removed. One
// that imports another (`.import "x/Name.js" as Name`) gets it as a constant
// holding every top-level function, var and const the other declares.
// One instance per file, like QML's.
const loaded = {};
function load(file) {
    if (loaded[file])
        return loaded[file];
    const [, bytes] = GLib.file_get_contents(pathOf(file));
    const src = new TextDecoder().decode(bytes)
        .replace(".pragma library", "")
        .replace(/^\.import "(?:[^"]*\/)?([^"\/]+\.js)" as (\w+)$/gm, (_, dep, name) => "const " + name + " = load(" + JSON.stringify(dep) + ");");
    // Only column-0 declarations are the module's own: Actions.js keeps its tables in top-level consts
    const declared = [...src.matchAll(/^(?:function|var|const|let) (\w+)/gm)].map(m => m[1]);
    return loaded[file] = new Function("load", src + "; return { " + [...new Set(declared)].join(", ") + " };")(load);
}

let count = 0, failures = 0;
function eq(what, got, expected) {
    count++;
    if (JSON.stringify(got) !== JSON.stringify(expected)) {
        failures++;
        print("✗ " + what + "\n    expected: " + JSON.stringify(expected) + "\n    got:      " + JSON.stringify(got));
    }
}

// Prints the tally and ends with a non-zero status if a check failed
function done() {
    print(failures ? failures + "/" + count + " failed" : count + " tests passed");
    imports.system.exit(failures ? 1 : 0);
}
