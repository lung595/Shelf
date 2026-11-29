import QtQuick
import qs.Common
import "SettingsIndex.js" as Index
import "SettingsSearch.js" as Search
import "SettingsView.js" as View

// The state of the settings page: which category is open, what is typed in
// the search field and what it matches. Pure bindings, no timer: the page
// does nothing until someone types or clicks.
// Copied from orbitBluetooth/components/settings/SettingsView.qml (same author): the index is
// read through I18n here (a search matches the words the page shows), and Shelf has no
// "Getting started" page, so the page opens on General.
QtObject {
    id: view

    readonly property var categories: Index.CATEGORIES.map(c => Object.assign({}, c, {
                "name": I18n.trFor("shelf", c.name),
                "help": I18n.trFor("shelf", c.help)
            }))
    readonly property var entries: Index.ENTRIES.map(e => Object.assign({}, e, {
                "label": I18n.trFor("shelf", e.label),
                "help": I18n.trFor("shelf", e.help)
            }))
    property string pluginId: "shelf"
    property string current: "general"
    property string query: ""
    // A narrow page (the plugin settings of a small window): icons only
    property bool compact: false
    // The setting a search just opened, to light it. The counter moves on every
    // opening so that opening the same setting twice lights it twice.
    property string litKey: ""
    property int litCount: 0

    readonly property var _entries: View.byId(entries)
    readonly property var _prepared: Search.prepare(entries)

    readonly property bool filtering: query.trim() !== ""
    // Searching the 25-odd entries takes well under a millisecond: nothing is kept
    readonly property var found: filtering ? View.group(Search.search(_prepared, query), _entries) : View.group([], {})
    readonly property var hits: found.ids
    readonly property var counts: found.counts
    readonly property var firsts: found.firsts
    readonly property bool hasResults: found.first !== null

    // The label and the one-line help of a setting, as the index words them
    function label(key) {
        return _entries[key].label;
    }

    function help(key) {
        return _entries[key].help;
    }

    function info(id) {
        return View.find(categories, id);
    }

    // Leaves the search and opens a category, optionally lighting one of its settings
    function open(category, key) {
        query = "";
        current = category;
        if (key) {
            litKey = key;
            litCount++;
        }
    }

    // A click on a category of the rail: while searching, it opens at the
    // best match it holds, otherwise it just opens
    function pick(category) {
        open(category, filtering ? firsts[category] : "");
    }

    // Enter in the search field: opens the best match and lights it
    function openFirst() {
        if (found.first)
            open(found.first.category, found.first.id);
    }
}
