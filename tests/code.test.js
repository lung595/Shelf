// Pure logic of core/Code.js: which language a copied text is, its figures and indentation,
// where a JSON text breaks, bat's ANSI output as rich text, the cap, and the two programs' argv.
// Every snippet is made up. Run from the plugin root: gjs tests/code.test.js (or sh tests/run.sh)
imports.searchPath.unshift(imports.system.programPath ? imports.system.programPath.replace(/\/[^\/]*$/, "") : "tests");
const { load, eq, done } = imports.lib;

const Code = load("Code.js");
const lang = text => Code.detect(text)?.lang ?? null;

// --- detect: real snippets -------------------------------------------------------------
const snippets = {
    py: ["import os\n\ndef size(path):\n    total = 0\n    for name in os.listdir(path):\n        total += os.path.getsize(name)\n    return total\n",
         "class Shelf:\n    def __init__(self, items):\n        self.items = items\n\n    def count(self):\n        return len(self.items)",
         "#!/usr/bin/env python3\nprint('hello')",
         "from pathlib import Path\nfor p in Path('.').glob('*.py'):\n    print(p)"],
    bash: ["#!/bin/bash\nset -e\necho hi",
           "for f in *.png; do\n    convert \"$f\" \"${f%.png}.jpg\"\ndone",
           "if [ -z \"$HOME\" ]; then\n  echo \"no home\"\n  exit 1\nfi",
           "git fetch origin\ngit rebase origin/main\ngit push --force-with-lease"],
    js: ["const items = [1, 2, 3];\nconst doubled = items.map(x => x * 2);\nconsole.log(doubled);",
         "import { readFile } from \"fs/promises\";\n\nexport async function load(path) {\n  const text = await readFile(path, \"utf8\");\n  return JSON.parse(text);\n}",
         "#!/usr/bin/env node\nconsole.log(process.argv)"],
    ts: ["interface Item {\n  id: number;\n  title: string;\n}\n\nexport const first = (items: Item[]): Item | undefined => items[0];"],
    qml: ["import QtQuick\n\nItem {\n    id: root\n    width: 200\n    property int count: 0\n}",
          "Rectangle {\n    id: card\n    color: \"red\"\n    radius: 8\n    onClicked: card.visible = false\n}"],
    c: ["#include <stdio.h>\n\nint main(void) {\n    printf(\"hello\\n\");\n    return 0;\n}"],
    cpp: ["#include <iostream>\n\nint main() {\n    std::cout << \"hello\" << std::endl;\n}",
          "namespace shelf {\nclass Item {\npublic:\n    auto size() const { return n; }\n};\n}"],
    rs: ["fn main() {\n    let mut total = 0;\n    for i in 0..10 {\n        total += i;\n    }\n    println!(\"{}\", total);\n}",
         "use std::fs;\n\npub fn read(path: &str) -> Result<String, std::io::Error> {\n    fs::read_to_string(path)\n}"],
    go: ["package main\n\nimport \"fmt\"\n\nfunc main() {\n\tfmt.Println(\"hello\")\n}",
         "func add(a int, b int) int {\n\tsum := a + b\n\treturn sum\n}\n\nif err != nil {\n\treturn err\n}"],
    java: ["public class Hello {\n    public static void main(String[] args) {\n        System.out.println(\"hello\");\n    }\n}",
           "package org.example.shelf;\n\nimport java.util.List;"],
    html: ["<!DOCTYPE html>\n<html>\n<body><p>Hi</p></body>\n</html>",
           "<div class=\"card\">\n  <h1>Title</h1>\n  <p>Some text</p>\n</div>"],
    css: [".card {\n  color: red;\n  padding: 4px 8px;\n}\n\n#main > a:hover {\n  text-decoration: none;\n}",
          ":root {\n  --accent: #ff0;\n}"],
    sql: ["SELECT id, name\nFROM users\nWHERE active = 1\nORDER BY name;",
          "SELECT * FROM users WHERE id = 1",
          "select * from users where id = 1;",
          "CREATE TABLE items (\n  id INTEGER PRIMARY KEY,\n  title TEXT NOT NULL\n);"],
    toml: ["[package]\nname = \"shelf\"\nversion = \"0.1.0\"\n\n[dependencies]\nserde = { version = \"1\", features = [\"derive\"] }",
           "title = \"Shelf\"\nports = [\n  8000,\n  8001,\n]\nenabled = true"],
    lua: ["local function greet(name)\n  if name == nil then\n    return \"hi\"\n  end\n  return \"hi \" .. name\nend",
          "#!/usr/bin/lua\nprint('x')"],
    yaml: ["name: build\non:\n  push:\n    branches: [main]\njobs:\n  test:\n    runs-on: ubuntu-latest\n    steps:\n      - uses: actions/checkout@v4\n      - run: sh tests/run.sh",
           "---\nservices:\n  web:\n    image: nginx\n    ports:\n      - \"80:80\"",
           "- name: shelf\n  version: 1\n- name: dms\n  version: 2",
           "script: |\n  echo one\n  echo two: three\nkey: value\nother:\n  deep: 1",
           "%YAML 1.1\n---\nversion: 1\nalgorithms:\n  - Af:\n  - Agc:",
           "name: Archive\ntier: Tier 3\nfeatures_score: 3\nvirtual: true",
           "name: demo\nitems:\n  - one\n  - two"],
    json: ["{\"id\": 42, \"name\": \"shelf\", \"tags\": [\"dms\"]}",
           "[\n  1,\n  2\n]",
           "{\n  \"a\": 1,\n  \"b\": 2,\n}"],
    diff: ["diff --git a/x.js b/x.js\nindex 1..2 100644\n--- a/x.js\n+++ b/x.js\n@@ -1,2 +1,2 @@\n-const a = 1;\n+const a = 2;",
           "--- a/README.md\n+++ b/README.md\n@@ -3 +3 @@\n-old\n+new"]
};
for (const want in snippets)
    snippets[want].forEach((text, i) => eq("detect " + want + " #" + (i + 1), lang(text), want));
// Detect.kind's Markdown comes before Code.detect is asked: it must never take a snippet
const Detect = load("Detect.js");
const preview = t => (s => s.length > 100 ? s.slice(0, 100) + "\u2026" : s)(t.trim().split(/\s+/).join(" "));
for (const want in snippets) {
    eq("no " + want + " snippet reads as Markdown", snippets[want].filter(text => Detect.kind(text) === "markdown"), []);
    // nor its row's preview, the one line DMS makes of it
    eq("no " + want + " preview reads as Markdown", snippets[want].map(text => preview(text)).filter(text => Detect.kind(text) === "markdown"), []);
}

eq("detect gives bat's name and the badge's word", Code.detect("def f():\n    pass"), { "lang": "py", "label": "Python" });
eq("every language has a badge", Object.keys(snippets).every(id => typeof Code.labels[id] === "string"), true);

// --- detect: prose, links and words are not code --------------------------------------
const prose = [
    "shelf",
    "hello",
    "https://example.org/a?b=1",
    "Hello world, this is a note.\nSee you tomorrow.",
    "Meeting notes:\n- buy milk\n- call Paul",
    "Ingredients:\n- flour\n- eggs\nSteps:\n- mix\n- bake",
    "Dear Paul,\n\nI hope you are well. If you can, call me.\nThanks!",
    "# Title\n\nSome text with `code`.\n\n* item one\n* item two",
    "Pour faire simple :\nil faut mettre le fichier ici.",
    "Note: this is it\nTodo: that one",
    "Name: Paul\nAge: 30\nCity: Lyon",
    "Todo:\n- buy milk\n- call mom\nLater:\n- read",
    "From: someone@example.org\nTo: other@example.org\nSubject: Hi",
    "1. First\n2. Second\n3. Third",
    "True story\nFalse alarm",
    "Update the README.\nDelete the old file.",
    "Select a file from the list.",
    "for the record, if you can:\nbring cake.",
    "local time is 5 pm\nsee you",
    "git status",
    "ls -la",
    "",
    "   \n  ",
    "Hello <b>world</b>\nBye",
    "x = 1",
    "- Pictures: convert (WebP, PNG), text by OCR. PDF: shrink.\n- Checksum: SHA-256 or MD5, with progress.\n- The last choice is what a quick drop applies.",
    "- Shelf: the panel where your dropped files wait for you.\n- Clipboard: the history of everything you copied today.",
    "  cp and mv now merely warn about any failure to preserve symlink ownership.\n  Before, cp would fail with an error in that case and stop.",
    "- io: Handle clashing error codes on AIX\n- regexp: Avoid integer overflow and OOB array access",
    "- schemas: Fix compilation with pre-C99 MSVC\n- cmake: Make iconv a private dependency\n- uri: Enable Windows paths on Cygwin",
    "- Made it easier to reuse `fmt::formatter<std::string_view>` for types with\n  an implicit conversion to `std::string_view` in more cases."
];
prose.forEach((text, i) => eq("not code #" + (i + 1) + " " + JSON.stringify(text.slice(0, 24)), lang(text), null));
eq("null and undefined are not code", [Code.detect(null), Code.detect(undefined)], [null, null]);

// --- stats -----------------------------------------------------------------------------
eq("stats: lines, chars, 4 spaces", Code.stats("def f():\n    if x:\n        pass\n"), { "lines": 3, "chars": 32, "indent": { "kind": "spaces", "size": 4, "mixed": false } });
eq("stats: 2 spaces", Code.stats("{\n  \"a\": {\n    \"b\": 1\n  }\n}").indent, { "kind": "spaces", "size": 2, "mixed": false });
eq("stats: tabs", Code.stats("func f() {\n\tif x {\n\t\treturn\n\t}\n}").indent, { "kind": "tabs", "size": 0, "mixed": false });
eq("stats: tabs and spaces mixed", Code.stats("a:\n\tb\n    c\n").indent.mixed, true);
eq("stats: a space before a tab is mixed", Code.stats("x\n \tb\n").indent.mixed, true);
eq("stats: no indentation", Code.stats("a\nb").indent, { "kind": "", "size": 0, "mixed": false });
eq("stats: a comment's single space is not indentation", Code.stats("/**\n * doc\n */\nint x;").indent.kind, "");
eq("stats: one level only gives its width", Code.stats("x\n    y\n    z").indent.size, 4);
eq("stats: chars count code points, not halves", Code.stats("é😀\nb").chars, 4);
eq("stats: no final newline, same count", Code.stats("a\nb").lines, 2);
eq("stats: empty text", Code.stats(""), { "lines": 0, "chars": 0, "indent": { "kind": "", "size": 0, "mixed": false } });

// --- validJson -------------------------------------------------------------------------
eq("valid JSON", Code.validJson("{\"a\": [1, 2.5e3, true, null, \"x\\u00e9\"]}"), null);
eq("trailing comma, with its line", Code.validJson("{\n  \"a\": 1,\n  \"b\": 2,\n}"), { "line": 4, "column": 1, "error": "Trailing comma" });
eq("trailing comma in an array", Code.validJson("[1, 2,]").error, "Trailing comma");
eq("unquoted key", Code.validJson("{\n  a: 1\n}"), { "line": 2, "column": 3, "error": "Expected a quoted key" });
eq("single quotes", Code.validJson("{\"a\": 'x'}").error, "Unexpected character");
eq("missing colon", Code.validJson("{\"a\" 1}").error, "Expected a colon");
eq("missing comma", Code.validJson("[1\n 2]"), { "line": 2, "column": 2, "error": "Expected a comma" });
eq("unclosed string", Code.validJson("{\"a\": \"x\n}").error, "Unclosed string");
eq("unexpected end", Code.validJson("{\"a\": [1, 2"), { "line": 1, "column": 12, "error": "Unexpected end" });
eq("extra text", Code.validJson("{} {}").error, "Extra text after the value");
eq("bad escape", Code.validJson("[\"\\q\"]").error, "Unexpected character");
eq("Python's None", Code.validJson("{\"a\": None}").error, "Unexpected character");
eq("deep nesting stops", Code.validJson("[".repeat(1500)).error, "Nested too deeply");

// --- ansi ------------------------------------------------------------------------------
// Made-up accent slots: the fill and the glyph named after the slot
const acc = Object.fromEntries(["red", "orange", "yellow", "green", "teal", "blue", "purple", "pink"].map(n => [n, { "container": "fill-" + n, "onContainer": "glyph-" + n }]));
const dark = Code.inks(acc, false, "muted");
const light = Code.inks(acc, true, "muted");
eq("inks: black muted, white the card's, the six colours their accent slot, bright as plain", [dark.slice(0, 8), dark.slice(8), light.slice(1, 3)],
   [["muted", "fill-red", "fill-green", "fill-yellow", "fill-blue", "fill-purple", "fill-teal", ""], ["muted", "fill-red", "fill-green", "fill-yellow", "fill-blue", "fill-purple", "fill-teal", ""], ["glyph-red", "glyph-green"]]);
eq("inks: a theme without accents leaves the card's ink", [Code.inks(undefined, false, "muted").filter(i => i !== "").length, Code.ansi("\x1b[31ma")], [2, ["a"]]);
// As bat --theme=ansi prints a Python line
const batPy = "\x1b[35mdef\x1b[0m \x1b[34mf\x1b[0m(\x1b[36mx\x1b[0m):\n\t\x1b[35mreturn\x1b[0m x";
eq("ansi: colours become spans, tabs four spaces", Code.ansi(batPy, dark), [
    "<span style=\"color:fill-purple;\">def</span> <span style=\"color:fill-blue;\">f</span>(<span style=\"color:fill-teal;\">x</span>):",
    "    <span style=\"color:fill-purple;\">return</span> x"]);
eq("ansi: escapes the text", Code.ansi("\x1b[31m<a & b>\x1b[0m", dark), ["<span style=\"color:fill-red;\">&lt;a &amp; b&gt;</span>"]);
eq("ansi: bold, italic, underline, reset", Code.ansi("\x1b[1;3;4mx\x1b[22my\x1b[0mz", dark), ["<span style=\"font-weight:bold;font-style:italic;text-decoration:underline;\">x</span><span style=\"font-style:italic;text-decoration:underline;\">y</span>z"]);
eq("ansi: bright and 256-colour basics", Code.ansi("\x1b[92ma\x1b[38;5;1mb\x1b[38;5;200mc", dark), ["<span style=\"color:fill-green;\">a</span><span style=\"color:fill-red;\">b</span>c"]);
eq("ansi: true colour and backgrounds ignored", Code.ansi("\x1b[38;2;1;2;3;41ma\x1b[49;39mb", dark), ["ab"]);
eq("ansi: white is the card's ink", Code.ansi("\x1b[37mw\x1b[0m", dark), ["w"]);
eq("ansi: a colour runs on across lines", Code.ansi("\x1b[32m# a\nb\x1b[0m\n", dark), ["<span style=\"color:fill-green;\"># a</span>", "<span style=\"color:fill-green;\">b</span>"]);
eq("ansi: other escapes and control characters dropped", Code.ansi("\x1b[2Ka\x1b]x\rb\x07", dark), ["axb"]);
eq("ansi: light card picks darker inks", Code.ansi("\x1b[31ma\x1b[92mb", light), ["<span style=\"color:glyph-red;\">a</span><span style=\"color:glyph-green;\">b</span>"]);
eq("ansi: bright white is the light card's ink too", Code.ansi("\x1b[97mw", light), ["w"]);
eq("ansi: empty lines kept, empty output none", [Code.ansi("a\n\nb", dark), Code.ansi("", dark)], [["a", "", "b"], []]);

eq("plain: escaped lines", Code.plain("<x>\n\ty\n"), ["&lt;x&gt;", "    y"]);

// --- cap -------------------------------------------------------------------------------
const long = Array.from({ "length": 800 }, (_, i) => "line " + i).join("\n");
eq("cap: 500 lines at most", [Code.cap(long).lines, Code.cap(long).cut], [500, true]);
eq("cap: 64 KiB at most, whole lines", (() => {
    const c = Code.cap(("x".repeat(99) + "\n").repeat(1000));
    return [c.text.length <= 65536, c.text.endsWith("x"), c.cut];
})(), [true, true, true]);
eq("cap: one long line keeps no half character", Code.cap("a" + "😀".repeat(40000)).text.slice(-1) !== "\uD83D", true);
eq("cap: a short text stays whole", Code.cap("a\nb"), { "text": "a\nb", "cut": false, "lines": 2 });

// --- programs --------------------------------------------------------------------------
eq("bat argv: fixed flags, the language last, no text", Code.batArgv("py"), ["bat", "--no-config", "--color=always", "--paging=never", "--style=plain", "--wrap=never", "--theme=ansi", "--language", "py"]);
const check = Code.yamlArgv("check");
eq("yaml argv: isolated python3, script, mode", [check[0], check[1], check[2], check[4], Code.yamlArgv("format")[4], Code.yamlArgv("x; rm")[4]], ["python3", "-I", "-c", "check", "format", "check"]);
eq("yaml script uses safe loading only", /safe_load_all/.test(check[3]) && !/yaml\.load\(|unsafe|full_load/.test(check[3]), true);
eq("yaml answer: ok", Code.yamlAnswer("OK\n"), { "ok": true, "line": 0, "error": "", "text": "" });
eq("yaml answer: formatted", Code.yamlAnswer("OK\na: 1\n").text, "a: 1\n");
eq("yaml answer: error with its line", Code.yamlAnswer("E 3 mapping values are not allowed here\n"), { "ok": false, "line": 3, "error": "mapping values are not allowed here", "text": "" });
eq("yaml answer: PyYAML missing or noise", [Code.yamlAnswer("N\n"), Code.yamlAnswer(""), Code.yamlAnswer("Traceback")], [null, null, null]);
eq("format buttons: JSON's is the action row's, YAML's its own", [Code.formats.json.key, Code.formats.yaml.key], ["format", "yaml"]);

done();
