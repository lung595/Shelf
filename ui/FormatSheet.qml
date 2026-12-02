import QtQuick
import qs.Common
import qs.DCommon.Widgets
import qs.Modals.Common
import "../core/Catalogue.js" as Catalogue
import "../core/Format.js" as Rules
import "../core/Parse.js" as Parse

// "Format…" on the places' USB drive (its tile's menu, the palette, the Island's card): a sheet
// of its own over the screen, as DMS's dialogs are. It names the drive run/Format.qml found (or
// says why it may not be formatted), then offers the format (one whose mkfs is missing is greyed,
// with its Install), the volume's name as that format keeps it, encryption with a passphrase
// typed twice, a full erase and the whole drive. "Format…" only asks: the daemon's confirmation
// comes next (formatConfirm), and nothing is touched before its yes. While the format runs the
// sheet shows the step and the share done; closed meanwhile, it shows them again when reopened.
// The passphrase lives in its two fields only: they are emptied the moment the format starts,
// and go with the sheet's content when it closes.
DModal {
    id: sheet

    required property var daemon
    readonly property var run: daemon.formatter
    readonly property var tools: daemon.tools
    readonly property var drive: run.found?.drive ?? null
    readonly property real pad: Theme.spacingL

    layerNamespace: "dms:shelf-format"
    modalWidth: Math.min(460, screenWidth - Theme.spacingXL * 2)
    modalHeight: Math.min((contentLoader?.item?.wanted ?? 320), screenHeight - Theme.spacingXL * 2)

    content: Component {
        FocusScope {
            id: body

            // What the user chose; set once, when the drive is known
            property bool filled: false
            property string type: ""
            property bool encrypt: false
            property bool erase: false
            property bool whole: false
            readonly property var format: Rules.format(type)
            // The tile's volume went (a format that stopped halfway): only the whole drive is left
            readonly property bool wholeOnly: (sheet.drive?.part ?? "") === ""
            readonly property string secret: encrypt ? Rules.secret(pass.text, again.text) : ""
            readonly property bool ready: sheet.drive !== null && format !== null && !sheet.run.formats.find(f => f.type === type).missing && secret === ""
            readonly property real wanted: column.implicitHeight + sheet.pad * 2

            // The first look at the drive fills the sheet; a later one (after a failure) keeps
            // what was chosen
            function fill() {
                const d = sheet.drive;
                if (!d)
                    return;
                if (!filled) {
                    type = Rules.preferred(sheet.run.formats);
                    name.text = Rules.label(type, d.label, true);
                    whole = Rules.wholeFirst(d);
                    filled = true;
                }
                if (wholeOnly)
                    whole = true;
            }

            function pick(next) {
                type = next;
                name.text = Rules.label(next, name.text, true);
            }

            function choice() {
                return {
                    "type": type,
                    "label": name.text,
                    "whole": whole,
                    "erase": erase,
                    "encrypt": encrypt,
                    "passphrase": encrypt ? pass.text : "",
                    "again": encrypt ? again.text : ""
                };
            }

            anchors.fill: parent
            focus: true
            Component.onCompleted: fill()

            Connections {
                target: sheet

                function onDriveChanged() {
                    body.fill();
                }
            }
            Connections {
                target: sheet.run

                // Started: the passphrase has gone to the script, the fields let go of it
                function onWorkingChanged() {
                    if (sheet.run.working) {
                        pass.text = "";
                        again.text = "";
                    }
                }
            }

            DFlickable {
                anchors.fill: parent
                anchors.margins: sheet.pad
                contentHeight: column.implicitHeight
                boundsBehavior: Flickable.StopAtBounds
                clip: true

                Column {
                    id: column

                    width: parent.width
                    spacing: Theme.spacingM

                    Row {
                        width: parent.width
                        spacing: Theme.spacingM

                        DIcon {
                            anchors.verticalCenter: parent.verticalCenter
                            name: "usb"
                            size: Theme.iconSize
                            color: Theme.primary
                        }

                        Column {
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width - Theme.iconSize - parent.spacing

                            StyledText {
                                objectName: "formatTitle"
                                width: parent.width
                                elide: Text.ElideRight
                                // The volume's own name, from the drive: plain text
                                textFormat: Text.PlainText
                                text: sheet.drive ? I18n.trFor("shelf", "Format %1").arg(sheet.drive.label || sheet.drive.name) : I18n.trFor("shelf", "Format a USB drive")
                                font.pixelSize: Theme.fontSizeLarge
                                font.weight: Theme.fontWeightMedium
                                color: Theme.surfaceText
                            }

                            StyledText {
                                objectName: "formatDrive"
                                width: parent.width
                                visible: sheet.drive !== null
                                elide: Text.ElideRight
                                textFormat: Text.PlainText
                                text: sheet.drive ? sheet.drive.name + " · " + Parse.size(sheet.drive.size) + " · " + sheet.drive.path : ""
                                font.pixelSize: Theme.fontSizeSmall
                                color: Theme.surfaceVariantText
                            }
                        }
                    }

                    Row {
                        visible: sheet.run.scanning
                        spacing: Theme.spacingS

                        DCircularWavyProgress {
                            anchors.verticalCenter: parent.verticalCenter
                            strokeWidth: 2
                            width: Theme.iconSize - 4
                            height: width
                            indeterminate: true
                            color: Theme.primary
                        }

                        StyledText {
                            anchors.verticalCenter: parent.verticalCenter
                            text: I18n.trFor("shelf", "Looking at the drive…")
                            font.pixelSize: Theme.fontSizeSmall
                            color: Theme.surfaceVariantText
                        }
                    }

                    // Why the last format stopped, then why this drive may not be formatted at all
                    StyledText {
                        objectName: "formatError"
                        width: parent.width
                        visible: text !== "" && !sheet.run.working
                        wrapMode: Text.Wrap
                        text: sheet.run.error
                        font.pixelSize: Theme.fontSizeSmall
                        font.weight: Theme.fontWeightMedium
                        color: Theme.error
                    }

                    StyledText {
                        objectName: "formatRefused"
                        width: parent.width
                        visible: !sheet.run.scanning && !sheet.run.working && sheet.run.found !== null && sheet.drive === null
                        wrapMode: Text.Wrap
                        text: I18n.trFor("shelf", sheet.run.found?.why ?? "")
                        font.pixelSize: Theme.fontSizeMedium
                        color: Theme.surfaceText
                    }

                    // --- the choices -----------------------------------------------------------
                    Column {
                        id: choices

                        width: parent.width
                        visible: sheet.drive !== null && !sheet.run.working
                        spacing: Theme.spacingM

                        Flow {
                            width: parent.width
                            spacing: Theme.spacingS

                            Repeater {
                                model: sheet.run.formats

                                DButton {
                                    required property var modelData

                                    objectName: "format-" + modelData.type
                                    text: modelData.name
                                    variant: modelData.type === body.type ? "filled" : "tonal"
                                    enabled: !modelData.missing
                                    onClicked: body.pick(modelData.type)
                                }
                            }
                        }

                        // A greyed format: the package its mkfs comes in, and the Tools page's Install
                        Repeater {
                            model: sheet.run.formats.filter(f => f.missing)

                            Row {
                                id: lack

                                required property var modelData
                                readonly property string pkg: Catalogue.pkgs[modelData.tool]

                                objectName: "formatMissing"
                                width: choices.width
                                spacing: Theme.spacingS

                                StyledText {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: parent.width - (install.visible ? install.width + parent.spacing : 0)
                                    wrapMode: Text.Wrap
                                    text: I18n.trFor("shelf", "%1 needs %2").arg(lack.modelData.name).arg(sheet.tools.nameOf(lack.pkg))
                                    font.pixelSize: Theme.fontSizeSmall
                                    color: Theme.surfaceVariantText
                                }

                                DButton {
                                    id: install

                                    objectName: "formatInstall"
                                    anchors.verticalCenter: parent.verticalCenter
                                    visible: sheet.tools.can(lack.pkg)
                                    enabled: sheet.tools.installing === ""
                                    variant: "text"
                                    text: sheet.tools.installing === lack.pkg ? I18n.trFor("shelf", "Installing…") : I18n.trFor("shelf", "Install")
                                    onClicked: sheet.tools.install(lack.pkg)
                                }
                            }
                        }

                        Column {
                            width: parent.width
                            spacing: Theme.spacingXS

                            DTextField {
                                id: name

                                objectName: "formatName"
                                width: parent.width
                                fieldHeight: Theme.buttonHeightS
                                focus: true
                                // It shows once the drive is known, and again after a format that
                                // stopped: the keyboard is the name's each time
                                onVisibleChanged: {
                                    if (visible)
                                        forceActiveFocus();
                                }
                                placeholderText: I18n.trFor("shelf", "Name of the volume")
                                // Only what the format keeps stays in the field, as it is typed
                                onTextEdited: {
                                    const kept = Rules.label(body.type, text, true);
                                    if (kept !== text)
                                        text = kept;
                                }
                            }

                            StyledText {
                                width: parent.width
                                text: (body.type === "vfat" ? I18n.trFor("shelf", "Up to %1 characters, in capitals") : I18n.trFor("shelf", "Up to %1 characters")).arg(body.format?.max ?? 0)
                                font.pixelSize: Theme.fontSizeSmall
                                color: Theme.surfaceVariantText
                            }
                        }

                        DToggle {
                            objectName: "formatEncrypt"
                            width: parent.width
                            text: I18n.trFor("shelf", "Encrypt with a passphrase (LUKS)")
                            description: I18n.trFor("shelf", "Only Linux can unlock it. A lost passphrase cannot be recovered.")
                            checked: body.encrypt
                            onToggled: on => body.encrypt = on
                        }

                        Column {
                            width: parent.width
                            visible: body.encrypt
                            spacing: Theme.spacingS

                            DTextField {
                                id: pass

                                objectName: "formatPass"
                                width: parent.width
                                fieldHeight: Theme.buttonHeightS
                                showPasswordToggle: true
                                echoMode: passwordVisible ? TextInput.Normal : TextInput.Password
                                placeholderText: I18n.trFor("shelf", "Passphrase")
                            }

                            DTextField {
                                id: again

                                objectName: "formatAgain"
                                width: parent.width
                                fieldHeight: Theme.buttonHeightS
                                showPasswordToggle: true
                                echoMode: passwordVisible ? TextInput.Normal : TextInput.Password
                                placeholderText: I18n.trFor("shelf", "Passphrase, again")
                            }

                            // Said once there is something to compare
                            StyledText {
                                objectName: "formatSecret"
                                width: parent.width
                                visible: again.text !== "" && body.secret !== ""
                                wrapMode: Text.Wrap
                                text: I18n.trFor("shelf", body.secret)
                                font.pixelSize: Theme.fontSizeSmall
                                color: Theme.error
                            }
                        }

                        DToggle {
                            objectName: "formatErase"
                            width: parent.width
                            text: I18n.trFor("shelf", "Full erase")
                            description: I18n.trFor("shelf", "Writes zeros over everything first. Slow: minutes on a small stick, hours on a large drive.")
                            checked: body.erase
                            onToggled: on => body.erase = on
                        }

                        DToggle {
                            objectName: "formatWhole"
                            width: parent.width
                            enabled: !body.wholeOnly
                            text: I18n.trFor("shelf", "Whole drive (new partition table)")
                            description: body.whole ? I18n.trFor("shelf", "Every partition is erased; the drive gets one partition (GPT).") : I18n.trFor("shelf", "Only %1 is formatted; the rest of the drive stays.").arg(sheet.drive?.part ?? "")
                            checked: body.whole
                            onToggled: on => body.whole = on || body.wholeOnly
                        }
                    }

                    // --- while it runs -----------------------------------------------------------
                    Column {
                        width: parent.width
                        visible: sheet.run.working
                        spacing: Theme.spacingS

                        Row {
                            spacing: Theme.spacingS

                            DCircularWavyProgress {
                                anchors.verticalCenter: parent.verticalCenter
                                visible: sheet.run.working && sheet.run.progress < 0
                                strokeWidth: 2
                                width: Theme.iconSize - 4
                                height: width
                                indeterminate: true
                                color: Theme.primary
                            }

                            StyledText {
                                objectName: "formatStep"
                                anchors.verticalCenter: parent.verticalCenter
                                text: I18n.trFor("shelf", Rules.steps[sheet.run.step] ?? Rules.steps.format) + (sheet.run.progress >= 0 ? "  " + Math.round(sheet.run.progress * 100) + " %" : "")
                                font.pixelSize: Theme.fontSizeMedium
                                color: Theme.surfaceText
                            }
                        }

                        M3WaveProgress {
                            objectName: "formatBar"
                            visible: sheet.run.working && sheet.run.progress >= 0
                            width: parent.width
                            height: Theme.spacingM
                            lineWidth: 1.5
                            value: Math.max(0, sheet.run.progress)
                            isPlaying: visible
                        }

                        StyledText {
                            width: parent.width
                            wrapMode: Text.Wrap
                            text: I18n.trFor("shelf", "Leave the drive plugged in until it is done.")
                            font.pixelSize: Theme.fontSizeSmall
                            color: Theme.surfaceVariantText
                        }
                    }

                    Row {
                        anchors.right: parent.right
                        spacing: Theme.spacingS

                        DButton {
                            objectName: "formatCancel"
                            variant: "text"
                            text: sheet.run.working ? I18n.trFor("shelf", "Cancel") : I18n.trFor("shelf", "Close")
                            onClicked: sheet.run.working ? sheet.run.cancel() : sheet.close()
                        }

                        DButton {
                            objectName: "formatGo"
                            visible: !sheet.run.working && sheet.drive !== null
                            enabled: body.ready
                            text: I18n.trFor("shelf", "Format…")
                            onClicked: sheet.daemon.formatConfirm(body.choice())
                        }
                    }
                }
            }
        }
    }
}
