import QtQuick
import qs.Common
import qs.DCommon.Widgets
import qs.Services

// The selection stack's bar, at the foot of the face while rows are ticked: how many, and what
// they can do together (core/Stack.js, through the daemon). "Drag all" is dragged, not clicked:
// the daemon carries one drag of every ticked row, as it carries a row's (never Drag.* here: the
// face can close before the drag ends). A plain click on it says so in a toast: an effect alone
// would not tell where to drag. It shows what leaves: the first ticked rows as a small hand of
// cards (ui/Fan.qml) that opens a little under the pointer, and how many; the drag's picture
// is the same hand, larger, the count on a badge. With no room for their words, the buttons
// keep their icons and say their names in tooltips.
Item {
    id: bar

    required property var face
    readonly property var daemon: face.daemon
    readonly property bool shown: daemon.picked.length > 0
    readonly property bool tight: wide.implicitWidth > width - lead.width - Theme.spacingM
    // The hand's picture taken at the press, the drag's image
    property var shot: null
    // The first three ticked rows as the hand shows them: a picture's thumbnail (a copied
    // picture's small copy once drawn; a vanished file's is never read), a colour's tint
    readonly property var fanned: daemon.picked.slice(0, 3).map(r => ({
                "kind": r.kind,
                "tint": r.tint ?? "",
                "src": r.missing === true ? "" : (r.src ?? "") !== "" ? r.src : face.remote && r.kind === "image" && daemon.feed.smalls >= 0 ? String(daemon.feed.thumb(r.id)) : ""
            }))

    implicitHeight: Theme.buttonHeightS
    opacity: shown ? 1 : 0
    visible: opacity > 0

    Behavior on opacity {
        Motion.Effect {}
    }

    Row {
        id: lead

        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter
        spacing: Theme.spacingXS

        DActionButton {
            anchors.verticalCenter: parent.verticalCenter
            buttonSize: Theme.buttonHeightS
            iconSize: Theme.iconSize
            iconName: "close"
            iconColor: Theme.surfaceVariantText
            tooltipText: I18n.trFor("shelf", "Untick all (Esc)")
            onClicked: bar.daemon.ticks = []
        }

        StyledText {
            anchors.verticalCenter: parent.verticalCenter
            text: I18n.trFor("shelf", "%1 selected").arg(bar.daemon.picked.length)
            font.pixelSize: Theme.fontSizeMedium
            font.weight: Theme.fontWeightMedium
            color: Theme.surfaceText
        }
    }

    // Never seen: the width the buttons take with their words
    Row {
        id: wide

        opacity: 0
        enabled: false
        spacing: Theme.spacingXS

        Repeater {
            model: bar.daemon.stackActions

            DButton {
                required property var modelData

                variant: "tonal"
                iconName: modelData.icon
                text: I18n.trFor("shelf", modelData.label)
            }
        }
    }

    // Moved by the drag area only, so it sees the drag start
    Item {
        id: ghost
    }

    // Never seen: what the pointer carries, the hand on nothing (its cards rimmed in the
    // panel's surface) with the count
    Item {
        id: stack

        objectName: "dragStack"
        // Room for the leaning side cards and the badge past the hand's corner
        width: hand.card * 2.6
        height: hand.card * 1.7
        opacity: 0

        Fan {
            id: hand

            anchors.centerIn: parent
            card: Theme.buttonHeightS
            open: 1
            rows: bar.fanned
            rim: Theme.surface
            paper: Theme.surfaceContainerHighest
            ink: Theme.surfaceText
            count: bar.daemon.picked.length
        }
    }

    Row {
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        spacing: Theme.spacingXS

        // "Drag all", a tonal button as its neighbours, drawn here for its hand of cards
        Rectangle {
            id: pull

            readonly property bool hot: carry.containsMouse || carry.pressed

            objectName: "dragAll"
            anchors.verticalCenter: parent.verticalCenter
            visible: bar.daemon.stackActions.some(a => a.id === "drag")
            width: inside.implicitWidth + Theme.spacingL * 2
            height: Theme.buttonHeightS
            // DMS's button shape, as its neighbours': the user's shape setting, tighter under a press
            radius: Theme.buttonRadius(width, height, Theme.buttonHeightS, carry.pressed, true)
            color: Theme.secondaryContainer

            Behavior on radius {
                Motion.Spatial {
                    duration: Theme.expressiveDurations.expressiveFastSpatial
                }
            }
            Accessible.role: Accessible.Button
            Accessible.name: I18n.trFor("shelf", "Drag %1").arg(bar.daemon.picked.length)
            Accessible.description: I18n.trFor("shelf", "Drag the ticked items into another app")

            // The state layer: the button's ink over it, under the pointer and under a press
            Rectangle {
                anchors.fill: parent
                radius: parent.radius
                color: Theme.withAlpha(Theme.onSecondaryContainer, carry.pressed ? Theme.stateLayerPressed : carry.containsMouse ? Theme.stateLayerHover : 0)

                Behavior on color {
                    Motion.Tint {
                        duration: Theme.expressiveDurations.expressiveFastEffects
                    }
                }
            }

            Row {
                id: inside

                anchors.centerIn: parent
                spacing: Theme.spacingS

                Fan {
                    objectName: "dragFan"
                    anchors.verticalCenter: parent.verticalCenter
                    card: Theme.iconSize
                    open: pull.hot ? 1 : 0
                    rows: bar.fanned

                    Behavior on open {
                        Motion.Spatial {
                            duration: Theme.expressiveDurations.expressiveFastSpatial
                        }
                    }
                }
                // No room: the count alone
                StyledText {
                    objectName: "dragCount"
                    anchors.verticalCenter: parent.verticalCenter
                    text: bar.tight ? bar.daemon.picked.length : I18n.trFor("shelf", "Drag %1").arg(bar.daemon.picked.length)
                    font.pixelSize: Theme.fontSizeMedium
                    font.weight: Theme.fontWeightMedium
                    color: Theme.onSecondaryContainer
                }
            }

            // The press hands the files to the portal and reads the texts, since the drag's
            // data is fixed when it starts
            MouseArea {
                id: carry

                property bool dragged: false

                objectName: "carry"
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.OpenHandCursor
                drag.target: ghost
                onPressed: {
                    dragged = false;
                    stack.grabToImage(result => bar.shot = result);
                    bar.daemon.prepareStack();
                }
                onReleased: {
                    if (dragged)
                        return;
                    bar.daemon.unprepare();
                    ToastService.showInfo(I18n.trFor("shelf", "Drag me to an app"));
                }
                drag.onActiveChanged: {
                    if (!carry.drag.active) {
                        ghost.x = 0;
                        ghost.y = 0;
                        return;
                    }
                    carry.dragged = true;
                    bar.daemon.grabStack(bar.shot?.url ?? "", Qt.point(stack.width / 2, stack.height / 2));
                }
            }

            DTooltipHost {
                text: I18n.trFor("shelf", "Drag the ticked items into another app")
                target: pull
                hoverArea: carry
                side: "top"
            }
        }

        Repeater {
            model: bar.daemon.stackActions.filter(a => a.id !== "drag")

            DButton {
                required property var modelData

                anchors.verticalCenter: parent.verticalCenter
                variant: "tonal"
                iconName: modelData.icon
                text: bar.tight ? "" : I18n.trFor("shelf", modelData.label)
                tooltipText: I18n.trFor("shelf", modelData.label)
                tooltipSide: "top"
                onClicked: bar.daemon.stack(modelData.id)
            }
        }
    }
}
