import QtQuick
import qs.Common
import qs.DCommon.Widgets
import qs.Services

// The selection stack's bar, at the foot of the face while rows are ticked: how many, and what
// they can do together (core/Stack.js, through the daemon). "Drag all" is dragged, not clicked:
// the daemon carries one drag of every ticked row, as it carries a row's (never Drag.* here: the
// face can close before the drag ends). A plain click on it says so in a toast: an effect alone
// would not tell where to drag. With no room for their words, the buttons keep their icons and
// say their names in tooltips.
Item {
    id: bar

    required property var face
    readonly property var daemon: face.daemon
    readonly property bool shown: daemon.picked.length > 0
    readonly property bool tight: wide.implicitWidth > width - lead.width - Theme.spacingM
    // The pressed button's picture, the drag's image
    property var shot: null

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
            font.weight: Font.Medium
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

    Row {
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        spacing: Theme.spacingXS

        Repeater {
            model: bar.daemon.stackActions

            DButton {
                id: act

                required property var modelData

                anchors.verticalCenter: parent.verticalCenter
                variant: "tonal"
                iconName: modelData.icon
                text: bar.tight ? "" : I18n.trFor("shelf", modelData.label)
                tooltipText: modelData.id === "drag" ? I18n.trFor("shelf", "Drag the ticked items into another app") : I18n.trFor("shelf", modelData.label)
                onClicked: bar.daemon.stack(modelData.id)

                // "Drag all": the press hands the files to the portal and reads the texts, since
                // the drag's data is fixed when it starts
                MouseArea {
                    id: carry

                    property bool dragged: false

                    objectName: "carry"
                    anchors.fill: parent
                    enabled: act.modelData.id === "drag"
                    cursorShape: Qt.OpenHandCursor
                    drag.target: ghost
                    onPressed: {
                        dragged = false;
                        act.grabToImage(result => bar.shot = result);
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
                        bar.daemon.grabStack(bar.shot?.url ?? "");
                    }
                }
            }
        }
    }
}
