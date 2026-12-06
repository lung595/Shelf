.pragma library

.import "Detect.js" as Detect

// Copied code: its language (bat's --language name and the pane's badge), its figures (lines,
// characters, indentation), where a JSON text breaks, bat's ANSI colours turned into escaped
// rich text, and the fixed argv of the two programs behind the code view (bat, python3 with
// PyYAML). Pure functions so gjs tests cover them; ui/Source.qml shows the answers.

function tr(s) {
    return s;
}

// bat's name for each language (bat --list-languages) and the word on the badge
const labels = {
    "py": "Python", "bash": "Bash", "json": "JSON", "yaml": "YAML", "js": "JavaScript",
    "ts": "TypeScript", "qml": "QML", "c": "C", "cpp": "C++", "rs": "Rust", "go": "Go",
    "java": "Java", "html": "HTML", "css": "CSS", "sql": "SQL", "toml": "TOML", "lua": "Lua",
    "diff": "Diff"
};

function named(lang) {
    return { "lang": lang, "label": labels[lang] };
}

// What the view shows and bat reads: a long log would only slow the layout down
const most = { "lines": 500, "chars": 65536 };

function cap(text) {
    let t = String(text ?? "");
    let cut = false;
    if (t.length > most.chars) {
        t = t.slice(0, most.chars);
        // Whole lines only, and never half of a surrogate pair
        t = t.includes("\n") ? t.slice(0, t.lastIndexOf("\n")) : t.replace(/[\uD800-\uDBFF]$/, "");
        cut = true;
    }
    const lines = t.split("\n");
    if (lines.length > most.lines) {
        t = lines.slice(0, most.lines).join("\n");
        cut = true;
    }
    return { "text": t, "cut": cut, "lines": count(t) };
}

// Lines as an editor numbers them: a final newline does not open one more
function count(text) {
    return text === "" ? 0 : text.split("\n").length - (text.endsWith("\n") ? 1 : 0);
}

// --- detect ----------------------------------------------------------------------------
// Signs that a line belongs to a language, checked line by line. A language wins with two
// signed lines or more that make 40 % of the lines that say anything (comments and lone
// brackets left out), or 70 % with the generic code lines, so prose with one code-looking
// line stays prose. Ties go to the first.
const signs = {
    "py": [/^\s*(?:async\s+)?def\s+\w+\s*\(.*\)\s*(?:->\s*[^:]+)?:\s*(?:#.*)?$/,
           /^\s*class\s+\w+(?:\(.*\))?:\s*$/,
           /^\s*(?:from\s+[\w.]+\s+import\s+\S|import\s+[\w.]+(?:\s+as\s+\w+)?(?:\s*,\s*[\w.]+(?:\s+as\s+\w+)?)*\s*$)/,
           /^\s*(?:if|elif|while|for|with|try|except|finally|else)\b[^{};]*:\s*(?:#.*)?$/,
           /^\s*(?:pass|raise\s|yield\s|print\()/, /\bself\.\w/, /^\s*@\w+(?:\.\w+)*(?:\(.*\))?\s*$/,
           /(?:=|\bis|\breturn|\(|,)\s*(?:None|True|False)\b/, /^if __name__ == /, /\bf["'][^"']*\{/],
    "bash": [/^\s*(?:export|local|readonly|declare)\s+(?:-\w+\s+)*[A-Za-z_]\w*(?:=|\s*$)/,
             /^\s*[A-Za-z_]\w*=(?:"[^"]*"|'[^']*'|\$\S*|[^\s=;'"`(){}]*)\s*(?:#.*)?$/,
             /^\s*(?:if|elif|while|until)\s+(?:\[\[?\s|.*;\s*then\s*$)/, /^\s*(?:then|fi|do|done|esac|else)\s*(?:#.*)?$/,
             /;\s*(?:then|do)\s*$/, /^\s*for\s+\w+\s+in\s[^:]*$/, /^\s*case\s.+\sin\s*$/, /\$\(\s*[\w-]/,
             /^(?!.*`).*\$\{\w+/, /"\$\w+"/, /^[\w-]+\s*\(\)\s*\{\s*$/,
             /^\s*(?:echo|printf|cd)\s/, /^\s*(?:exit\s+\d+|set\s+-[euxo]+|trap\s+['"])/],
    "js": [/^\s*(?:export\s+(?:default\s+)?)?(?:const|let|var)\s+[\w$[{]/,
           /^\s*(?:export\s+(?:default\s+)?)?(?:async\s+)?function\b\s*\*?\s*[\w$]*\s*\(/, /=>\s*[\w$({["'`]/,
           /^\s*import\s+(?:[\w$*{][^;]*\s+from\s+)?["'][^"']+["'];?\s*$/, /\brequire\(\s*["']/,
           /\bconsole\.\w+\(/, /\b(?:document|window)\.\w/, /^\s*export\s+(?:default|const|let|function|class|async)\b/,
           /\s(?:===|!==)\s/, /\bmodule\.exports\b/, /^\s*class\s+\w+(?:\s+extends\s+[\w.]+)?\s*\{\s*$/,
           /\bnew\s+(?:Promise|Map|Set|Date|Error)\b/, /\.(?:then|map|filter|forEach|reduce)\(/, /\bthis\.\w/],
    "qml": [/^import\s+(?:Qt\w*|Quickshell|qs)\b/, /^\s*[A-Z]\w*(?:\.[A-Z]\w*)*\s*\{\s*(?:\/\/.*)?$/, /^\s*id:\s*\w+\s*$/,
            /^\s*(?:(?:readonly|required|default)\s+)*property\s+\w+(?:<\w+>)?\s+\w+/, /^\s*signal\s+\w+/,
            /^\s*on[A-Z]\w*:\s*/, /^\s*(?:anchors|font|border)\.\w+:\s/,
            /^\s*(?:width|height|x|y|z|color|text|visible|opacity|radius|spacing|source|model|delegate|implicitWidth|implicitHeight)\s*:\s*\S(?!.*[;,]\s*$)/],
    // Before C: "use std::fs" signs C++ too, and ties go to the first
    "rs": [/^\s*(?:pub(?:\([\w:]+\))?\s+)?(?:(?:async|const|unsafe)\s+)*fn\s+\w+/, /^\s*(?:pub(?:\([\w:]+\))?\s+)?(?:struct|trait|mod)\s+\w+/,
           /^\s*impl\b/, /^\s*(?:pub\s+)?use\s+\w+::/, /\blet\s+(?:mut\s+)?\w+(?:\s*:\s*[^=]+)?\s*=/, /\b\w+!\s*[(\[{]/,
           /->\s*(?:Self|Option|Result|Vec|String|&|\(|[iuf]\d+\b|bool|usize)/, /&(?:mut\s+)?(?:self|str)\b/, /^\s*#!?\[\w+/,
           /\bmatch\s+[\w.&*]+\s*\{\s*$/, /\b(?:Some|Ok|Err)\(/, /::new\(/],
    "c": [/^\s*#\s*(?:include|define|ifn?def|endif|pragma)\b/,
          /^\s*(?:(?:static|extern|inline|const|unsigned|signed)\s+)*(?:void|int|char|float|double|long|short|bool|size_t|u?int\d+_t|struct\s+\w+)\s*\**\s*\w+\s*\([^;]*\)\s*\{?\s*$/,
          /^\s*(?:(?:const|unsigned|static)\s+)*(?:int|char|float|double|long|short|bool|size_t|u?int\d+_t)\s+\**\w+(?:\[\w*\])?\s*(?:=[^=].*)?;\s*$/,
          /\b(?:printf|fprintf|malloc|free|memcpy|strlen|sizeof)\s*\(/, /\w->\w/, /^\s*(?:typedef|struct)\s+\w+/, /\bNULL\b/],
    "go": [/^package\s+\w+\s*$/, /^\s*func\s+(?:\([^)]*\)\s*)?\w+\s*\(/, /\w\s*:=\s*/, /^\s*import\s+(?:\(\s*$|"[^"]+"\s*$)/,
           /\bfmt\.\w+\(/, /^\s*(?:var|const|type)\s+\w+\s+(?:struct|interface|\[|\*|map\[|chan\b|func\b|u?int\d*\b|string\b|bool\b|float\d+\b|error\b)/,
           /\bgo\s+func\b/, /^\s*defer\s/, /\bchan\s+\w/, /\berr\s*!=\s*nil\b/],
    "java": [/^\s*(?:@\w+\s+)*(?:public|private|protected)\s+(?:(?:static|final|abstract|synchronized)\s+)*(?:class|interface|enum|record|void|int|long|double|float|boolean|char|byte|short|String|[A-Z]\w*(?:<[^>]*>)?(?:\[\])?)\s+\w+/,
             /\bSystem\.(?:out|err)\.print/, /^\s*import\s+(?:static\s+)?[\w.]+(?:\.\*)?;\s*$/,
             /^\s*@(?:Override|Test|Autowired|Deprecated|SuppressWarnings)\b/, /\bString\[\]\s+\w+/,
             /^\s*(?:final\s+)?(?:int|long|double|boolean|String|var)\s+\w+\s*=.*;\s*$/, /\bnew\s+[A-Z]\w*(?:<[^>]*>)?\(/],
    "html": [/^\s*<\/?[a-zA-Z][\w-]*(?:\s+[^<>]*)?\/?>/, /<\/[a-zA-Z][\w-]*>\s*$/],
    "css": [/^\s*(?:[.#:@*][^{};]*|(?:html|body|a|p|div|span|h[1-6]|ul|ol|li|img|input|button|table|tr|td|th|nav|header|footer|main|section|article|form|label|pre|code)(?:[\s.#:\[,>+~][^{};]*)?)\{\s*$/,
            /^\s*[a-z-]+\s*:\s*[^;{}]+;\s*(?:\/\*.*\*\/)?$/, /^\s*--[\w-]+\s*:/, /!important\b/],
    // Upper-case keywords only: "select the file from the list" stays prose
    "sql": [/^\s*(?:SELECT|FROM|WHERE|(?:(?:LEFT|RIGHT|INNER|OUTER|FULL|CROSS)\s+)*JOIN|GROUP\s+BY|ORDER\s+BY|HAVING|LIMIT|OFFSET|UNION|VALUES|INSERT\s+INTO|UPDATE|SET|DELETE\s+FROM|CREATE\s+(?:TABLE|INDEX|VIEW|UNIQUE)|ALTER\s+TABLE|DROP\s+TABLE|AND|OR|ON|WITH|RETURNING|BEGIN|COMMIT)\b/,
            /^\s*\w+\s+(?:INTEGER|INT|TEXT|VARCHAR\(\d+\)|BOOLEAN|SERIAL|BIGINT|TIMESTAMP|REAL|BLOB|DATE)\b/],
    "lua": [/^\s*local\s+(?:function\s+\w|[\w, ]+\s*=)/, /^\s*(?:local\s+)?function\s+[\w.:]+\s*\(/, /^\s*end\s*[,)]?\s*$/,
            /^\s*(?:if|elseif)\b.*\bthen\s*$/, /^\s*(?:for|while)\b.*\bdo\s*$/, /~=/, /[^.]\.\.\s*["']|["']\s*\.\.[^.]/,
            /\bnil\b/, /\brequire\s*\(?\s*["']/]
};
// Turn a JavaScript or C answer into TypeScript or C++
const typed = [/^\s*(?:export\s+)?(?:declare\s+)?(?:interface|type|enum)\s+\w+(?:<[^>]*>)?\s*(?:=|\{|extends\b)/,
               /:\s*(?:string|number|boolean|void|any|unknown|never)\b/, /\bas\s+(?:const|string|number|unknown|any)\b/,
               /^\s*(?:public|private|protected|readonly)\s+\w+\??\s*:\s*\w/, /^\s*import\s+type\s/];
const plusPlus = [/\bstd::/, /^\s*#include\s*<\w+>/, /\b(?:cout|cin|cerr)\s*<</, /^\s*(?:template\s*<|namespace\s+\w+|using\s+namespace\b)/,
                  /^\s*class\s+\w+\s*(?::\s*(?:public|private|protected)\s+\w+)?\s*\{/, /\bnullptr\b/, /\bauto\s+[&*]?\w+\s*[=:(]/,
                  /^\s*(?:public|private|protected):\s*$/];
// A line any C-like language could hold: it backs a language's own signs in a long function
// body, where most lines are calls, ifs and assignments
const generic = /[{};]\s*$|^\s*(?:if|for|while|switch)\s*\(|^\s*(?:return|break|continue)\b[^.!?]*$|^\s*(?:case\s.*|default):\s*$|\w\([^()]*\)\s*$|^\s*[\w.\[\]]+\s*(?:[-+*\/%|&^]|<<|>>)?=\s*[^=\s]/;
// Lines that say nothing about the language: comments and lone brackets
const quiet = /^\s*(?:#(?:\s|$|#|!)|\/\/|--(?:\s|$)|\/\*|\*(?:\s|\/|$)|<!--|[\]\[{}()<>;,]+\s*$)/;

// { lang, label } of a copied text that is code, null for prose, a link, a word or a command line.
// A one-line text is code only as JSON or an SQL statement.
function detect(text) {
    const t = cap(String(text ?? "").replace(/\r\n?/g, "\n")).text.trim();
    if (t === "")
        return null;
    if (/^[\[{]/.test(t) && (Detect.isJson(t) || /[\]}]$/.test(t) && /"[^"\n]*"\s*:/.test(t)))
        return named("json");
    const lines = t.split("\n").filter(line => line.trim() !== "");
    if (lines.length < 2)
        return statement(t) ? named("sql") : null;
    const bang = /^#!\s*(\S+)(?:\s+(\S+))?/.exec(lines[0]);
    if (bang) {
        const prog = (/\/env$/.test(bang[1]) ? bang[2] ?? "" : bang[1]).replace(/^.*\//, "");
        const lang = /^python/.test(prog) ? "py" : /^(?:ba|z|k|da)?sh$/.test(prog) ? "bash" : /^(?:node|deno|bun)$/.test(prog) ? "js" : /^lua/.test(prog) ? "lua" : "";
        if (lang)
            return named(lang);
    }
    if (/^diff --git /m.test(t) || /^--- \S/m.test(t) && /^\+\+\+ \S/m.test(t) || /^@@ -\d+(?:,\d+)? \+\d+(?:,\d+)? @@/m.test(t))
        return named("diff");
    if (/^import\s+(?:Qt\w*|Quickshell|qs)\b/m.test(t) && /^\s*[A-Z]\w*\s*\{/m.test(t))
        return named("qml");
    if (/^\s*#\s*include\s*[<"]/m.test(t))
        return named(lines.some(line => plusPlus.some(re => re.test(line))) ? "cpp" : "c");
    if (/^package\s+\w+\s*$/m.test(t) && /^\s*(?:func|import)\b/m.test(t))
        return named("go");
    if (/^package\s+[\w.]+;\s*$/m.test(t) || /^import\s+javax?\.[\w.*]+;\s*$/m.test(t))
        return named("java");
    if (/^\s*<!doctype html|^\s*<html[\s>]/i.test(t))
        return named("html");
    if (yamlish(lines))
        return named("yaml");
    if (tomlish(lines))
        return named("toml");
    if (statement(t))
        return named("sql");
    const said = lines.filter(line => !quiet.test(line));
    let best = "", score = 0, signed = [];
    for (const lang in signs) {
        const own = said.map(line => !prosy(line) && (signs[lang].some(re => re.test(line)) || lang === "bash" && Detect.isCommand(line)
                             || lang === "js" && typed.some(re => re.test(line)) || lang === "c" && plusPlus.some(re => re.test(line))));
        const n = own.filter(Boolean).length;
        if (n > score) {
            best = lang;
            score = n;
            signed = own;
        }
    }
    if (score < 2 || score < said.length * 0.4 && said.filter((line, i) => signed[i] || !prosy(line) && generic.test(line)).length < said.length * 0.7)
        return null;
    if (best === "js" && said.some(line => typed.some(re => re.test(line))))
        return named("ts");
    if (best === "c" && said.some(line => plusPlus.some(re => re.test(line))))
        return named("cpp");
    return named(best);
}

// A line of prose: six words or more (a YAML value: four), nearly all plain words, and no code
// ending. It signs no language, so a wrapped release note that starts with "cp and mv now..."
// stays prose.
function prosy(s, least = 6) {
    const t = s.trim();
    if (/[:{;=(\\]$/.test(t))
        return false;
    const words = t.split(/\s+/);
    return words.length >= least && words.filter(w => /^[-*(`"']*[A-Za-z][A-Za-z'’-]*[`"')]*[.,;:!?)]*$/.test(w)).length >= words.length * 0.8;
}

// "SELECT * FROM users": its first keyword in capitals, or a lower-case one ended by ";"
function statement(t) {
    const verb = /^(select|insert|update|delete|create|alter|drop|with)\b/i.exec(t);
    if (!verb)
        return false;
    return verb[1] === verb[1].toUpperCase() ? /\b(?:FROM|INTO|SET|TABLE|INDEX|VIEW|AS|VALUES)\b/.test(t)
                                             : /\b(?:from|into|set|table|index|view|as|values)\b/i.test(t) && /;\s*$/.test(t);
}

// Every line a key, a list item or a document marker; two keys or more, and some nesting
// (a key under another one, or inside a list item), so "Note: x / Todo: y" stays prose.
// A flat list needs three lower-case keys or more, as YAML's names are and headers are not.
// Keys have no spaces. Block scalars (key: |) skip their deeper lines. A value that reads as a
// sentence, or holds ": " unquoted (YAML refuses it), makes a Markdown list of notes, and so
// does a list where half the values are prose.
const sentence = /^\S+(?:\s+\S+){3,}[.!?]$/;
function yamlish(lines) {
    let keys = 0, lower = 0, said = 0, prose = 0, nested = false, marker = false, block = -1;
    for (const raw of lines) {
        const indent = raw.search(/\S/);
        if (block >= 0 && indent > block)
            continue;
        block = -1;
        const line = raw.trim();
        if (line.startsWith("#"))
            continue;
        if (/^(?:---|\.\.\.)(?:\s.*)?$|^%(?:YAML|TAG)\s/.test(line)) {
            marker = true;
            continue;
        }
        if (raw.slice(0, indent).includes("\t"))
            return false;
        const item = /^-(?:\s+(.*)|$)/.exec(line);
        const rest = item ? item[1] ?? "" : line;
        if (rest === "")
            continue;
        const key = /^(?:"[^"]*"|'[^']*'|[\w.\/$@-]+)\s*:(?:\s+(.*)|$)/.exec(rest);
        const value = key ? key[1] ?? "" : rest;
        if (!/^["']/.test(value) && (/:\s/.test(value) || sentence.test(value)))
            return false;
        said++;
        if (prosy(value, 4))
            prose++;
        if (!key) {
            // An indented "- one" under a key nests; a flush one may be a to-do list under "Todo:"
            if (item) {
                nested = nested || indent > 0;
                continue;
            }
            return false;
        }
        keys++;
        if (/^[a-z_][a-z0-9_.-]*\s*:/.test(rest))
            lower++;
        if (item || indent > 0)
            nested = true;
        if (/^[|>][-+]?\d*\s*(?:#.*)?$/.test(key[1] ?? ""))
            block = indent;
    }
    return prose * 2 < said && (keys >= 2 && (nested || marker) || keys >= 3 && lower === keys);
}

// Every line a [table], a key = value (a space before "=": a shell's VAR=x has none) or
// the rest of a multi-line array or string
function tomlish(lines) {
    let keys = 0, tables = 0, open = 0, quote = "";
    for (const raw of lines) {
        const line = raw.trim();
        if (quote) {
            if (line.includes(quote))
                quote = "";
            continue;
        }
        if (open > 0) {
            open += depth(line);
            continue;
        }
        if (line.startsWith("#"))
            continue;
        if (/^\[\[?[\w."' -]+\]\]?$/.test(line)) {
            tables++;
            continue;
        }
        const pair = /^[\w"'-]+(?:\s*\.\s*[\w"'-]+)*\s+=\s*(.+)$/.exec(line);
        if (!pair || !/^(?:"|'|[-+]?\d|true\b|false\b|\[|\{|inf\b|nan\b)/.test(pair[1]))
            return false;
        keys++;
        const triple = /^("""|''')/.exec(pair[1]);
        if (triple && !pair[1].slice(3).includes(triple[1]))
            quote = triple[1];
        else if (pair[1].startsWith("["))
            open = depth(pair[1]);
    }
    return keys >= 1 && keys + tables >= 2;
}

function depth(s) {
    return (s.match(/\[/g) ?? []).length - (s.match(/\]/g) ?? []).length;
}

// --- figures ---------------------------------------------------------------------------
// { lines, chars, indent: { kind: "spaces" | "tabs" | "", size, mixed } }. chars counts code
// points. The size is the step most lines go in by; one-space runs (a comment's " * ") are
// not indentation.
function stats(text) {
    const t = String(text ?? "");
    const lines = t.split("\n");
    if (lines.length > 1 && lines[lines.length - 1] === "")
        lines.pop();
    let tabs = 0, spaces = 0, mixed = false, last = 0;
    const steps = {};
    for (const line of lines) {
        if (line.trim() === "")
            continue;
        const lead = /^[ \t]*/.exec(line)[0];
        if (lead.includes("\t")) {
            tabs++;
            mixed = mixed || lead.includes(" \t");
            continue;
        }
        if (lead.length >= 2)
            spaces++;
        const step = lead.length - last;
        if (step >= 2)
            steps[step] = (steps[step] ?? 0) + 1;
        last = lead.length;
    }
    const sizes = Object.keys(steps).map(Number).sort((a, b) => steps[b] - steps[a] || a - b);
    const widths = lines.map(line => /^ */.exec(line)[0].length).filter(w => w >= 2);
    const kind = tabs > spaces ? "tabs" : spaces > 0 ? "spaces" : "";
    return {
        "lines": count(t),
        "chars": t.length - (t.match(/[\uD800-\uDBFF][\uDC00-\uDFFF]/g) ?? []).length,
        "indent": {
            "kind": kind,
            "size": kind === "spaces" ? sizes[0] ?? Math.min(...widths) : 0,
            "mixed": mixed || tabs > 0 && spaces > 0
        }
    };
}

// --- JSON ------------------------------------------------------------------------------
// null for valid JSON, else { line, column, error }: where a hand scan of the text finds the
// first fault, since JSON.parse's own message differs between engines and is not translated
function validJson(text) {
    const s = String(text ?? "");
    try {
        JSON.parse(s);
        return null;
    } catch (e) {}
    let i = 0, nest = 0;
    const fail = error => {
        throw { "at": i, "error": error };
    };
    const gap = () => {
        while (i < s.length && " \t\n\r".includes(s[i]))
            i++;
        if (i >= s.length)
            fail(tr("Unexpected end"));
    };
    const literal = /-?(?:0|[1-9]\d*)(?:\.\d+)?(?:[eE][+-]?\d+)?|true|false|null/y;
    function string() {
        i++;
        while (i < s.length) {
            const c = s[i];
            if (c === "\"")
                return i++;
            if (c === "\n")
                fail(tr("Unclosed string"));
            if (c < " " || c === "\\" && !/^\\(?:["\\\/bfnrt]|u[0-9a-fA-F]{4})/.test(s.slice(i, i + 6)))
                fail(tr("Unexpected character"));
            i += c === "\\" ? s[i + 1] === "u" ? 6 : 2 : 1;
        }
        fail(tr("Unclosed string"));
    }
    function value() {
        gap();
        const c = s[i];
        if (c === "{" || c === "[")
            return group(c === "{" ? "}" : "]");
        if (c === "\"")
            return string();
        literal.lastIndex = i;
        if (!literal.test(s))
            fail(tr("Unexpected character"));
        i = literal.lastIndex;
    }
    function group(close) {
        if (++nest > 1000)
            fail(tr("Nested too deeply"));
        i++;
        gap();
        if (s[i] === close)
            return i++, nest--;
        for (;;) {
            if (close === "}") {
                gap();
                if (s[i] !== "\"")
                    fail(tr("Expected a quoted key"));
                string();
                gap();
                if (s[i] !== ":")
                    fail(tr("Expected a colon"));
                i++;
            }
            value();
            gap();
            if (s[i] === close)
                return i++, nest--;
            if (s[i] !== ",")
                fail(tr("Expected a comma"));
            i++;
            gap();
            if (s[i] === close)
                fail(tr("Trailing comma"));
        }
    }
    let error = tr("Unexpected character");
    try {
        value();
        while (i < s.length && " \t\n\r".includes(s[i]))
            i++;
        if (i < s.length)
            fail(tr("Extra text after the value"));
    } catch (e) {
        if (e.at === undefined)
            throw e;
        error = e.error;
    }
    const before = s.slice(0, i);
    return { "line": before.split("\n").length, "column": i - before.lastIndexOf("\n"), "error": error };
}

// --- colours ---------------------------------------------------------------------------
// bat --theme=ansi names terminal colours, not hues: each takes a token of the theme the code
// card sits on. Black is the muted ink (Theme.surfaceVariantText), white the card's own (""),
// the six others DMS's accent slots (Theme.accents), bright ones the same as plain ones
const ansiSlots = ["", "red", "green", "yellow", "blue", "purple", "teal", ""];

// The 16 inks for ansi(): a slot's fill on a dark card, its glyph on a light one (as the face's
// accentOf); "" for the card's ink, also when the theme has no such slot
function inks(accents, light, muted) {
    const row = ansiSlots.map((slot, i) => i === 0 ? String(muted ?? "") : accents?.[slot] ? String(light === true ? accents[slot].onContainer : accents[slot].container) : "");
    return row.concat(row);
}

// Text made safe for Qt's rich text; tabs as four spaces, other control characters dropped
function escape(s) {
    return s.replace(/[\x00-\x08\x0b-\x1f\x7f]/g, "").replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;").replace(/\t/g, "    ");
}

// bat's output as one escaped rich-text string per line. SGR codes only: reset, bold, italic,
// underline, the 16 colours (30-37, 90-97, 38;5;0-15); 256 and true colours fall back to the
// ink, backgrounds and every other escape are dropped. palette: the 16 inks (inks()), none for no colour.
function ansi(output, palette) {
    return spans(output, palette).map(line => line.map(s => s.css ? "<span style=\"" + s.css + "\">" + escape(s.text) + "</span>" : escape(s.text)).join(""));
}

// The same lines as runs of their own characters, unescaped: [[{ text, css }]], css "" for the
// ink. The Markdown editor paints a fenced block with them, character for character
function spans(output, palette) {
    palette = palette ?? [];
    const lines = [];
    let line = [], ink = -1, bold = false, italic = false, under = false;
    const add = text => {
        const css = (palette[ink] ? "color:" + palette[ink] + ";" : "") + (bold ? "font-weight:bold;" : "")
                  + (italic ? "font-style:italic;" : "") + (under ? "text-decoration:underline;" : "");
        line.push({ "text": text, "css": css });
    };
    const sgr = codes => {
        const n = codes.split(";").map(c => c === "" ? 0 : Number(c));
        for (let i = 0; i < n.length; i++) {
            const p = n[i];
            if (p === 0) {
                ink = -1;
                bold = italic = under = false;
            } else if (p === 1 || p === 22)
                bold = p === 1;
            else if (p === 3 || p === 23)
                italic = p === 3;
            else if (p === 4 || p === 24)
                under = p === 4;
            else if (p >= 30 && p <= 37 || p >= 90 && p <= 97)
                ink = p < 90 ? p - 30 : p - 82;
            else if (p === 39)
                ink = -1;
            else if (p === 38 || p === 48) {
                if (p === 38 && n[i + 1] === 5)
                    ink = n[i + 2] < 16 ? n[i + 2] : -1;
                i += n[i + 1] === 5 ? 2 : n[i + 1] === 2 ? 4 : 1;
            }
        }
    };
    const token = /\x1b\[([0-9;?]*)[ -\/]*([@-~])|\x1b[^\[]?|([^\x1b\n]+)|\n/g;
    let m;
    while ((m = token.exec(output)) !== null) {
        if (m[3] !== undefined)
            add(m[3]);
        else if (m[0] === "\n") {
            lines.push(line);
            line = [];
        } else if (m[2] === "m")
            sgr(m[1]);
    }
    if (line.length > 0)
        lines.push(line);
    return lines;
}

// The same lines without colours, for when bat is missing or has not answered yet
function plain(text) {
    const lines = String(text ?? "").split("\n");
    if (lines.length > 1 && lines[lines.length - 1] === "")
        lines.pop();
    return lines.map(escape);
}

// --- programs --------------------------------------------------------------------------
// The text goes on stdin, never in these arguments; --no-config keeps a user's bat setup
// (pager, decorations, wrapping) out of the view
function batArgv(lang) {
    return ["bat", "--no-config", "--color=always", "--paging=never", "--style=plain", "--wrap=never", "--theme=ansi", "--language", lang];
}

// PyYAML on stdin. First line: OK, "E <line> <problem>" or N (PyYAML missing); in "format"
// mode the formatted text follows OK. safe_* only: no tag builds an object.
const yamlScript = [
    "import sys",
    "try:",
    "    import yaml",
    "except ImportError:",
    "    print('N'); sys.exit(0)",
    "try:",
    "    docs = list(yaml.safe_load_all(sys.stdin.read()))",
    "except yaml.YAMLError as e:",
    "    m = getattr(e, 'problem_mark', None)",
    "    print('E', m.line + 1 if m else 0, (getattr(e, 'problem', None) or 'invalid YAML').replace(chr(10), ' '))",
    "    sys.exit(0)",
    "print('OK')",
    "if sys.argv[1] == 'format':",
    "    sys.stdout.write(yaml.safe_dump_all(docs, sort_keys=False, allow_unicode=True, default_flow_style=False, indent=2))"
].join("\n");

function yamlArgv(mode) {
    return ["python3", "-I", "-c", yamlScript, mode === "format" ? "format" : "check"];
}

// { ok, line, error, text } from the script's output; null when PyYAML is missing or the output
// is not the script's
function yamlAnswer(out) {
    const s = String(out ?? "");
    const first = s.split("\n")[0];
    if (first === "OK")
        return { "ok": true, "line": 0, "error": "", "text": s.slice(3) };
    const bad = /^E (\d+) (.*)$/.exec(first);
    return bad ? { "ok": false, "line": Number(bad[1]), "error": bad[2], "text": "" } : null;
}

// The Format button of the code view: JSON's is the action row's own, YAML's goes through PyYAML
const formats = {
    "json": { "icon": "data_object", "label": "Format", "run": "", "done": "", "ok": true, "choices": [], "key": "format" },
    "yaml": { "icon": "data_object", "label": "Format", "run": "", "done": "", "ok": true, "choices": [], "key": "yaml" }
};
