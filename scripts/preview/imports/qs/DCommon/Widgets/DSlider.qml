import QtQuick
import QtQuick.Controls as Controls
import qs.Common

// Stands in for DMS's DSlider offscreen: its track (filled to the value, the rest in the track
// colour), the handle between them, its keys and wheel, and the signals DMS's sends. A Control
// like DMS's: a press or a drag takes the keys (forceActiveFocus), the wheel too unless off
Controls.Control {
    id: slider
    property int value: 50
    property int minimum: 0
    property int maximum: 100
    property int step: 1
    property int wheelStep: 1
    property bool isDragging: false
    property string size: "s"
    property bool showValue: true
    property string unit: ""
    property color fillColor: Theme.primary
    property color trackColor: Theme.secondaryContainer
    readonly property real trackHeight: Theme.sliderTrackHeight
    readonly property real handleHeight: Theme.sliderHandleHeight
    readonly property real ratio: maximum > minimum ? (value - minimum) / (maximum - minimum) : 0
    signal sliderValueChanged(int newValue)
    signal sliderDragFinished(int finalValue)

    function commit(v) {
        const clamped = Math.max(minimum, Math.min(maximum, Math.round(v)));
        if (clamped === value)
            return;
        value = clamped;
        sliderValueChanged(clamped);
    }

    height: handleHeight + Theme.spacingXS
    focusPolicy: enabled ? wheelEnabled ? Qt.WheelFocus : Qt.StrongFocus : Qt.NoFocus
    wheelEnabled: true
    Keys.onRightPressed: commit(value + step)
    Keys.onLeftPressed: commit(value - step)

    Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        width: Math.max(0, handle.x - Theme.sliderHandleGap)
        height: slider.trackHeight
        radius: height / 2
        color: slider.fillColor
    }
    Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        x: handle.x + handle.width + Theme.sliderHandleGap
        width: Math.max(0, slider.width - x)
        height: slider.trackHeight
        radius: height / 2
        color: slider.trackColor
    }
    Rectangle {
        id: handle
        anchors.verticalCenter: parent.verticalCenter
        x: (slider.width - width) * slider.ratio
        width: area.pressed ? Theme.sliderHandleWidthPressed : Theme.sliderHandleWidth
        height: slider.handleHeight
        radius: width / 2
        color: slider.fillColor
    }
    MouseArea {
        id: area
        anchors.fill: parent
        onPressed: mouse => {
            slider.forceActiveFocus(Qt.MouseFocusReason);
            slider.isDragging = true;
            slider.commit(slider.minimum + mouse.x / width * (slider.maximum - slider.minimum));
        }
        onPositionChanged: mouse => pressed && slider.commit(slider.minimum + mouse.x / width * (slider.maximum - slider.minimum))
        onReleased: {
            slider.sliderDragFinished(slider.value);
            slider.isDragging = false;
        }
        onCanceled: slider.isDragging = false
        onWheel: wheel => {
            wheel.accepted = slider.wheelEnabled;
            if (wheel.accepted)
                slider.commit(slider.value + (wheel.angleDelta.y > 0 ? slider.wheelStep : -slider.wheelStep));
        }
    }
}
