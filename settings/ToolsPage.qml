import QtQuick
import qs.Common
import qs.DCommon.Widgets
import "../core/Catalogue.js" as Catalogue
import "../core/Ocr.js" as Ocr
import "SettingsIndex.js" as Index

// The programs behind the actions: each Fedora package, the commands Shelf runs from it
// and what for (core/Catalogue.js). With the daemon's probe (tools, run/Tools.qml), a
// package with a missing command is greyed and offers Install, as its greyed tile does.
// Once tesseract is there, its language packs follow: the script detection's, those of the
// languages typed in Actions, and those of each script Live Text met in a picture since Shelf
// started (run/Tools.qml scripts).
// Without the daemon (Shelf off), the list stays static.
CategoryPage {
    id: page
    category: "tools"

    // The daemon's run/Tools.qml, null without the daemon
    property var tools: null

    // One row per package, in the catalogue's order: {pkg, tools, use}; then tesseract's
    // language packs, {pkg (the first pack's), tools (their codes), use, codes}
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
        const pack = (codes, use) => ({ "pkg": Catalogue.langpack(codes[0]), "tools": codes, use, codes });
        rows.push(pack(["osd"], I18n.trFor("shelf", "Tells which script a picture's text is in, so Live Text reads it in its language")));
        const typed = (page.tools?.typed ?? "").split("+").filter(code => code !== "" && !(page.tools?.langs ?? "").split("+").includes(code));
        if (typed.length > 0)
            rows.push(pack(typed, I18n.trFor("shelf", "Text in pictures: the languages you typed")));
        for (const script of page.tools?.scripts ?? [])
            rows.push(pack(Ocr.scripts[script][0].split(" "), I18n.trFor("shelf", "Text in pictures: %1").arg(I18n.trFor("shelf", Ocr.scriptName(script)))));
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
                    // A row of language packs: their codes; shown once tesseract is there
                    readonly property var codes: modelData.codes ?? []
                    // Once the probe answered: a command of this package is not there, or a pack
                    readonly property bool missing: page.tools !== null && page.tools.present !== null && (codes.length > 0 ? codes.some(code => page.tools.present["lang:" + code] !== true) : modelData.tools.some(tool => !page.tools.has(tool)))
                    readonly property bool can: page.tools !== null && (codes.length > 0 ? codes.every(code => page.tools.can(Catalogue.langpack(code))) : page.tools.can(modelData.pkg))
                    visible: codes.length === 0 || page.tools?.present?.tesseract === true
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
                        text: line.missing && !line.can ? I18n.trFor("shelf", "Install %1 with your package manager").arg(modelData.pkg) : page.tools?.nameOf(modelData.pkg) ?? modelData.pkg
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
                        visible: line.missing && line.can
                        enabled: page.tools?.installing === ""
                        text: page.tools?.installing === line.modelData.pkg || page.tools?.installing === page.tools?.all ? I18n.trFor("shelf", "Installing…") : I18n.trFor("shelf", "Install")
                        onClicked: line.codes.length > 0 ? page.tools.installLangs(line.codes) : page.tools.install(line.modelData.pkg)
                    }
                }
            }
        }
    }
}
