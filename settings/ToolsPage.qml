import QtQuick
import qs.Common
import qs.DCommon.Widgets
import "../core/Catalogue.js" as Catalogue
import "SettingsIndex.js" as Index

// The programs behind the actions: each Fedora package, the commands Shelf runs from it
// and what for (core/Catalogue.js). With the daemon's probe (tools, run/Tools.qml), a
// package with a missing command is greyed and offers Install, as its greyed tile does.
// Without the daemon (Shelf off), the list stays static.
CategoryPage {
    id: page
    category: "tools"

    // The daemon's run/Tools.qml, null without the daemon
    property var tools: null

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

        // Every missing package in one go, one password prompt; the buttons below install one each
        ActionButton {
            visible: (page.tools?.missing?.length ?? 0) > 1
            enabled: page.tools?.installing === ""
            text: page.tools?.installing === page.tools?.all ? I18n.trFor("shelf", "Installing all…") : I18n.trFor("shelf", "Install all (%1)").arg(page.tools?.missing?.length ?? 0)
            onClicked: page.tools.installAll()
        }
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
                    id: line
                    required property var modelData
                    // Once the probe answered: a command of this package is not there
                    readonly property bool missing: page.tools !== null && page.tools.present !== null && modelData.tools.some(tool => !page.tools.has(tool))
                    width: list.width
                    // A long use (tesseract's language packs) wraps instead of being cut by Install
                    height: Math.max(44, about.implicitHeight + Theme.spacingS)
                    Column {
                        id: about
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
                            color: line.missing ? Theme.onSurface_38 : Theme.surfaceText
                        }
                        StyledText {
                            width: parent.width
                            text: modelData.use
                            wrapMode: Text.Wrap
                            font.pixelSize: Theme.fontSizeSmall
                            color: Theme.surfaceVariantText
                        }
                    }
                    StyledText {
                        id: pkg
                        anchors.right: install.visible ? install.left : parent.right
                        anchors.rightMargin: install.visible ? Theme.spacingS : 0
                        anchors.verticalCenter: parent.verticalCenter
                        width: Math.min(implicitWidth, parent.width * 0.45)
                        // As the package manager names it; a hint where it cannot install it
                        text: line.missing && !page.tools.can(modelData.pkg) ? I18n.trFor("shelf", "Install %1 with your package manager").arg(modelData.pkg) : page.tools?.nameOf(modelData.pkg) ?? modelData.pkg
                        wrapMode: Text.NoWrap
                        isMonospace: true
                        font.pixelSize: Theme.fontSizeSmall
                        color: Theme.surfaceVariantText
                    }
                    // One install at a time (pkexec asks); the probe after it takes the button away
                    ActionButton {
                        id: install
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        visible: line.missing && page.tools.can(line.modelData.pkg)
                        enabled: page.tools?.installing === ""
                        text: page.tools?.installing === line.modelData.pkg || page.tools?.installing === page.tools?.all ? I18n.trFor("shelf", "Installing…") : I18n.trFor("shelf", "Install")
                        onClicked: page.tools.install(line.modelData.pkg)
                    }
                }
            }
        }
    }
}
