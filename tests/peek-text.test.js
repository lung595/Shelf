// Pure logic of core/peek/Text.js: the argv of head, jq, tail and wc (the path last after "--",
// none for jq), wc's answer, a log's end as whole lines, at most 500, and the real number of its
// first line. Every name is made up.
// Run from the plugin root: gjs tests/peek-text.test.js
imports.searchPath.unshift(imports.system.programPath ? imports.system.programPath.replace(/\/[^\/]*$/, "") : "tests");
const { load, eq, done } = imports.lib;

const Text = load("peek/Text.js");

const odd = "/home/u/-x $(rm) \"y\".json";
eq("head: a JSON file's first MiB", Text.headArgv(odd), ["head", "-c", "1048576", "--", odd]);
eq("jq tidies stdin, never a path", Text.jqArgv(), ["jq", "--monochrome-output", "."]);
eq("tail: a log's last 64 KiB", Text.tailArgv(odd), ["tail", "-c", "65536", "--", odd]);
eq("wc counts the lines", Text.wcArgv(odd), ["wc", "-l", "--", odd]);
eq("no argv holds a path before its \"--\"", [Text.headArgv(odd), Text.tailArgv(odd), Text.wcArgv(odd)].every(a => a.indexOf(odd) === a.length - 1 && a[a.length - 2] === "--"), true);
eq("wc's answer", [Text.counted("1234 /d/a b.log\n"), Text.counted("0 /d/x"), Text.counted("wc: /d/x: No such file"), Text.counted("")], [1234, 0, null, null]);

eq("a small log is kept whole", Text.tail("a\nb\n", 4), { "text": "a\nb\n", "lines": 2 });
eq("no newline at its end: kept as it is", Text.tail("a\nb", 3), { "text": "a\nb", "lines": 2 });
eq("an empty log", Text.tail("", 0), { "text": "", "lines": 0 });
eq("a log past the read loses its first, partial line", Text.tail("tial\nc\nd\n", 100000), { "text": "c\nd\n", "lines": 2 });
eq("one line longer than the read stays", Text.tail("xxxx", 100000), { "text": "xxxx", "lines": 1 });
const many = Array.from({ "length": 800 }, (_, i) => "l" + i).join("\n") + "\n";
const end = Text.tail(many, many.length);
eq("only the last 500 lines", [end.lines, end.text.split("\n")[0], end.text.endsWith("l799\n")], [500, "l300", true]);

eq("the first line's real number", [Text.first(800, end), Text.first(2, Text.tail("a\nb\n", 4)), Text.first(1, Text.tail("a\nb", 3))], [301, 1, 1]);
eq("wc could not tell, or nothing shown: no number", [Text.first(null, end), Text.first(0, Text.tail("", 0))], [0, 0]);
eq("a log grown shorter between the two reads never numbers below 1", Text.first(3, end), 1);
eq("the bounds: 1 MiB of JSON, 64 KiB and 500 lines of a log, wc up to 64 MiB", [Text.most.json, Text.most.tail, Text.most.lines, Text.most.counted], [1048576, 65536, 500, 67108864]);

done();
