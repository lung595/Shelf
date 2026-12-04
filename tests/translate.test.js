// core/Translate.js: where the translator lives, the fixed argv of scripts/translate.py (never
// the text, never a language code the index does not have), the worker's lines read and written,
// the models a pair needs (through English when there is no direct one), a text a program wrapped
// made whole again (a list, a greeting and an address keep their line breaks), the cut of a long
// text and the key a translation is kept under.
// Run from the plugin root: gjs tests/translate.test.js (or every file: sh tests/run.sh)
imports.searchPath.unshift(imports.system.programPath ? imports.system.programPath.replace(/\/[^\/]*$/, "") : "tests");
const { load, eq, done } = imports.lib;
const T = load("Translate.js");

const home = T.home("/home/u/.local/share");
const script = "/p/scripts/translate.py";
eq("the translator's folder and its python", [home, T.python(home)], ["/home/u/.local/share/dms-shelf/translate", "/home/u/.local/share/dms-shelf/translate/venv/bin/python"]);
eq("the worker, in a network of its own when the kernel allows", [T.serveArgv(home, script, true), T.serveArgv(home, script, false)],
   [["unshare", "-rn", "--", home + "/venv/bin/python", "-I", script, "serve", home], [home + "/venv/bin/python", "-I", script, "serve", home]]);
eq("status, install and model", [T.statusArgv(home, script), T.installArgv(script, home, "en", "fr"), T.modelArgv(home, script, "de", "fr")],
   [[home + "/venv/bin/python", "-I", script, "status", home], ["python3", "-I", script, "install", home, "en", "fr"], [home + "/venv/bin/python", "-I", script, "model", home, "de", "fr"]]);
eq("a code the index does not have never reaches an argv", [T.installArgv(script, home, "en", "xx"), T.installArgv(script, home, "--help", "fr"), T.modelArgv(home, script, "en; rm -rf ~", "fr"), T.modelArgv(home, script, "", "fr")], [null, null, null, null]);
eq("only Shelf's own folder is removed", [T.removeArgv(home), T.removeArgv("/home/u"), T.removeArgv("/"), T.removeArgv(""), T.removeArgv("/home/u/../dms-shelf/translate"), T.removeArgv("dms-shelf/translate")],
   [["rm", "-rf", "--", home], null, null, null, null, null]);
eq("the jail's probe and a PDF's first pages", [T.jailArgv(), T.pdfArgv("/a/b.pdf"), T.pdfArgv("-x.pdf")],
   [["unshare", "-rn", "true"], ["pdftotext", "-l", "5", "-enc", "UTF-8", "/a/b.pdf", "-"], ["pdftotext", "-l", "5", "-enc", "UTF-8", "./-x.pdf", "-"]]);

const nasty = "line one\nline \"two\"\r\n\u2028three\u2029 \\ end";
const line = T.request(7, "en", "fr", nasty);
eq("a request is one line whatever the text holds, and reads back whole", [line.endsWith("\n"), line.slice(0, -1).split(/[\n\r\u2028\u2029]/).length, JSON.parse(line)], [true, 1, { "id": 7, "from": "en", "to": "fr", "text": nasty }]);

eq("the paragraphs still to come: empty lines are none, 0 once every line was answered", [T.left("a\n\nb\n \nc", 0), T.left("a\n\nb\n \nc", 1), T.left("a\n\nb\n \nc", 3), T.left("a\n\nb\n \nc", 5), T.left("", 0)], [3, 2, 1, 0, 0]);

eq("the worker's lines", [
    T.answer('{"ready":true,"pairs":[["en","fr"],["xx","fr"],"junk"]}'),
    T.answer('{"id":3,"part":"Bonjour"}'),
    T.answer('{"id":3,"ok":true,"text":"Bonjour\\nle monde"}'),
    T.answer('{"id":3,"ok":false,"error":"model"}'),
    T.answer('{"id":3,"ok":false}')],
   [{ "ready": true, "pairs": [["en", "fr"]] }, { "id": 3, "part": "Bonjour" }, { "id": 3, "ok": true, "text": "Bonjour\nle monde" }, { "id": 3, "ok": false, "error": "model" }, { "id": 3, "ok": false, "error": "failed" }]);
eq("junk, half a line, another shape: nothing", [T.answer("Loading model…"), T.answer('{"id":3,"par'), T.answer("[1]"), T.answer("null"), T.answer('{"id":"3","part":"x"}'), T.answer('{"id":3}')], [null, null, null, null, null, null]);
eq("status's line", [T.status('{"engine": true, "pairs": [["en", "fr"]]}\n'), T.status('{"engine": false, "pairs": []}'), T.status(""), T.status("Traceback")], [{ "engine": true, "pairs": [["en", "fr"]] }, null, null, null]);

eq("an install's progress lines", [T.progress("P venv -1 -1"), T.progress("P engine 30 60"), T.progress("P model 32000000 65000000\n"), T.progress("P finish -1 -1"), T.progress("P model 9 0")],
   [{ "step": "venv", "share": -1, "done": -1, "total": -1 }, { "step": "engine", "share": 0.5, "done": 30, "total": 60 }, { "step": "model", "share": 32 / 65, "done": 32000000, "total": 65000000 }, { "step": "finish", "share": -1, "done": -1, "total": -1 }, { "step": "model", "share": -1, "done": 9, "total": 0 }]);
eq("any other line is no progress", [T.progress("Collecting torch"), T.progress("P other 1 2"), T.progress("P model x y"), T.progress("")], [null, null, null, null]);
eq("each step in words", [T.stepWords(T.progress("P venv -1 -1")), T.stepWords(T.progress("P engine 30 60")), T.stepWords(T.progress("P model 32000000 65000000")), T.stepWords(T.progress("P model -1 -1")), T.stepWords(T.progress("P finish -1 -1"))],
   [["Preparing a private Python…", []], ["Fetching Argos Translate… %1 %", [50]], ["Downloading the language model… %1 of %2 MB", [32, 65]], ["Downloading the language model…", []], ["Finishing…", []]]);

eq("each step's title alone, and where it is among a whole install's three", ["P venv -1 -1", "P engine 30 60", "P model 1 2", "P finish -1 -1"].map(l => [T.stepTitle(T.progress(l)), T.stage(T.progress(l))]),
   [["Preparing a private Python", 1], ["Fetching Argos Translate", 2], ["Downloading the %1 model", 3], ["Finishing", 3]]);
eq("a language's name inside a sentence: English keeps its capital, a translation loses it", [T.inline("German", "German"), T.inline("German", "Allemand")], ["German", "allemand"]);

const both = [["en", "fr"], ["de", "en"]];
eq("the way from one language to another: direct, through English, none", [T.route("en", "fr", both), T.route("de", "fr", both), T.route("fr", "de", both), T.route("fr", "fr", both), T.route("xx", "fr", both), T.route("es", "pt", T.offered)],
   [[["en", "fr"]], [["de", "en"], ["en", "fr"]], null, null, null, [["es", "pt"]]]);
eq("what must be downloaded, with its size", [T.needs("en", "fr", []), T.needs("de", "fr", [["en", "fr"]]), T.needs("de", "fr", []), T.needs("de", "fr", both), T.needs("xx", "fr", []), T.needs("fr", "fr", [])],
   [{ "pairs": [["en", "fr"]], "mb": 65 }, { "pairs": [["de", "en"]], "mb": 151 }, { "pairs": [["de", "en"], ["en", "fr"]], "mb": 216 }, { "pairs": [], "mb": 0 }, null, null]);
eq("fifty languages, each with a name and a way to and from English", [T.langs.length, T.langs.every(c => T.names[c] !== "" && (c === "en" || T.route(c, "en", T.offered) && T.route("en", c, T.offered))), T.nameOf("fr"), T.nameOf("xx")], [50, true, "French", "XX"]);

const para = "One sentence here. ".repeat(140).trim();
const long = para + "\n\n" + para + "\n\n" + para;
const c = T.cut(long);
eq("a long text is cut at a paragraph's end", [c.cut, c.text.length <= T.most.chars, c.text === para + "\n\n" + para.slice(0, 0) + para || c.text.endsWith("here.")], [true, true, true]);
eq("one long paragraph is cut at a sentence's end, one long word where it must", [T.cut("Word after word. ".repeat(400)).text.endsWith("word."), T.cut("x".repeat(6000)).text.length], [true, 5000]);
eq("a short text is whole, its line ends made plain", T.cut("  One\r\nTwo  "), { "text": "One\nTwo", "cut": false });

const wrapped = "Please restart the service before you apply the update,\notherwise the changes will not take effect. Thank you for\nyour patience.";
eq("a sentence a program wrapped is one line again: no half is translated alone", T.unwrap(wrapped), "Please restart the service before you apply the update, otherwise the changes will not take effect. Thank you for your patience.");
eq("paragraphs stay apart, however many empty lines or a page break stand between", T.unwrap("First paragraph, long enough to be taken for prose by the rule.\n\n\n  \nSecond one.\fThird, on the next page."), "First paragraph, long enough to be taken for prose by the rule.\n\nSecond one.\n\nThird, on the next page.");
eq("a short line ended on purpose: the greeting keeps its line break, the wrapped lines under it join", T.unwrap("Hi Camille,\nThanks for sending the draft so quickly. I read it on the\ntrain this morning."), "Hi Camille,\nThanks for sending the draft so quickly. I read it on the train this morning.");
eq("a list keeps its items, a wrapped item is made whole", T.unwrap("Before the meeting, everyone should do the following things:\n- read the draft that was sent on Monday, all of it, to the\n  last page\n- send your notes\n2. come on time"), "Before the meeting, everyone should do the following things:\n- read the draft that was sent on Monday, all of it, to the last page\n- send your notes\n2. come on time");
eq("a narrow column: a line that goes on in small letters joins the one before", T.unwrap("Please restart the service\nbefore you apply the update.\nThank you."), "Please restart the service before you apply the update.\nThank you.");
eq("short lines only (an address) keep every line break", T.unwrap("John Smith\r\n12 Baker Street\r\nLondon"), "John Smith\n12 Baker Street\nLondon");
eq("a word cut at a line's end is made whole; Japanese lines join with no space", [T.unwrap("The committee has not yet decided whether the new imple-\nmentation will be adopted this year."), T.unwrap("これは長い文章のテストです。これは長い文章のテストです。これは長い文章のテストです。こ\nれは長い文章のテストです。")],
   ["The committee has not yet decided whether the new implementation will be adopted this year.", "これは長い文章のテストです。これは長い文章のテストです。これは長い文章のテストです。これは長い文章のテストです。"]);
eq("what is cut for the translator is unwrapped first", T.cut(wrapped).text.includes("\n"), false);

eq("the key differs by language and by text, and never holds the text", [T.key("en", "fr", "hello") === T.key("en", "fr", "hello"), T.key("en", "fr", "hello") === T.key("de", "fr", "hello"), T.key("en", "fr", "hello") === T.key("en", "fr", "hallo"), /^[0-9a-f]{16}$/.test(T.key("en", "fr", "hello"))], [true, false, false, true]);

eq("my language: the setting, the system's for auto", [T.fromLocale("fr_FR.UTF-8"), T.fromLocale("fr-CA"), T.fromLocale("de"), T.fromLocale("C"), T.fromLocale(""), T.fromLocale("xx_YY"),
    T.my({ "myLanguage": "auto" }, "fr_FR"), T.my({ "myLanguage": "de" }, "fr_FR"), T.my({ "myLanguage": "bogus" }, "fr_FR"), T.my(null, "en_US")],
   ["fr", "fr", "de", "en", "en", "en", "fr", "de", "fr", "en"]);

done();
