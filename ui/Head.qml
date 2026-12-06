import QtQuick
import qs.Common
import qs.DCommon.Widgets
import "../core/Queue.js" as Queue

// The face's header, one line: the two tabs as a button group, then search, the
// paste queue, private mode, "clear all" and "add a file". The search field stays folded into its
// icon until it is asked for or typed in; it keeps the keyboard and hands every key
// to the face first. While a place is browsed (ui/Places.qml), the tabs give their place to the
// breadcrumb (ui/Crumbs.qml), the search filters the folder shown, and "clear all" and "+" to
// "read again" and, on a USB drive, "eject".
Item {
    id: head

    required property var face
    // Where the search field sends its keys before it reads them
    required property Item forward
    readonly property alias search: field
    readonly property alias crumbs: crumbs
    readonly property bool browsing: head.face.browsing
    // What stands left of the search field
    readonly property real lead: browsing ? crumbs.implicitWidth : pill.width

    // Where the Shelf pill comes back for a file kept from a place (ShelfFace.shelfSpot), the
    // middle of a pill `width` wide: before the search icon, where the header has room. Once the
    // field is open (a path typed) it has none: the pill is back where its tab is, over the
    // arrows, which the keyboard does not need, and never over the words typed
    function shelfSpot(width) {
        return Qt.point(head.face.searching ? width / 2 : tools.x + lens.x - Theme.spacingS - width / 2, head.height / 2);
    }

    height: Theme.buttonHeightS

    function openSearch() {
        head.face.wantSearch = true;
        head.face.focusFace();
    }

    DButtonGroup {
        id: pill

        anchors.verticalCenter: parent.verticalCenter
        checkEnabled: false
        arrowKeysSelect: false
        opacity: head.browsing ? 0 : 1
        visible: opacity > 0
        scale: head.browsing ? 0.9 : 1
        transformOrigin: Item.Left

        Behavior on opacity {
            Motion.Effect {}
        }
        Behavior on scale {
            Motion.Spatial {}
        }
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
            // A clicked tab keeps the keyboard, and Space would then press it again instead of
            // widening the preview: the keys go back to the face
            Qt.callLater(head.face.focusFace);
        }

        Binding on currentIndex {
            value: head.face.onShelf ? 0 : 1
        }
    }

    Crumbs {
        id: crumbs

        anchors.verticalCenter: parent.verticalCenter
        face: head.face
        // The search field, once open, keeps the right half; else only the buttons do
        room: head.width - (head.face.searching ? head.width / 2 : Theme.buttonHeightS * (eject.visible ? 3 : 2) + Theme.spacingS * 2)
        opacity: head.browsing ? 1 : 0
        visible: opacity > 0

        Behavior on opacity {
            Motion.Effect {}
        }
    }

    Row {
        id: tools

        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        spacing: Theme.spacingXS

        DSearchField {
            id: field

            anchors.verticalCenter: parent.verticalCenter
            // The clipboard tab has no "+": the field takes its room
            width: head.face.searching ? head.width - head.lead - Theme.buttonHeightS * 2 - Theme.spacingL + (head.face.onShelf ? 0 : Theme.buttonHeightS + Theme.spacingXS) - (line.visible ? line.width + Theme.spacingXS : 0) - (hush.visible ? hush.width + Theme.spacingXS : 0) : 0
            fieldHeight: head.height
            opacity: head.face.searching ? 1 : 0
            clip: true
            focus: true
            keyForwardTargets: [head.forward]
            // A leading is:<type> on the clipboard tab: the type it narrows to, as a pill
            trailingContent: head.face.remote && head.face.daemon.feed.filter.label !== "" ? filterPill : null
            placeholderText: head.face.placing ? I18n.trFor("shelf", "Search a folder of the drive") : head.browsing ? I18n.trFor("shelf", "Filter this folder") : head.face.onShelf ? I18n.trFor("shelf", "Search the shelf") : I18n.trFor("shelf", "Search the clipboard")

            // Opens with the expressive spring; closes on a calm curve, no overshoot, the words
            // fading first so the pill folds back empty into its icon
            Behavior on width {
                NumberAnimation {
                    duration: head.face.searching ? Theme.expressiveDurations.expressiveDefaultSpatial : Theme.expressiveDurations.expressiveFastSpatial
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: head.face.searching ? Theme.expressiveCurves.expressiveDefaultSpatial : Theme.expressiveCurves.emphasizedDecel
                }
            }
            Behavior on opacity {
                NumberAnimation {
                    duration: head.face.searching ? Theme.expressiveDurations.expressiveEffects : Theme.expressiveDurations.expressiveFastSpatial
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: head.face.searching ? Theme.expressiveCurves.expressiveEffects : Theme.expressiveCurves.standard
                }
            }
        }

        Component {
            id: filterPill

            DBadge {
                objectName: "filterPill"
                readonly property var filter: head.face.daemon.feed.filter
                text: filter.type === "long_text" ? I18n.trFor("shelf", "Long text") : I18n.trFor("shelf", filter.label)
            }
        }

        // The search icon and its "/" key, one target: both fold away as the field unfolds
        // from the same spot, and come back as it folds
        Item {
            id: lens

            objectName: "lens"

            anchors.verticalCenter: parent.verticalCenter
            width: head.face.searching ? 0 : glass.width + slash.width
            height: Theme.buttonHeightS
            visible: width > 0.5
            opacity: head.face.searching ? 0 : 1

            Behavior on width {
                Motion.Spatial {}
            }
            Behavior on opacity {
                Motion.Effect {}
            }

            DActionButton {
                id: glass

                anchors.verticalCenter: parent.verticalCenter
                buttonSize: Theme.buttonHeightS
                iconSize: Theme.iconSize
                iconName: "search"
                iconColor: Theme.surfaceVariantText
                tooltipText: I18n.trFor("shelf", "Search (/ or just type)")
                scale: head.face.searching ? 0.6 : 1
                onClicked: head.openSearch()

                Behavior on scale {
                    Motion.Spatial {}
                }
            }

            DKeycap {
                id: slash

                objectName: "slash"

                anchors.left: glass.right
                anchors.verticalCenter: parent.verticalCenter
                text: "/"
                opacity: lensHover.hovered ? 1 : 0.7

                Behavior on opacity {
                    Motion.Effect {}
                }

                TapHandler {
                    onTapped: head.openSearch()
                }
            }

            HoverHandler {
                id: lensHover
            }
        }


        // The paste queue: an icon on the clipboard tab; once on, a pill with its counter, "2 of 5"
        // for the next paste, on both tabs until a press stops it
        Item {
            id: line

            readonly property var daemon: head.face.daemon
            readonly property var counter: Queue.counter(daemon.queue)

            objectName: "queue"

            anchors.verticalCenter: parent.verticalCenter
            visible: daemon.queue.on || !head.face.onShelf
            width: daemon.queue.on ? running.implicitWidth : Theme.buttonHeightS
            height: Theme.buttonHeightS
            clip: true

            Behavior on width {
                Motion.Spatial {}
            }

            DActionButton {
                anchors.verticalCenter: parent.verticalCenter
                buttonSize: Theme.buttonHeightS
                iconSize: Theme.iconSize
                iconName: "playlist_add"
                iconColor: Theme.surfaceVariantText
                tooltipText: I18n.trFor("shelf", "Paste queue: copy several things, then each paste gives the next one")
                enabled: !line.daemon.queue.on
                opacity: line.daemon.queue.on ? 0 : 1
                onClicked: line.daemon.startQueue()

                Behavior on opacity {
                    Motion.Effect {}
                }
            }

            DButton {
                id: running

                anchors.verticalCenter: parent.verticalCenter
                variant: "tonal"
                iconName: "playlist_play"
                text: line.counter ? I18n.trFor("shelf", line.counter[0]).arg(line.counter[1]).arg(line.counter[2]) : I18n.trFor("shelf", "Queue on")
                tooltipText: I18n.trFor("shelf", "Stop the paste queue")
                enabled: line.daemon.queue.on
                opacity: line.daemon.queue.on ? 1 : 0
                onClicked: line.daemon.stopQueue()

                Behavior on opacity {
                    Motion.Effect {}
                }
            }
        }

        // Private mode: an icon on the clipboard tab; once on, a pill with the minutes left, on both
        // tabs until it ends or a press ends it
        Item {
            id: hush

            readonly property var daemon: head.face.daemon

            objectName: "private"

            anchors.verticalCenter: parent.verticalCenter
            visible: daemon.privateOn || !head.face.onShelf
            width: daemon.privateOn ? left.implicitWidth : Theme.buttonHeightS
            height: Theme.buttonHeightS
            clip: true

            Behavior on width {
                Motion.Spatial {}
            }

            DActionButton {
                anchors.verticalCenter: parent.verticalCenter
                buttonSize: Theme.buttonHeightS
                iconSize: Theme.iconSize
                iconName: "visibility_off"
                iconColor: Theme.surfaceVariantText
                tooltipText: I18n.trFor("shelf", "Private mode: nothing you copy is kept for %1 minutes").arg(hush.daemon.settings.privateMinutes)
                enabled: !hush.daemon.privateOn
                opacity: hush.daemon.privateOn ? 0 : 1
                onClicked: hush.daemon.privateStart()

                Behavior on opacity {
                    Motion.Effect {}
                }
            }

            DButton {
                id: left

                anchors.verticalCenter: parent.verticalCenter
                variant: "tonal"
                iconName: "visibility_off"
                text: I18n.trFor("shelf", "%1 min").arg(hush.daemon.privateMinutes)
                tooltipText: I18n.trFor("shelf", "End private mode")
                enabled: hush.daemon.privateOn
                opacity: hush.daemon.privateOn ? 1 : 0
                onClicked: hush.daemon.privateEnd()

                Behavior on opacity {
                    Motion.Effect {}
                }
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
            visible: !head.face.searching && head.face.items.count > 0 && !head.browsing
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

        // Files go on the shelf only: the Clipboard tab has nothing to add
        DActionButton {
            objectName: "add"
            anchors.verticalCenter: parent.verticalCenter
            visible: head.face.onShelf && !head.browsing
            buttonSize: Theme.buttonHeightS
            iconSize: Theme.iconSize
            iconName: "add"
            iconColor: Theme.surfaceVariantText
            tooltipText: I18n.trFor("shelf", "Add a file to the shelf")
            onClicked: head.face.daemon.browse()
        }

        DActionButton {
            objectName: "settings"
            anchors.verticalCenter: parent.verticalCenter
            visible: !head.browsing
            buttonSize: Theme.buttonHeightS
            iconSize: Theme.iconSize
            iconName: "settings"
            iconColor: Theme.surfaceVariantText
            tooltipText: I18n.trFor("shelf", "Settings")
            onClicked: head.face.panelDo("settings")
        }

        // A cloud drive sends no notice of a change: the folder is read again on demand
        DActionButton {
            objectName: "placeRefresh"
            anchors.verticalCenter: parent.verticalCenter
            // A drive being formatted has no folder to read, nor one to eject (run/Format.qml)
            visible: head.browsing && !head.face.formatting
            buttonSize: Theme.buttonHeightS
            iconSize: Theme.iconSize
            iconName: "refresh"
            iconColor: Theme.surfaceVariantText
            tooltipText: I18n.trFor("shelf", "Read this folder again (F5)")
            onClicked: head.face.daemon.places.refresh()
        }

        DActionButton {
            id: eject

            objectName: "placeEject"
            anchors.verticalCenter: parent.verticalCenter
            visible: head.browsing && head.face.daemon.places.at === "usb" && !head.face.formatting
            buttonSize: Theme.buttonHeightS
            iconSize: Theme.iconSize
            iconName: "eject"
            iconColor: Theme.surfaceVariantText
            tooltipText: I18n.trFor("shelf", "Eject %1").arg(head.face.daemon.places.names.usb)
            onClicked: head.face.daemon.places.eject()
        }
    }
}
