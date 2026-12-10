import QtQuick
import qs.Common
import qs.DCommon.Widgets

// Preview stand-in for DMS's ConfirmModal: the same showWithOptions() and _activate(), Cancel
// selected first as DMS's dialog has it, drawn over its parent (the screen) while open, so a
// picture shows it and a test answers it with _activate(0) (Cancel) or _activate(1)
Item {
    id: root

    property string confirmTitle: ""
    property string confirmMessage: ""
    property string confirmButtonText: "Confirm"
    property string cancelButtonText: "Cancel"
    property bool danger: false
    property var onConfirm: function () {}
    property var onCancel: function () {}
    property bool shouldBeVisible: false
    property bool useOverlayLayer: false
    property int selectedButton: 0

    function showWithOptions(options) {
        confirmTitle = options.title || "";
        confirmMessage = options.message || "";
        confirmButtonText = options.confirmText || "Confirm";
        cancelButtonText = options.cancelText || "Cancel";
        danger = options.danger === true;
        onConfirm = options.onConfirm || (() => {});
        onCancel = options.onCancel || (() => {});
        selectedButton = 0;
        shouldBeVisible = true;
    }

    function close() {
        shouldBeVisible = false;
    }

    function _activate(button) {
        close();
        if (button === 0) {
            onCancel && onCancel();
            return;
        }
        onConfirm && onConfirm();
    }

    anchors.fill: parent
    visible: shouldBeVisible

    Rectangle {
        anchors.fill: parent
        color: Theme.withAlpha(Theme.scrimColor, 0.4)
    }

    Rectangle {
        anchors.centerIn: parent
        width: 350
        height: body.implicitHeight + Theme.spacingL * 2
        radius: Theme.cornerRadiusL
        color: Theme.surfaceContainer

        Column {
            id: body

            x: Theme.spacingL
            y: Theme.spacingL
            width: parent.width - Theme.spacingL * 2
            spacing: Theme.spacingM

            StyledText {
                width: parent.width
                text: root.confirmTitle
                textFormat: Text.PlainText
                font.pixelSize: Theme.fontSizeLarge
                font.weight: Font.Medium
                color: Theme.surfaceText
                wrapMode: Text.Wrap
            }

            StyledText {
                width: parent.width
                text: root.confirmMessage
                textFormat: Text.PlainText
                font.pixelSize: Theme.fontSizeMedium
                color: Theme.surfaceVariantText
                wrapMode: Text.Wrap
            }

            Row {
                width: parent.width
                spacing: Theme.spacingS

                DButton {
                    width: (parent.width - parent.spacing) / 2
                    text: root.cancelButtonText
                    variant: "tonal"
                    onClicked: root._activate(0)
                }

                DButton {
                    width: (parent.width - parent.spacing) / 2
                    text: root.confirmButtonText
                    variant: root.danger ? "tonal" : "filled"
                    danger: root.danger
                    onClicked: root._activate(1)
                }
            }
        }
    }
}
