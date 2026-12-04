// For tests/clip-e2e.sh, which checks core/Clip.js and the real programs together: prints the
// job Clip.js builds for the paths given, as scripts/clip.py reads it on its stdin; or, with
// --call, what one of its functions gives for JSON arguments (an argv to run, a pick).
// Usage: gjs tests/clip-job.js [--primary] PATH...
//        gjs tests/clip-job.js --call NAME 'JSON ARRAY OF ARGUMENTS'
imports.searchPath.unshift(imports.system.programPath.replace(/\/[^\/]*$/, ""));
const { load } = imports.lib;
const Clip = load("Clip.js");
print(JSON.stringify(ARGV[0] === "--call" ? Clip[ARGV[1]](...JSON.parse(ARGV[2])) : Clip.job(ARGV.filter(a => a !== "--primary"), ARGV.includes("--primary"))));
