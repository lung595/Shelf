import QtQuick
import QtQuick.Templates as T
import QtTest
import qs.Common
import qs.DCommon.Widgets
import "ui"

// DMS's buttons take the keyboard on a click (StrongFocus). A button of the face clicked while
// the search had the keys still clicks, then gives them back, so a real Space widens the preview
// instead of pressing the button again. Clicked from a field of the face (the editor's text or
// find bar) it gives them back to that field; clicked while another button holds them, to the
// search. Outside the face, a button keeps them; a click that hands them on keeps its choice.
// DMS's slider takes them on a press (forceActiveFocus): it keeps them while dragged, then
// gives them back too.
// Real mouse and key events (TestEvent). Run with tests/qml/run.sh.
Item {
    id: h
    width: 650
    height: 550

    ShelfDaemon {
        id: daemon
    }
    ShelfFace {
        id: face
        anchors.fill: parent
        daemon: daemon
    }
    TestEvent {
        id: ev
    }
    Tally {
        id: tally
    }

    // As DMS's StyledButton: a T.CheckBox-like button, StrongFocus, Enter clicks it
    Component {
        id: buttonC
        T.Button {
            property int clicks: 0
            property Item handsTo: null
            width: 20
            height: 20
            z: 1000
            focusPolicy: Qt.StrongFocus
            onClicked: {
                clicks++;
                handsTo?.forceActiveFocus();
            }
        }
    }
    Component {
        id: sliderC
        DSlider {
            width: 100
            z: 1000
        }
    }
    Component {
        id: fieldC
        // A bare TextInput: the test needs a plain focusable field, not DTextField's box and its own focus handling
        TextInput {
            width: 40
            height: 20
        }
    }
    property var inside: null
    property var other: null
    property var next: null
    property var outside: null
    property var slider: null
    property var field: null
    // The search, or what inside it has the keys (DMS's DTextField gives them to its inner input)
    function searchHas() {
        for (let p = h.Window.activeFocusItem; p; p = p.parent)
            if (p === face.search)
                return true;
        return false;
    }

    readonly property var steps: [() => {
            h.inside = buttonC.createObject(face, {
                "x": 300,
                "y": 300
            });
            h.field = fieldC.createObject(face, {
                "x": 10,
                "y": 500
            });
            h.other = buttonC.createObject(face, {
                "x": 340,
                "y": 300,
                "handsTo": h.field
            });
            h.next = buttonC.createObject(face, {
                "x": 380,
                "y": 300
            });
            h.outside = buttonC.createObject(h, {
                "x": 620,
                "y": 520
            });
            face.focusFace();
        }, () => {
            tally.check("rows to preview, the search has the keys", [face.found > 0, h.searchHas()], [true, true]);
            ev.keyClick(Qt.Key_Space, Qt.NoModifier, 0);
        }, () => {
            tally.check("Space with nothing clicked widens the preview", face.previewing, true);
            ev.keyClick(Qt.Key_Space, Qt.NoModifier, 0);
        }, () => {
            tally.check("and narrows it", face.previewing, false);
            ev.mousePress(h.inside, 5, 5, Qt.LeftButton, Qt.NoModifier, 0);
        }, () => {
            tally.check("a pressed button keeps the keys until let go", [h.inside.pressed, h.inside.activeFocus], [true, true]);
            ev.mouseRelease(h.inside, 5, 5, Qt.LeftButton, Qt.NoModifier, 0);
        }, () => {
            tally.check("the click went through, the keys are back in the search", [h.inside.clicks, h.inside.activeFocus, h.searchHas()], [1, false, true]);
            ev.keyClick(Qt.Key_Space, Qt.NoModifier, 0);
        }, () => {
            tally.check("Space after the click widens the preview, the button stays", [face.previewing, h.inside.clicks], [true, 1]);
            ev.keyClick(Qt.Key_Space, Qt.NoModifier, 0);
        }, () => {
            tally.check("Space again narrows it", face.previewing, false);
            ev.mouseClick(h.other, 5, 5, Qt.LeftButton, Qt.NoModifier, 0);
        }, () => {
            tally.check("a click that hands the keys on keeps its choice", [h.other.clicks, h.field.activeFocus], [1, true]);
            ev.mouseClick(h.inside, 5, 5, Qt.LeftButton, Qt.NoModifier, 0);
        }, () => {
            tally.check("clicked from a field, the keys go back to the field", [h.inside.clicks, h.inside.activeFocus, h.field.activeFocus], [2, false, true]);
            // A button that holds the keys (one a click left them on), then another button
            h.inside.forceActiveFocus();
            ev.mouseClick(h.next, 5, 5, Qt.LeftButton, Qt.NoModifier, 0);
        }, () => {
            tally.check("clicked from a button, the keys go back to the search", [h.next.clicks, h.next.activeFocus, h.searchHas()], [1, false, true]);
            ev.keyClick(Qt.Key_Space, Qt.NoModifier, 0);
        }, () => {
            tally.check("Space then widens, the button stays", [face.previewing, h.next.clicks, h.inside.clicks], [true, 1, 2]);
            ev.keyClick(Qt.Key_Space, Qt.NoModifier, 0);
            face.focusFace();
            ev.mouseClick(h.outside, 5, 5, Qt.LeftButton, Qt.NoModifier, 0);
        }, () => {
            tally.check("a button outside the face keeps them", [h.outside.clicks, h.outside.activeFocus], [1, true]);
            h.slider = sliderC.createObject(face, {
                "x": 300,
                "y": 340
            });
            face.focusFace();
        }, () => {
            ev.mousePress(h.slider, 50, 5, Qt.LeftButton, Qt.NoModifier, 0);
        }, () => {
            tally.check("a dragged slider keeps the keys", [h.slider.isDragging, h.slider.activeFocus], [true, true]);
            ev.mouseRelease(h.slider, 60, 5, Qt.LeftButton, Qt.NoModifier, 0);
        }, () => {
            tally.check("let go, the keys are back in the search", [h.slider.activeFocus, h.searchHas()], [false, true]);
        }]

    Timer {
        property int step: 0
        interval: 300
        running: true
        repeat: true
        onTriggered: step < h.steps.length ? h.steps[step++]() : (stop(), tally.finish())
    }
}
