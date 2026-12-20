pragma Singleton
import QtQuick

// Stands in for DMS's PluginService offscreen: the shared variables a daemon and its launcher
// read, and the launcher's refresh signal
QtObject {
    readonly property int launcherSectionsVersion: 1
    property var globalVars: ({})
    property int updates: 0

    signal requestLauncherUpdate(string pluginId)

    function getGlobalVar(pluginId, varName, defaultValue) {
        return globalVars[pluginId] && varName in globalVars[pluginId] ? globalVars[pluginId][varName] : defaultValue;
    }
    function setGlobalVar(pluginId, varName, value) {
        const next = Object.assign({}, globalVars);
        next[pluginId] = Object.assign({}, next[pluginId] ?? {}, { [varName]: value });
        globalVars = next;
    }

    onRequestLauncherUpdate: updates++
}
