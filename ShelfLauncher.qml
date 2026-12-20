pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import qs.Common
import qs.Services
import qs.DCommon.Widgets

// Shelf's work in DMS's launcher: a live card per kind of work that runs (run/Activity.qml
// writes them to DMS's shared variables), its generic title, how far it is and Cancel; Enter
// opens Shelf. Under the "shelf" trigger the same cards are the results. No file name, ever.
Item {
    id: root

    property var pluginService: null
    property string trigger: "shelf"
    readonly property string sectionTitle: I18n.trFor("shelf", "Shelf")
    readonly property string sectionIcon: "inventory_2"
    readonly property var jobs: PluginService.getGlobalVar("shelf", "jobs", [])

    signal itemsChanged

    function getSectionItems(query) {
        return jobs.map(job => ({
                    "id": "shelf-" + job.kind,
                    "kind": job.kind,
                    "name": job.title,
                    "comment": job.subtitle,
                    "icon": "material:" + job.icon,
                    "categories": ["Shelf"]
                }));
    }
    function getItems(query) {
        return getSectionItems(query);
    }
    function executeItem(item) {
        Quickshell.execDetached(["dms", "ipc", "call", "shelf", "open", "shelf"]);
    }

    // The card: its icon, title and line, and a bar bound to the shared variable, so the
    // progress moves without the launcher rebuilding
    property Component sectionCard: Component {
        Item {
            id: card

            property var launcherItem: null
            readonly property var job: root.jobs.find(j => j.kind === launcherItem?.kind) ?? null

            implicitWidth: 240
            implicitHeight: column.implicitHeight

            Column {
                id: column

                width: parent.width
                spacing: Theme.spacingXS

                Row {
                    width: parent.width
                    spacing: Theme.spacingS

                    DIcon {
                        anchors.verticalCenter: parent.verticalCenter
                        name: card.job?.icon ?? "inventory_2"
                        size: Theme.iconSizeMedium
                        color: Theme.primary
                    }
                    Column {
                        width: parent.width - Theme.iconSizeMedium - (cancel.visible ? cancel.width + Theme.spacingS : 0) - Theme.spacingS
                        anchors.verticalCenter: parent.verticalCenter

                        StyledText {
                            width: parent.width
                            text: card.job?.title ?? ""
                            elide: Text.ElideRight
                            font.pixelSize: Theme.fontSizeMedium
                            font.weight: Theme.fontWeightMedium
                            color: Theme.surfaceText
                        }
                        StyledText {
                            width: parent.width
                            visible: text !== ""
                            text: [card.job?.subtitle ?? "", (card.job?.progress ?? -1) >= 0 ? Math.round(card.job.progress * 100) + " %" : ""].filter(s => s !== "").join(" · ")
                            elide: Text.ElideRight
                            font.pixelSize: Theme.fontSizeSmall
                            font.features: ({ "tnum": 1 })
                            color: Theme.surfaceVariantText
                        }
                    }
                    DActionButton {
                        id: cancel

                        visible: card.job?.cancel === true
                        anchors.verticalCenter: parent.verticalCenter
                        iconName: "close"
                        tooltipText: I18n.trFor("shelf", "Cancel")
                        onClicked: IslandActivityService.invoke("shelf", card.launcherItem.kind, "cancel")
                    }
                }
                Rectangle {
                    width: parent.width
                    height: Theme.spacingXS
                    radius: height / 2
                    visible: (card.job?.progress ?? -1) >= 0
                    color: Theme.secondaryContainer

                    Rectangle {
                        width: parent.width * Math.max(0, card.job?.progress ?? 0)
                        height: parent.height
                        radius: height / 2
                        color: Theme.primary
                    }
                }
            }
        }
    }
}
