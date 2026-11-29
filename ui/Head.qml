import QtQuick
import qs.Common
import qs.DCommon.Widgets

// The face's header, one line: the two tabs as a button group, then search and
// "add a file". The search field stays folded into its icon until it is asked
// for or typed in; it keeps the keyboard and hands every key to the face first.
Item {
    id: head

    required property var face
    // Where the search field sends its keys before it reads them
    required property Item forward
    readonly property alias search: field

    height: Theme.buttonHeightS

    DButtonGroup {
        id: pill

        anchors.verticalCenter: parent.verticalCenter
        checkEnabled: false
        arrowKeysSelect: false
        model: [
            {
                "text": I18n.trFor("shelf", "Shelf"),
                "icon": "inventory_2"
            },
            {
                "text": I18n.trFor("shelf", "Clipboard"),
                "icon": "content_paste"
            }
        ]
        onSelectionChanged: (index, selected) => {
            if (selected)
                head.face.daemon.tab = index === 0 ? "shelf" : "clipboard";
        }

        Binding on currentIndex {
            value: head.face.onShelf ? 0 : 1
        }
    }

    Row {
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        spacing: Theme.spacingXS

        DSearchField {
            id: field

            anchors.verticalCenter: parent.verticalCenter
            width: head.face.searching ? head.width - pill.width - Theme.buttonHeightS * 2 - Theme.spacingL : 0
            fieldHeight: head.height
            opacity: head.face.searching ? 1 : 0
            clip: true
            focus: true
            keyForwardTargets: [head.forward]
            placeholderText: head.face.onShelf ? I18n.trFor("shelf", "Search the shelf") : I18n.trFor("shelf", "Search the clipboard")

            Behavior on width {
                Motion.Spatial {}
            }
        }

        DActionButton {
            anchors.verticalCenter: parent.verticalCenter
            visible: !head.face.searching
            buttonSize: Theme.buttonHeightS
            iconSize: Theme.iconSize
            iconName: "search"
            iconColor: Theme.surfaceVariantText
            tooltipText: I18n.trFor("shelf", "Search (or just type)")
            onClicked: {
                head.face.wantSearch = true;
                head.face.focusFace();
            }
        }

        // Clear the open tab in two presses: the icon unfolds into a red "Clear all?" pill
        // that a second press confirms; left alone, or on a tab switch, it folds back
        Item {
            id: sweep

            property bool armed: false
            readonly property bool onShelf: head.face.onShelf

            objectName: "sweep"

            anchors.verticalCenter: parent.verticalCenter
            visible: !head.face.searching && head.face.items.count > 0
            width: armed ? confirm.implicitWidth : Theme.buttonHeightS
            height: Theme.buttonHeightS
            clip: true
            onVisibleChanged: armed = false
            onOnShelfChanged: armed = false

            Behavior on width {
                Motion.Spatial {}
            }

            Timer {
                running: sweep.armed
                interval: 4000
                onTriggered: sweep.armed = false
            }

            DActionButton {
                anchors.verticalCenter: parent.verticalCenter
                buttonSize: Theme.buttonHeightS
                iconSize: Theme.iconSize
                iconName: "delete_sweep"
                iconColor: Theme.surfaceVariantText
                tooltipText: sweep.onShelf ? I18n.trFor("shelf", "Clear the shelf (pinned items and the files on disk stay)") : I18n.trFor("shelf", "Clear the history (pinned entries stay)")
                enabled: !sweep.armed
                opacity: sweep.armed ? 0 : 1
                onClicked: sweep.armed = true

                Behavior on opacity {
                    Motion.Effect {}
                }
            }

            DButton {
                id: confirm

                anchors.verticalCenter: parent.verticalCenter
                variant: "tonal"
                danger: true
                iconName: "delete_sweep"
                text: I18n.trFor("shelf", "Clear all?")
                enabled: sweep.armed
                opacity: sweep.armed ? 1 : 0
                onClicked: {
                    sweep.armed = false;
                    head.face.daemon.clearTab();
                }

                Behavior on opacity {
                    Motion.Effect {}
                }
            }
        }

        DActionButton {
            anchors.verticalCenter: parent.verticalCenter
            buttonSize: Theme.buttonHeightS
            iconSize: Theme.iconSize
            iconName: "add"
            iconColor: Theme.surfaceVariantText
            tooltipText: I18n.trFor("shelf", "Add a file to the shelf")
            onClicked: head.face.daemon.browse()
        }
    }
}
