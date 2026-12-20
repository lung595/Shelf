import QtQuick
import qs.Common

// Stands in for DMS's SettingsGroup (DCommon/Settings) offscreen: its children laid out one under
// the other, a settings row full width, anything else inset by the row padding, each on its own
// rounded slot, as DMS's own lays them
Item {
    id: root

    readonly property bool isSettingsGroup: true
    readonly property bool isSettingsGroupHost: true
    default property alias content: host.data
    property real spacing: Theme.groupedListGap
    property real customPaddingH: Theme.spacingL + Theme.spacingXS
    property real customPaddingV: Theme.spacingL
    property bool highlighted: false
    property color slotColor: Theme.surfaceContainer
    property var slots: []

    property bool layingOut: false
    function queue() {
        Qt.callLater(root.layout);
    }
    function layout() {
        if (layingOut)
            return;
        layingOut = true;
        let y = 0;
        const next = [];
        for (const c of host.children) {
            if (!c.visible || c.height <= 0)
                continue;
            const custom = c.isSettingsRow !== true;
            c.x = custom ? customPaddingH : 0;
            c.width = width - (custom ? customPaddingH * 2 : 0);
            c.y = y + (custom ? customPaddingV : 0);
            const h = c.height + (custom ? customPaddingV * 2 : 0);
            next.push({ "y": y, "height": h });
            y += h + spacing;
        }
        slots = next;
        implicitHeight = Math.max(0, y - spacing);
        layingOut = false;
    }

    width: parent ? parent.width : 0
    height: implicitHeight
    onWidthChanged: Qt.callLater(layout)
    onVisibleChanged: Qt.callLater(layout)
    // Each child's height and visibility relay it out, once per child
    property var watched: []
    function watch() {
        for (const c of host.children) {
            if (watched.includes(c))
                continue;
            watched = watched.concat([c]);
            c.heightChanged.connect(root.queue);
            c.visibleChanged.connect(root.queue);
        }
        queue();
    }
    Component.onCompleted: watch()

    Repeater {
        model: root.slots
        Rectangle {
            required property var modelData
            required property int index
            z: -1
            y: modelData.y
            width: root.width
            height: modelData.height
            radius: Theme.cornerRadiusL
            color: root.slotColor
        }
    }
    Item {
        id: host
        width: root.width
        height: root.implicitHeight
        onChildrenChanged: root.watch()
    }
}
