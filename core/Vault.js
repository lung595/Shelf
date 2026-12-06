.pragma library

// "Never on disk": whether the shelf may delete a secret's entry from DMS's history once it holds the
// secret in memory. Pure so a gjs test pins the rule that keeps the user's old history safe.

// Only an entry that arrived after the daemon loaded (a higher clipboardStateUpdate revision) and is
// not pinned: deleting older entries would wipe the order and dates of the user's history on first run.
// A missing revision or a missing pinned flag answers no.
function shouldDelete(entry, loadRevision, entryRevision, settingOn) {
    return settingOn === true && typeof loadRevision === "number" && typeof entryRevision === "number"
        && entryRevision > loadRevision && !!entry && entry.pinned === false;
}

// The app a secret was copied from, as people write its name, from a window's app id ("" for
// none): "from Proton Pass" in the row. Known ids first, else the id's last word, capitalised.
const apps = {
    "proton-pass": "Proton Pass", "me.proton.pass": "Proton Pass", "bitwarden": "Bitwarden", "com.bitwarden.desktop": "Bitwarden",
    "org.keepassxc.keepassxc": "KeePassXC", "keepassxc": "KeePassXC", "1password": "1Password", "com.onepassword.onepassword": "1Password",
    "org.gnome.world.secrets": "Secrets", "firefox": "Firefox", "org.mozilla.firefox": "Firefox", "librewolf": "LibreWolf",
    "io.gitlab.librewolf-community": "LibreWolf", "zen": "Zen", "zen-browser": "Zen", "app.zen_browser.zen": "Zen",
    "chromium-browser": "Chromium", "org.chromium.chromium": "Chromium", "google-chrome": "Chrome", "com.google.chrome": "Chrome",
    "brave-browser": "Brave", "com.brave.browser": "Brave", "vivaldi-stable": "Vivaldi", "microsoft-edge": "Edge"
};
function appName(appId) {
    const id = String(appId ?? "").trim();
    if (id === "")
        return "";
    const known = apps[id.toLowerCase()];
    if (known)
        return known;
    // "org.gnome.Console" says its name last; "kitty" is its own
    const last = /^[\w-]+(\.[\w-]+){2,}$/.test(id) ? id.slice(id.lastIndexOf(".") + 1) : id;
    return last.split(/[-_ ]+/).filter(w => w).map(w => w.charAt(0).toUpperCase() + w.slice(1)).join(" ");
}
