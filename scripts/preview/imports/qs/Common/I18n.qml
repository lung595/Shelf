pragma Singleton
import QtQuick

// Stand-in for DMS's I18n: every string comes back as written (the English source), unless a
// preview handed a plugin table (face.qml with "fr": translations/fr.json). Enough for previews
// and tests to load the plugin's files.
QtObject {
    property var table: ({})

    function tr(term, context) {
        return term;
    }

    function trFor(pluginId, term, context) {
        return table[term]?.[term] ?? term;
    }
}
