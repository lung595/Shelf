import QtQuick
import qs.Common
import qs.DCommon.Widgets
import "../core/Group.js" as Group

// The buttons of an Island card (ui/UsbCard.qml, so a new file's card too) as one Material 3
// Expressive connected group: they share the card's whole inner width in equal parts
// (core/Group.js), two pixels apart, tight corners inside and round ones at both ends. The
// first is the one most wanted: filled, with its icon; the others say their word only. A
// member's `tone` says otherwise: "quiet" for one that should not draw the eye (Ignore beside
// a Mount, Format…), "danger" for the red one (Move to Trash): a red tint and a red icon, as
// heavy in the dark theme as in the light one, the whole red ground only under the pointer. A
// `compact` member is an icon alone that keeps its width (its words are its tooltip); a short
// word can have a longer `hint`, its tooltip and its name for a screen reader. The pressed
// member widens a little and its neighbours give way, with the overshoot of DMS's spatial
// motion; with motion off only its state layer says the press. No member ever takes the keys: a key already on its
// way must do nothing.
// DMS's DButtonGroup is a choice among segments (one selected colour, no tones, no busy
// state), hence this one.
Item {
    id: group

    // [{ id, words, icon, tone ("" for its place's own), compact, hint ("" for its words) }]
    property var model: []
    // The member whose work runs ("" for none): it spins, the others wait
    property string busy: ""
    // The card's sheet opened: the members come in one after the other
    property bool on: false
    // The first member's beat in the card's entrance
    property int order: 2
    signal picked(string id)

    readonly property real gap: Theme.groupedListGap
    readonly property real side: Theme.spacingL
    readonly property real iconWidth: Theme.buttonHeightS + Theme.spacingM
    readonly property bool still: Theme.currentAnimationBaseDuration <= 0 || SettingsData.reduceMotion
    // Bumped when a member is made or goes: the widths are read from the members
    property int made: 0
    readonly property var naturals: {
        made;
        const out = [];
        for (let i = 0; i < members.count; i++)
            out.push(members.itemAt(i)?.natural ?? 0);
        return out;
    }
    readonly property var fixed: (model ?? []).map(m => m.compact === true)
    // What the card asks its sheet for, `most` at most where equal parts would take more
    function want(most) {
        return Group.want(naturals, fixed, gap, most);
    }
    // The member under a press, -1 for none; a press was seen (the widths move from then on,
    // never while the sheet opens)
    property int held: -1
    property bool touched: false
    readonly property var rest: Group.plan(naturals, fixed, width, gap).widths
    readonly property var widths: Group.pressedWidths(rest, still ? -1 : held, Theme.spacingM, iconWidth)
    readonly property var starts: Group.starts(widths, gap)

    implicitHeight: Theme.buttonHeightS
    height: implicitHeight
    onModelChanged: {
        held = -1;
        touched = false;
    }

    Repeater {
        id: members

        model: group.model
        onItemAdded: group.made++
        onItemRemoved: group.made++

        Rectangle {
            id: member

            required property var modelData
            required property int index
            readonly property bool compact: modelData.compact === true
            readonly property string tone: modelData.tone || (index === 0 ? "filled" : "tonal")
            // Only the first says its icon beside its word: the others stay narrow and calm
            readonly property bool pictured: compact || index === 0 && (modelData.icon ?? "") !== ""
            readonly property bool working: group.busy !== "" && group.busy === modelData.id
            // Working, and motion allowed: the ring turns
            readonly property bool turning: working && !group.still
            readonly property bool usable: group.busy === "" && group.enabled
            // (the group's held member: a press, or a preview's made-up one)
            readonly property bool pressed: group.held === index && usable
            readonly property bool hot: usable && (pressed || area.containsMouse)
            readonly property string hint: modelData.hint || modelData.words
            readonly property real natural: compact ? group.iconWidth : Math.ceil(metrics.advanceWidth) + (pictured ? glyph.size + content.spacing : 0) + group.side * 2
            readonly property color ink: !usable && !working ? Theme.onSurface_38 : tone === "filled" ? Theme.primaryText : tone === "danger" ? Theme.error : tone === "quiet" ? Theme.surfaceVariantText : Theme.onSecondaryContainer
            readonly property real outer: height / 2
            readonly property real inner: Math.min(outer, pressed ? Theme.cornerRadiusXS : Theme.cornerRadiusS)
            // Mirrored (a right-to-left language) the first member is the rightmost
            readonly property bool atLeft: LayoutMirroring.enabled ? index === members.count - 1 : index === 0
            readonly property bool atRight: LayoutMirroring.enabled ? index === 0 : index === members.count - 1
            property real leftRadius: atLeft ? outer : inner
            property real rightRadius: atRight ? outer : inner
            // The tests and the keys of a card click it as a button
            signal clicked

            objectName: "usb-" + modelData.id
            x: LayoutMirroring.enabled ? group.width - (group.starts[index] ?? 0) - width : group.starts[index] ?? 0
            width: group.widths[index] ?? 0
            height: group.height
            opacity: 0
            transform: rise.shift
            color: !usable && !working ? Theme.onSurface_10 : tone === "filled" ? Theme.primary : tone === "danger" ? (hot ? Theme.errorContainer : Theme.blend(Theme.secondaryContainer, Theme.error, 0.16)) : tone === "quiet" ? Theme.surfaceContainerHighest : Theme.secondaryContainer
            topLeftRadius: leftRadius
            bottomLeftRadius: leftRadius
            topRightRadius: rightRadius
            bottomRightRadius: rightRadius
            Accessible.role: Accessible.Button
            Accessible.name: hint
            Accessible.onPressAction: clicked()
            onClicked: {
                if (usable)
                    group.picked(modelData.id);
            }

            Motion.Rise {
                id: rise

                item: member
                go: group.on
                order: group.order + member.index
            }

            Behavior on width {
                enabled: group.touched && !group.still

                Motion.Spatial {
                    duration: Theme.expressiveDurations.expressiveFastSpatial
                }
            }
            Behavior on x {
                enabled: group.touched && !group.still

                Motion.Spatial {
                    duration: Theme.expressiveDurations.expressiveFastSpatial
                }
            }
            Behavior on leftRadius {
                enabled: group.touched

                Motion.Spatial {
                    duration: Theme.expressiveDurations.expressiveFastSpatial
                }
            }
            Behavior on rightRadius {
                enabled: group.touched

                Motion.Spatial {
                    duration: Theme.expressiveDurations.expressiveFastSpatial
                }
            }
            Behavior on color {
                Motion.Tint {}
            }

            TextMetrics {
                id: metrics

                font: label.font
                text: member.modelData.words
            }

            // The state layer: the member's own ink over it, under the pointer and under a press
            Rectangle {
                anchors.fill: parent
                topLeftRadius: member.leftRadius
                bottomLeftRadius: member.leftRadius
                topRightRadius: member.rightRadius
                bottomRightRadius: member.rightRadius
                color: Theme.withAlpha(member.ink, !member.usable ? 0 : member.pressed ? Theme.stateLayerPressed : area.containsMouse ? Theme.stateLayerHover : 0)

                Behavior on color {
                    Motion.Tint {
                        duration: Theme.expressiveDurations.expressiveFastEffects
                    }
                }
            }

            Row {
                id: content

                anchors.centerIn: parent
                spacing: Theme.spacingXS
                visible: !member.working

                DIcon {
                    id: glyph

                    anchors.verticalCenter: parent.verticalCenter
                    visible: member.pictured
                    name: member.modelData.icon ?? ""
                    size: Theme.iconSizeMedium
                    color: member.ink
                }
                StyledText {
                    id: label

                    anchors.verticalCenter: parent.verticalCenter
                    visible: !member.compact
                    // Cut only where the card is narrower than its buttons need
                    width: Math.min(implicitWidth, Math.max(0, member.width - Theme.spacingS * 2 - (member.pictured ? glyph.size + content.spacing : 0)))
                    text: member.modelData.words
                    textFormat: Text.PlainText
                    wrapMode: Text.NoWrap
                    elide: Text.ElideRight
                    color: member.ink
                    font.pixelSize: Theme.fontSizeMedium
                    font.weight: Theme.fontWeightMedium
                }
            }

            // Its work runs (a mount): the word gives way to M3E's indeterminate wavy ring; with
            // motion off, a still arc
            WavyRing {
                anchors.centerIn: parent
                visible: member.turning
                width: Theme.iconSizeMedium
                height: width
                indeterminate: true
                color: member.ink
            }
            DIcon {
                anchors.centerIn: parent
                visible: member.working && !member.turning
                name: "progress_activity"
                size: Theme.iconSizeMedium
                color: member.ink
            }

            MouseArea {
                id: area

                anchors.fill: parent
                enabled: member.usable
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onPressedChanged: {
                    group.touched = true;
                    group.held = pressed ? member.index : group.held === member.index ? -1 : group.held;
                }
                onClicked: member.clicked()
            }

            Loader {
                active: member.compact || member.hint !== member.modelData.words
                sourceComponent: DTooltipHost {
                    text: member.hint
                    target: member
                    hoverArea: area
                }
            }
        }
    }
}
