import QtQuick
import qs.Common
import qs.DCommon.Widgets

// One category of the rail: a 40 px pill in a 44 px row (the touch target).
// The open category is a tonal pill with a filled icon; while a search filters,
// none is open, the categories with a match carry their count in a small pill
// and the others fade.
// Restyled from orbitBluetooth/components/settings/RailEntry.qml (same author): same
// keys, accessibility and focus ring, a pill instead of a planet.
Item {
    id: entry

    required property var view
    required property var modelData

    readonly property bool on: !view.filtering && view.current === modelData.id
    readonly property int badge: view.counts[modelData.id] || 0
    readonly property bool dim: view.filtering && badge === 0
    // DMS's "None" animation speed or its Reduce motion switch (SettingsData is absent offscreen)
    readonly property bool reduceMotion: Theme.currentAnimationBaseDuration <= 0 || (typeof SettingsData !== "undefined" && SettingsData.reduceMotion)

    opacity: dim ? 0.38 : 1
    activeFocusOnTab: true

    Accessible.role: Accessible.PageTab
    Accessible.name: dim ? I18n.trFor("shelf", "%1, no match").arg(modelData.name) : modelData.name
    Accessible.selected: on
    Accessible.onPressAction: entry.choose()

    function choose() {
        entry.view.pick(modelData.id);
    }

    // DMS's speed (100 ms at its default), then nothing runs; with Reduce motion it just cuts
    Behavior on opacity {
        enabled: !entry.reduceMotion
        NumberAnimation {
            duration: Theme.shorterDuration
            easing.type: Easing.OutCubic
        }
    }

    Keys.onReturnPressed: choose()
    Keys.onEnterPressed: choose()
    Keys.onSpacePressed: choose()

    HoverHandler {
        id: hover
        cursorShape: Qt.PointingHandCursor
    }
    TapHandler {
        id: tap
        onTapped: entry.choose()
    }

    // The pill: tonal when open, a faint veil on hover, a deeper one pressed
    Rectangle {
        id: pill
        anchors.fill: parent
        anchors.topMargin: Theme.spacingXXS
        anchors.bottomMargin: Theme.spacingXXS
        radius: height / 2
        color: entry.on ? Theme.withAlpha(Theme.primary, 0.16) : "transparent"
        Behavior on color {
            enabled: !entry.reduceMotion
            ColorAnimation {
                duration: Theme.shortDuration
                easing.type: Easing.OutCubic
            }
        }
        Rectangle {
            anchors.fill: parent
            radius: parent.radius
            visible: hover.hovered || tap.pressed
            color: Theme.withAlpha(entry.on ? Theme.primary : Theme.surfaceText, tap.pressed ? 0.12 : 0.06)
        }
        // Focus-visible: a ring on the pill
        Rectangle {
            visible: entry.activeFocus
            anchors.fill: parent
            radius: parent.radius
            color: "transparent"
            border.width: 2
            border.color: Theme.primary
        }
    }

    DIcon {
        id: icon
        x: entry.view.compact ? (entry.width - size) / 2 : Theme.spacingM
        anchors.verticalCenter: parent.verticalCenter
        name: entry.modelData.icon
        size: Theme.iconSizeMedium
        filled: entry.on
        color: entry.on ? Theme.primary : Theme.surfaceVariantText
    }

    StyledText {
        visible: !entry.view.compact
        anchors.left: icon.right
        anchors.leftMargin: Theme.spacingS
        anchors.right: count.visible ? count.left : parent.right
        anchors.rightMargin: Theme.spacingS
        anchors.verticalCenter: parent.verticalCenter
        text: entry.modelData.name
        wrapMode: Text.NoWrap
        font.pixelSize: Theme.fontSizeMedium
        font.weight: entry.on ? Font.DemiBold : Font.Normal
        color: entry.on ? Theme.primary : Theme.surfaceText
    }

    // Matches in this category: a small pill at the end of the row, on the icon when narrow
    Rectangle {
        id: count
        visible: entry.view.filtering && entry.badge > 0
        x: entry.view.compact ? icon.x + icon.width - width / 2 : entry.width - width - Theme.spacingS
        y: entry.view.compact ? Theme.spacingXS : (entry.height - height) / 2
        width: Math.max(height, countText.implicitWidth + Theme.spacingS)
        height: 18
        radius: height / 2
        color: Theme.primary
        StyledText {
            id: countText
            anchors.centerIn: parent
            text: entry.badge
            font.pixelSize: Theme.fontSizeSmall
            font.features: {
                "tnum": 1
            }
            font.weight: Font.DemiBold
            color: Theme.primaryText
        }
    }

    // A narrow rail shows icons only: the name appears beside the pill on hover or focus
    Rectangle {
        visible: entry.view.compact && (hover.hovered || entry.activeFocus)
        z: 10
        x: entry.width + Theme.spacingS
        anchors.verticalCenter: parent.verticalCenter
        width: tipText.implicitWidth + Theme.spacingS * 2
        height: 28
        radius: Theme.cornerRadiusS
        color: Theme.surfaceContainerHigh
        border.width: 1
        border.color: Theme.outline
        StyledText {
            id: tipText
            anchors.centerIn: parent
            text: entry.modelData.name
            wrapMode: Text.NoWrap
            font.pixelSize: Theme.fontSizeSmall
            color: Theme.surfaceText
        }
    }
}
