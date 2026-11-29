import QtQuick
import qs.Common
import qs.DCommon.Widgets
import "../core/Catalogue.js" as Catalogue
import "SettingsIndex.js" as Index

// The programs behind the actions, as a static list: each Fedora package, the
// commands Shelf runs from it and what for. Reads core/Catalogue.js, runs nothing:
// a missing program is installed from its greyed tile.
CategoryPage {
    id: page
    category: "tools"

    // One row per package, in the catalogue's order: {pkg, tools, use}
    readonly property var packages: {
        const rows = [];
        for (const tool in Catalogue.pkgs) {
            const pkg = Catalogue.pkgs[tool];
            const row = rows.find(r => r.pkg === pkg);
            if (row)
                row.tools.push(tool);
            else
                rows.push({
                    "pkg": pkg,
                    "tools": [tool],
                    "use": I18n.trFor("shelf", Index.TOOL_USES[pkg] || "")
                });
        }
        return rows;
    }

    NoteRow {
        settingKey: "tools"
        visible: page.shown("tools")
        icon: "build"
        label: page.label("tools")
        description: page.help("tools")
    }

    Rectangle {
        visible: page.shown("tools")
        width: parent.width
        height: list.implicitHeight + Theme.spacingS * 2
        radius: Theme.cornerRadiusL
        color: Theme.surfaceContainer

        Column {
            id: list
            x: Theme.spacingM
            y: Theme.spacingS
            width: parent.width - Theme.spacingM * 2

            Repeater {
                model: page.packages
                Item {
                    required property var modelData
                    width: list.width
                    height: 44
                    Column {
                        anchors.left: parent.left
                        anchors.right: pkg.left
                        anchors.rightMargin: Theme.spacingS
                        anchors.verticalCenter: parent.verticalCenter
                        StyledText {
                            width: parent.width
                            text: modelData.tools.join(", ")
                            wrapMode: Text.NoWrap
                            isMonospace: true
                            font.pixelSize: Theme.fontSizeMedium
                            color: Theme.surfaceText
                        }
                        StyledText {
                            width: parent.width
                            text: modelData.use
                            wrapMode: Text.NoWrap
                            font.pixelSize: Theme.fontSizeSmall
                            color: Theme.surfaceVariantText
                        }
                    }
                    StyledText {
                        id: pkg
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        width: Math.min(implicitWidth, parent.width * 0.45)
                        text: modelData.pkg
                        wrapMode: Text.NoWrap
                        isMonospace: true
                        font.pixelSize: Theme.fontSizeSmall
                        color: Theme.surfaceVariantText
                    }
                }
            }
        }
    }
}
