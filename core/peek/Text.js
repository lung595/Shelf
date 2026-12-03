.pragma library

.import "../Code.js" as Code

// The Text family's programs and what they say (ui/peek/TextPeek.qml): a JSON file's start read
// by head and tidied by jq on stdin, a log's end read by tail and its lines counted by wc. Fixed
// words, the path last after "--"; jq never gets the path, so it reads only what head read.

// What is read and kept: a JSON file's first MiB (jq tidies it whole below that, else its raw
// start shows), jq's answer up to what Source's card shows (Code.most.chars), a log's last 64 KiB
// and at most 500 lines of it, and wc counts the lines of a log up to 64 MiB only
const most = { "json": 1048576, "tidy": Code.most.chars, "tail": 65536, "lines": 500, "counted": 67108864 };

function headArgv(path) {
    return ["head", "-c", String(most.json), "--", path];
}

function jqArgv() {
    return ["jq", "--monochrome-output", "."];
}

function tailArgv(path) {
    return ["tail", "-c", String(most.tail), "--", path];
}

function wcArgv(path) {
    return ["wc", "-l", "--", path];
}

// wc's count of newlines; null when the answer is not one
function counted(out) {
    const m = /^\s*(\d+)\s/.exec(String(out ?? ""));
    return m ? Number(m[1]) : null;
}

// What tail read, as whole lines: a file larger than the read loses its first, partial line,
// then only the last 500 stay. { text, lines }
function tail(out, size) {
    let text = String(out ?? "");
    if (size > most.tail && text.includes("\n"))
        text = text.slice(text.indexOf("\n") + 1);
    const end = text.endsWith("\n");
    let lines = text === "" ? [] : text.split("\n");
    if (end)
        lines.pop();
    lines = lines.slice(-most.lines);
    return { "text": lines.join("\n") + (end && lines.length > 0 ? "\n" : ""), "lines": lines.length };
}

// The real number of the first line shown, from wc's count; 0 when wc could not tell. A last
// line without its newline is one wc does not count
function first(newlines, shown) {
    if (newlines === null || shown.lines === 0)
        return 0;
    const total = newlines + (shown.text.endsWith("\n") ? 0 : 1);
    return Math.max(1, total - shown.lines + 1);
}
