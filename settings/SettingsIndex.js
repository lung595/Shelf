.pragma library

// The data SettingsSearch.js searches: one entry per setting or row of Shelf's settings page,
// with the words a user may type for it that its label does not say (synonyms go in
// `keywords`, the help text is searched too). The pages show `label` and `help` from here
// (translated by SettingsView.qml), so a search never matches a line the page does not show.
// `id` is the settings key (settings/Keys.js) or, for a row without one, a stable name;
// `category` the page it sits in. tests/settings.test.js keeps this file, Keys.js and the
// pages in step. Pattern of orbitBluetooth/components/settings/SettingsIndex.js (same author).

function _entry(id, category, label, help, keywords) {
    return { "id": id, "category": category, "label": label, "help": help, "keywords": keywords };
}

// The categories, in the order of the rail: the id entries name in `category`, the Material
// icon, and the one-line help beside the page title
var CATEGORIES = [
    { "id": "general", "icon": "inventory_2", "name": "General", "help": "Keys, how long items stay, what a click does" },
    { "id": "places", "icon": "location_on", "name": "Places", "help": "The tiles above the shelf: which, in what order, what a USB drive does" },
    { "id": "secrets", "icon": "key", "name": "Secrets", "help": "What counts as a secret, how long it stays" },
    { "id": "actions", "icon": "bolt", "name": "Actions", "help": "What a quick drop on the drop pane does" },
    { "id": "translation", "icon": "translate", "name": "Translation", "help": "Text in another language, translated on this computer" },
    { "id": "cloud", "icon": "cloud", "name": "Cloud", "help": "Sending files with rclone" },
    { "id": "tools", "icon": "build", "name": "Tools", "help": "The programs behind the actions" },
    { "id": "advanced", "icon": "tune", "name": "Advanced", "help": "Where Shelf opens, a fresh start" }
];

var ENTRIES = [
    // --- general -------------------------------------------------------------------
    _entry("shortcuts", "general", "Keyboard shortcuts", "Super+S opens Shelf, Super+V its clipboard; Bind adds them to DMS's keybinds", ["keys", "keybind", "bind", "hotkey", "super", "mod", "shortcut", "niri", "hyprland", "toggle", "open"]),
    _entry("lifetime", "general", "Keep shelf items for", "An unpinned item leaves the shelf after this long; pinned items stay", ["expire", "expiry", "duration", "time", "hours", "days", "delete", "how long", "ttl", "unlimited", "never", "forever"]),
    _entry("emptyAfterDrop", "general", "Remove an item once it is dropped elsewhere", "Dragging an item into another app takes it off the shelf", ["drag", "move", "clean", "empty", "out", "drop"]),
    _entry("keepAcrossReboots", "general", "Keep the shelf across reboots", "Otherwise only pinned items stay when the session ends", ["restart", "reboot", "session", "logout", "persist", "remember", "boot"]),
    _entry("autoShots", "general", "Put new screenshots on the shelf", "Each picture saved to the Screenshots folder from now on lands on the shelf by itself", ["screenshot", "capture", "screen", "picture", "image", "auto", "watch", "folder", "collect"]),
    _entry("clipboardClick", "general", "Click on a clipboard row", "Paste into the app you were in, or only copy; Shift does the other", ["paste", "copy", "enter", "mouse", "shift", "behaviour", "behavior"]),
    _entry("typeFilters", "general", "Type filters in search (is:…)", "Start a search with is:image, is:link, is:color, is:code… to see that type only", ["filter", "type", "kind", "image", "link", "color", "code", "search", "is"]),
    _entry("favourites", "general", "Favourite folders", "Up to five folders a shelf file can be copied to, from its menu or by a drag", ["folder", "favourite", "favorite", "copy", "documents", "destination", "target", "place"]),
    _entry("panelSize", "general", "Panel size", "Set by DMS's Clipboard size, in Settings, Clipboard, Appearance", ["size", "big", "small", "width", "height", "micro", "compact", "medium", "large", "sheet"]),

    // --- places --------------------------------------------------------------------
    _entry("placeOrder", "places", "Tiles", "Turn a tile off to hide it; the first one sits on the left of the row", ["tile", "place", "order", "move", "sort", "recents", "downloads", "screenshots", "proton", "usb", "phone", "row"]),
    _entry("placesHidden", "places", "Hidden tiles", "A hidden tile stays listed here, greyed, to turn it on again", ["hide", "hidden", "show", "remove", "tile", "place"]),
    _entry("tileDetails", "places", "Details under the names", "The second line of a tile, such as the space left or the age of the last screenshot", ["detail", "subtitle", "quota", "line", "compact", "minimal", "tile"]),
    _entry("usbMount", "places", "Mount trusted drives when plugged", "A trusted drive is ready at once; any other waits for your click and mounts read-only", ["usb", "stick", "drive", "mount", "plug", "udisks", "automount"]),
    _entry("usbNotify", "places", "Show a USB drive in the Island when plugged", "Its name, make and size, with Mount, then Open and Eject", ["usb", "notification", "notify", "island", "popup", "plug", "alert"]),
    _entry("usbOpen", "places", "Open a trusted drive's files when plugged", "Shelf opens on the drive's files as soon as it is mounted", ["usb", "open", "browse", "files", "plug", "auto"]),
    _entry("usbTrusted", "places", "Trusted drives", "Mounted read-write. A drive can fake another's serial and ID: a convenience, not a proof", ["usb", "trust", "trusted", "remember", "stick", "read-only", "security"]),
    _entry("newFiles", "places", "Show new files above the shelf", "A recording, a screenshot or a download just made is offered there; a click puts it on the shelf", ["new", "fresh", "recent", "recording", "video", "screencast", "screenshot", "download", "watch", "auto", "suggest", "arrive"]),
    _entry("newNotify", "places", "Show a new file in the Island", "Its name, size and folder for a few seconds, with Keep on shelf, Open or Copy", ["new", "notification", "notify", "island", "popup", "card", "recording", "screenshot", "download", "alert"]),
    _entry("newPictures", "places", "New files: Pictures", "Pictures and the folders right in it, such as Screenshots", ["new", "picture", "image", "screenshot", "camera", "photo", "watch", "folder"]),
    _entry("newVideos", "places", "New files: Videos", "Videos and the folders right in it, where screen recorders save", ["new", "video", "recording", "screencast", "record", "obs", "movie", "watch", "folder"]),
    _entry("newDownloads", "places", "New files: Downloads", "A download shows once it is whole; many files at once, as a script makes, never show", ["new", "download", "browser", "watch", "folder"]),
    _entry("newFolders", "places", "New files: other folders", "Up to five more folders to watch, each without the folders in it", ["new", "folder", "watch", "export", "render", "custom", "add"]),

    // --- secrets -------------------------------------------------------------------
    _entry("detectTokens", "secrets", "API keys and tokens", "GitHub, GitLab, Slack, Stripe, AWS, Google and OpenAI-style keys", ["token", "api", "key", "github", "gitlab", "slack", "stripe", "aws", "google", "openai", "detect", "secret"]),
    _entry("detectPrivateKeys", "secrets", "Private keys", "PEM blocks, such as SSH and TLS private keys", ["pem", "ssh", "tls", "certificate", "rsa", "detect", "secret"]),
    _entry("detectJwt", "secrets", "Web tokens (JWT)", "Signed tokens that keep you logged in to a website", ["jwt", "bearer", "session", "login", "auth", "detect", "secret"]),
    _entry("detectCards", "secrets", "Payment cards", "Card numbers that pass the Luhn check", ["credit", "debit", "visa", "mastercard", "luhn", "bank", "detect", "secret"]),
    _entry("detectIban", "secrets", "IBANs", "Bank account numbers that pass the mod 97 check", ["bank", "account", "iban", "transfer", "detect", "secret"]),
    _entry("detectOtp", "secrets", "2FA codes", "6 to 8 digits alone, such as a one-time code", ["otp", "totp", "code", "two factor", "authenticator", "digits", "detect", "secret"]),
    _entry("detectPasswords", "secrets", "Passwords", "A single word that mixes letters, digits and symbols like a generated password", ["password", "random", "generated", "detect", "secret"]),
    _entry("detectPasswordManagers", "secrets", "Password manager copies", "Copies that a password manager marks as sensitive", ["password", "keepass", "bitwarden", "1password", "hint", "manager", "detect", "secret"]),
    _entry("otpSeconds", "secrets", "Forget 2FA codes after", "A 2FA code leaves Shelf after this long", ["delete", "countdown", "timer", "expire", "otp", "seconds", "delay", "secret"]),
    _entry("otherSeconds", "secrets", "Forget other secrets after", "Keys, cards and the rest leave Shelf after this long", ["delete", "countdown", "timer", "expire", "minutes", "delay"]),
    _entry("privateMinutes", "secrets", "Private mode lasts", "How long the eye button keeps anything you copy out of the history", ["private", "incognito", "pause", "eye", "minutes", "duration", "history", "secret"]),
    _entry("neverOnDisk", "secrets", "Never on disk", "A new secret is removed from DMS's saved history and kept in memory only", ["history", "database", "disk", "delete", "privacy", "memory", "save"]),
    _entry("ignoreApps", "secrets", "Ignore copies from", "Copies made while one of these apps has the focus leave the history and are not kept", ["app", "exclude", "ignore", "keepass", "password", "manager", "terminal", "history", "privacy", "focus", "secret"]),

    // --- actions -------------------------------------------------------------------
    _entry("imageFormat", "actions", "Convert pictures to", "What a quick drop on Convert makes of a picture, until you pick another", ["image", "picture", "photo", "webp", "png", "jpg", "jpeg", "avif", "format", "default"]),
    _entry("audioFormat", "actions", "Convert audio to", "What a quick drop on Convert makes of a sound file", ["sound", "music", "mp3", "flac", "ogg", "wav", "format", "default"]),
    _entry("checksum", "actions", "Checksum", "The hash a quick drop on Checksum shows", ["hash", "sha256", "sha1", "md5", "verify", "integrity", "default"]),
    _entry("quality", "actions", "Quality", "Smaller files, or better pictures and sound, when converting and shrinking", ["compress", "size", "shrink", "bitrate", "crf", "smaller", "better"]),
    _entry("results", "actions", "Where results go", "On the shelf, kept in Shelf's private folder, or next to the original, never over it", ["output", "save", "folder", "cache", "location", "file", "destination"]),
    _entry("ocrLangs", "actions", "Text languages", "Empty: yours, then each picture's own. tesseract codes typed here (jpn vie) are read too", ["ocr", "tesseract", "language", "french", "english", "japanese", "chinese", "vietnamese", "script", "live text", "picture", "langpack", "osd"]),
    _entry("liveText", "actions", "Live Text", "Reads the picture you select for its text and QR codes; off, only the Text action reads", ["ocr", "tesseract", "picture", "select", "automatic", "text", "cpu", "image", "qr", "code", "zbar"]),
    _entry("webSearch", "actions", "Web search", "Where text selected in a picture is searched", ["search", "engine", "duckduckgo", "google", "bing", "brave", "ecosia", "qwant", "startpage", "live text", "browser"]),
    _entry("onlineLyrics", "actions", "Online lyrics", "Asks lrclib.net with the title, artist, album and length only; the file never leaves this computer", ["music", "song", "lyrics", "lrclib", "internet", "network", "privacy", "karaoke", "player"]),
    _entry("musicVolume", "actions", "Music volume", "How loud the player starts when Shelf plays a song", ["music", "song", "sound", "loud", "player", "mpv", "volume"]),

    // --- translation ---------------------------------------------------------------
    _entry("translate", "translation", "Offer translations", "A copied text in another language wears its code, and its preview shows it in yours", ["translate", "translation", "language", "foreign", "chip", "offline", "traduction", "traduire"]),
    _entry("myLanguage", "translation", "My language", "Text is translated into it; Automatic follows the system's", ["language", "target", "french", "english", "locale", "native", "translate", "langue"]),
    _entry("neverTranslate", "translation", "Never translate", "Text in these languages is left as it is", ["language", "skip", "ignore", "exclude", "bilingual", "english", "translate", "understand"]),
    _entry("translateEngine", "translation", "Translation engine", "Argos Translate, in Shelf's own folder; nothing you copy leaves this computer", ["argos", "offline", "setup", "model", "download", "venv", "python", "remove", "privacy", "dictionary", "engine"]),

    // --- cloud ---------------------------------------------------------------------
    _entry("cloudShare", "cloud", "Share by default", "A quick drop on Share also copies a public link, where the account can make one (not Proton Drive)", ["link", "public", "share", "send", "upload", "rclone"]),
    _entry("remotes", "cloud", "Accounts", "Shelf uses your rclone remotes; add one with rclone config in a terminal", ["rclone", "remote", "account", "drive", "dropbox", "onedrive", "proton", "nextcloud", "setup"]),

    // --- tools ---------------------------------------------------------------------
    _entry("tools", "tools", "Programs", "A missing one greys its action in the drop pane and the menus, which offer to install it", ["install", "missing", "package", "dnf", "apt", "pacman", "zypper", "ffmpeg", "7z", "tesseract", "ghostscript", "poppler", "qpdf", "exiftool", "libreoffice", "pandoc", "rclone"]),

    // --- advanced ------------------------------------------------------------------
    _entry("host", "advanced", "Open Shelf in", "The Island when it can host Shelf, otherwise a window under the bar", ["island", "window", "fallback", "popup", "panel", "where"]),
    _entry("reset", "advanced", "Reset settings", "Puts every setting back to its default", ["default", "restore", "reset", "clear", "factory"])
];

// What each Fedora package of core/Catalogue.js does for Shelf, for the Tools page's list
var TOOL_USES = {
    "ffmpeg-free": "Pictures, sound and video",
    "7zip": "ZIP and other archives",
    "python3": "Checksums, YAML checks, copying files in every format",
    "tesseract": "Text in pictures, with the language packs of your languages",
    "ghostscript": "Shrinking a PDF",
    "poppler-utils": "PDF pages, text and previews",
    "qpdf": "Merging PDFs, extracting pages",
    "perl-Image-ExifTool": "Cleaning metadata",
    "libreoffice-writer": "Documents to PDF, their first pages in previews",
    "zbar": "QR codes in pictures",
    "fontconfig": "Font previews",
    "file": "What an unknown file holds, in previews",
    "mpv": "Music in previews",
    "mpv-mpris": "Music in DMS's media widget, media keys",
    "curl": "Online lyrics",
    "pandoc-cli": "Document formats and previews",
    "udisks2": "Mounting a disk image",
    "glib2": "Showing a file in its folder",
    "xdg-utils": "Opening with the default app",
    "rclone": "Cloud",
    "kde-connect": "Sending to a device",
    "bat": "Colours in copied code and text files",
    "cups-client": "Printing",
    "exfatprogs": "Formatting a USB drive as exFAT",
    "dosfstools": "Formatting a USB drive as FAT32",
    "ntfsprogs": "Formatting a USB drive as NTFS",
    "e2fsprogs": "Formatting a USB drive as ext4",
    "btrfs-progs": "Formatting a USB drive as btrfs"
};
