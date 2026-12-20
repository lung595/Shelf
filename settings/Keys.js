.pragma library

.import "../core/Translate.js" as Translate

// Every setting of Shelf in one place: its key in DMS's plugin settings, its default and, for a
// choice, the values it may take. The settings page builds its widgets from here and the daemon
// reads the same table (read()), so a key or a default is never spelled twice. Pure, so
// tests/settings.test.js checks it.
//
// DMS's selection widget saves its value as a string ("24"); read() gives it back in the type of
// the default, and anything else (a hand-edited file, an old value) falls back to the default.
// A list keeps each item once: the favourite folders their absolute paths, five at most; the
// ignored apps their app ids (letters, digits, dot, dash, underscore), twenty at most; the
// languages never translated their codes, only those the Argos index has. The text languages,
// typed by hand, become tesseract's codes joined by "+" ("jpn, Vie" is "jpn+vie"), each once,
// anything else left out: a language's name ("french") and the script detection's osd too.

var SETTINGS = {
    // General
    "lifetime": { "def": 24, "choices": [1, 8, 24, 72, 168, 0] },  // hours an unpinned shelf item stays; 0: Unlimited, never
    "emptyAfterDrop": { "def": false },
    "keepAcrossReboots": { "def": false },
    "autoShots": { "def": false },  // new pictures of the Screenshots folder land on the shelf
    "clipboardClick": { "def": "paste", "choices": ["paste", "copy"] },
    "typeFilters": { "def": true },  // a leading is:image, is:link... narrows the clipboard search
    "favourites": { "def": [] },  // up to five folders "Copy to" offers, absolute paths
    // Places: the tiles above the shelf (ids of PLACES), in their order, those hidden; a USB drive plugged
    "placeOrder": { "def": ["recents", "downloads", "screenshots", "proton", "usb", "phone"] },
    "placesHidden": { "def": [] },
    "tileDetails": { "def": true },  // the line under a tile's name; off, only state lines stay (Offline, Sending…)
    "usbMount": { "def": false },  // a trusted drive plugged is mounted at once; any other waits for a click
    "usbNotify": { "def": true },  // a drive plugged shows in the Island, with Mount, or Open and Eject
    "usbOpen": { "def": false },  // a trusted drive mounted opens its files in Shelf
    "usbTrusted": { "def": [], "max": 20 },  // "serial|uuid|name" per trusted drive (core/Drive.js trust)
    // New files: what was just made in these folders is offered above the shelf (core/Arrivals.js)
    "newFiles": { "def": true },
    "newNotify": { "def": true },  // a new file shows in the Island too, with what to do with it
    "newPictures": { "def": true },  // Pictures and its folders (Screenshots, Camera)
    "newVideos": { "def": true },  // Videos and its folders (a recorder's own)
    "newDownloads": { "def": true },
    "newFolders": { "def": [] },  // up to five more folders, absolute paths, watched flat
    // Secrets: one switch per detector (see DETECTORS), the delays in seconds, and "never on disk"
    "detectTokens": { "def": true },
    "detectPrivateKeys": { "def": true },
    "detectJwt": { "def": true },
    "detectCards": { "def": true },
    "detectIban": { "def": true },
    "detectOtp": { "def": true },
    "detectPasswords": { "def": true },
    "detectPasswordManagers": { "def": true },
    "otpSeconds": { "def": 60, "choices": [30, 60, 120, 300] },
    "otherSeconds": { "def": 300, "choices": [60, 300, 900, 1800] },
    "neverOnDisk": { "def": true },
    "ignoreApps": { "def": [], "max": 20 },  // app ids whose copies leave the history, never held
    "privateMinutes": { "def": 10, "choices": [5, 10, 30, 60] },  // how long private mode lasts
    // Actions: the first choice of a quick drop (Catalogue choice ids), quality, where results go
    "imageFormat": { "def": "webp", "choices": ["webp", "png", "jpg", "avif"] },
    "audioFormat": { "def": "mp3", "choices": ["mp3", "flac", "ogg", "wav"] },
    "checksum": { "def": "sha256", "choices": ["sha256", "sha1", "md5"] },
    "quality": { "def": "balanced", "choices": ["smaller", "balanced", "better"] },
    "results": { "def": "shelf", "choices": ["shelf", "beside"] },
    // Text in pictures: tesseract's languages typed by hand (its codes, as its -l takes them; ""
    // is the system's language and English, core/Catalogue.js langs), and reading the selected
    // picture unasked
    "ocrLangs": { "def": "" },
    "liveText": { "def": true },
    // Translation: offered at all, the language texts are translated into ("auto" follows the
    // system's), and the languages left as they are (codes of the Argos index)
    "translate": { "def": true },
    "myLanguage": { "def": "auto", "choices": ["auto"].concat(Translate.langs) },
    "neverTranslate": { "def": [], "max": 20 },
    // What "Search the web" opens for text selected in a picture (core/Ocr.js engines)
    "webSearch": { "def": "duckduckgo", "choices": ["duckduckgo", "google", "bing", "brave", "ecosia", "qwant", "startpage"] },
    // Music in previews: lyrics asked online (LRCLIB gets the title, artist, album and length,
    // never the file), and the volume the player starts at
    "onlineLyrics": { "def": true },
    "musicVolume": { "def": 100, "choices": [25, 50, 75, 100] },
    // Cloud
    "cloudShare": { "def": false },
    // Advanced: "auto" is the Island when it can host Shelf, else the window
    "host": { "def": "auto", "choices": ["auto", "island", "window"] }
};

// The tiles a place setting may name, in their order out of the box
var PLACES = SETTINGS.placeOrder.def;

var DEFAULTS = {};
for (const key in SETTINGS)
    DEFAULTS[key] = SETTINGS[key].def;

// Detect.secret() types each detector switch covers. A type no switch names stays detected.
var DETECTORS = {
    "detectTokens": ["github", "gitlab", "slack", "stripe", "aws", "google", "openai"],
    "detectPrivateKeys": ["pem"],
    "detectJwt": ["jwt"],
    "detectCards": ["card"],
    "detectIban": ["iban"],
    "detectOtp": ["otp"],
    "detectPasswords": ["password"]
};

// The saved value `raw` of `key` in the type of its default, or the default when it does not fit
function value(key, raw) {
    const s = SETTINGS[key];
    if (!s)
        return undefined;
    let v = raw;
    if (key === "placeOrder" || key === "placesHidden") {
        const known = (Array.isArray(raw) ? raw : []).filter((p, i, a) => PLACES.indexOf(p) >= 0 && a.indexOf(p) === i);
        return key === "placesHidden" ? known : known.concat(PLACES.filter(p => known.indexOf(p) < 0));
    }
    if (key === "ocrLangs")
        return String(typeof raw === "string" ? raw : "").toLowerCase().split(/[\s,;+]+/).filter((c, i, all) => /^[a-z]{3}(?:_[a-z]{3,4}){0,2}$/.test(c) && c !== "osd" && all.indexOf(c) === i).join("+");
    if (Array.isArray(s.def))
        return Array.isArray(raw) ? raw.filter((p, i) => typeof p === "string" && (key === "ignoreApps" ? /^[\w.-]+$/.test(p) : key === "neverTranslate" ? Translate.langs.indexOf(p) >= 0 : key === "usbTrusted" ? /^[^|\n]*\|[^|\n]+\|[^|\n]*$/.test(p) : p.startsWith("/")) && raw.indexOf(p) === i).slice(0, s.max || 5) : s.def.slice();
    if (typeof s.def === "boolean")
        v = raw === true || raw === "true" ? true : raw === false || raw === "false" ? false : null;
    else if (typeof s.def === "number")
        v = typeof raw === "number" || (typeof raw === "string" && raw.trim() !== "") ? Number(raw) : null;
    else if (typeof raw !== "string")
        v = null;
    if (v === null || (typeof v === "number" && !isFinite(v)) || (s.choices && s.choices.indexOf(v) < 0))
        return s.def;
    return v;
}

// Every setting, typed. load(key, default) is PluginService.loadPluginData bound to "shelf".
function read(load) {
    const out = {};
    for (const key in SETTINGS)
        out[key] = value(key, typeof load === "function" ? load(key, SETTINGS[key].def) : undefined);
    return out;
}

// Whether a secret of Detect type `type` is still caught with the settings `values` (from read())
function detects(values, type) {
    for (const key in DETECTORS)
        if (DETECTORS[key].indexOf(type) >= 0)
            return values[key] !== false;
    return true;
}

// The choice a quick drop applies before the user picked one, for a Catalogue kind and action; "" for none
function firstChoice(values, kind, action) {
    if (action === "checksum")
        return values.checksum;
    if (action === "convert")
        return kind === "image" ? values.imageFormat : kind === "audio" ? values.audioFormat : "";
    // A video's Shrink has a choice per Quality value (Catalogue's shrinks)
    if (action === "shrink" && kind === "video")
        return values.quality;
    return "";
}

// The PluginSettings an item sits in, as DMS's QmlUtils.findSettings finds it: the first
// ancestor that loads and saves values. Shared by the lists that save themselves
function settingsOf(item) {
    for (let at = item.parent; at; at = at.parent)
        if (at.saveValue !== undefined && at.loadValue !== undefined)
            return at;
    return null;
}
