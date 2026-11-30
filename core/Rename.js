.pragma library

.import "Files.js" as Files

// The batch rename's numbering (F2 with several shelf files ticked), pure so
// tests/rename.test.js pins every rule. What is typed is the name, and a number counts the
// files in row order:
//   "x"         x1, x2, x3         as many digits as the last number has: x01 ... x12
//   "trip 05"   trip 05, trip 06   a number typed at the end is the first one, its digits the least
//   "# - trip"  1 - trip, 2 - trip "#" says where the number goes; "##" at least two digits
// Each file keeps its own extension, a folder has none, a blank name renames nothing.
// run/Files.qml asks the disk which new names exist and runs the moves.

// { head, tail, start, width }: the name around its number; null for a blank name
function parse(typed) {
    const t = String(typed ?? "").replace(/^\s+/, "");
    if (t.trim() === "")
        return null;
    const mark = /#+/.exec(t);
    if (mark)
        return { "head": t.slice(0, mark.index), "tail": t.slice(mark.index + mark[0].length).replace(/\s+$/, ""), "start": 1, "width": mark[0].length };
    // shortcut: past 9 digits a typed number is text (a date stamp), since counting from it
    // would lose digits; upgrade to BigInt if someone numbers from there
    const digits = /\d+$/.exec(t);
    if (digits && digits[0].length <= 9)
        return { "head": t.slice(0, digits.index), "tail": "", "start": Number(digits[0]), "width": digits[0].length };
    return { "head": t, "tail": "", "start": 1, "width": 1 };
}

// files: the rows to rename in row order, { id, path, folder }; two rows of one file count once.
// null for a blank name, else { names, moves, error, at }: every file's new name; the moves
// { id, from, to } of those whose name changes; error, a Files.renameTarget code ("" when every
// name is allowed) and the name it is about.
function plan(typed, files) {
    const p = parse(typed);
    if (!p)
        return null;
    const rows = files.filter((f, i) => files.findIndex(o => o.path === f.path) === i);
    const width = Math.max(p.width, String(p.start + rows.length - 1).length);
    const out = { "names": [], "moves": [], "error": "", "at": "" };
    rows.forEach((f, k) => {
        const old = f.path.slice(f.path.lastIndexOf("/") + 1);
        const name = p.head + String(p.start + k).padStart(width, "0") + p.tail + old.slice(Files.stem(old, f.folder));
        const to = Files.renameTarget(f.path, name);
        out.names.push(name);
        if (to.ok)
            out.moves.push({ "id": f.id, "from": f.path, "to": to.path });
        else if (to.error !== "same" && out.error === "")
            Object.assign(out, { "error": to.error, "at": name });
    });
    return out;
}

// The moves in an order that finds each new name free: a file taking the old name of another
// ticked file goes after it. taken: the new paths that exist on disk. { steps, clash }: clash
// is the new name in the way, "" when none; then nothing may move.
// shortcut: ticked files that swap names (a -> b, b -> a) are a clash too; upgrade to a step
// through a spare name if someone needs it
function order(moves, taken) {
    const nameOf = path => path.slice(path.lastIndexOf("/") + 1);
    const foreign = moves.find(m => taken.includes(m.to) && !moves.some(o => o.from === m.to));
    if (foreign)
        return { "steps": [], "clash": nameOf(foreign.to) };
    const left = moves.slice(), steps = [];
    while (left.length > 0) {
        const at = left.findIndex(m => !left.some(o => o.from === m.to));
        if (at < 0)
            return { "steps": [], "clash": nameOf(left[0].to) };
        steps.push(left.splice(at, 1)[0]);
    }
    return { "steps": steps, "clash": "" };
}

// find asked which of these absolute paths exist, a dangling link too: each one found comes
// back with a NUL after it, since a name may hold a line break
function probe(paths) {
    return ["find"].concat(paths, ["-maxdepth", "0", "-printf", "%p\\0"]);
}

function found(stdout) {
    return String(stdout).split("\0").filter(p => p !== "");
}

// What the field shows before Enter: the first two names and the last
function sample(names) {
    return names.length <= 3 ? names.join(", ") : names[0] + ", " + names[1] + " … " + names[names.length - 1];
}
