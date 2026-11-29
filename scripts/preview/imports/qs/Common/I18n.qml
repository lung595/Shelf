pragma Singleton
import QtQuick

// Stand-in for DMS's I18n: no locale tables, every string comes back as written
// (the English source). Enough for previews and tests to load the plugin's files.
QtObject {
    function tr(term, context) {
        return term;
    }

    function trFor(pluginId, term, context) {
        return term;
    }
}
