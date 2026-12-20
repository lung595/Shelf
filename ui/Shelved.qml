import QtQuick
import Quickshell.Widgets
import qs.Common
import qs.DCommon.Widgets
import "../core/Arc.js" as Arc
import "Curves.js" as Curves

// The confirmation that files went on the shelf from a place or a folder's columns (Ctrl+S, the
// menu's Keep): ShelfFace.shelved(from, look, count, tint) plays it here. The Shelf tab is away
// then (the breadcrumb has its place, or the wide preview folded the header), so its pill comes
// back for a moment where the face says (ShelfFace.shelfSpot); the icon that left its row flies
// to it on an arc (core/Arc.js), the pill takes it with one soft bounce and wears "+1", or how
// many went; then it goes as it came. Kept again meanwhile, the pill stays and the count adds up.
// Only transforms and opacity move, and nothing here takes a click. With motion off nothing
// flies: the pill and its count fade in and out.
Item {
    id: fx

    required property var face
    // The icon that flies: where it left (its middle, in the face) and how large it was there
    property point from
    property real size: Theme.buttonHeightS
    // A picture's url, else a Material icon's name, in the colour its row drew it
    property string look: ""
    property color tint: Theme.primary
    readonly property bool picture: look.includes("/")
    // The pill's middle
    property point to
    // On the way, 0 to 1
    property real t: 0
    readonly property point now: {
        const p = Arc.at(fx.from, fx.to, fx.t);
        return Qt.point(p.x, p.y);
    }
    // It ends as small as the pill's own icon
    readonly property var worn: Arc.look(fx.t, glyph.size / fx.size)
    // How many the pill says went, and those on their way to it
    property int count: 0
    property int coming: 0
    readonly property bool showing: pill.opacity > 0

    // from: the rect the icon leaves, in the face; an empty one (a row not on view): nothing flies
    function play(from, look, count, tint) {
        const still = !fx.face.moving;
        const spot = fx.face.shelfSpot(pill.width);
        if (!fx.showing)
            fx.count = 0;
        fx.coming += count;
        pill.x = Math.round(spot.x - pill.width / 2);
        pill.y = Math.round(spot.y - pill.height / 2);
        fx.to = Qt.point(pill.x + glyph.x + content.x + glyph.width / 2, spot.y);
        leave.stop();
        fadeIn.restart();
        if (still || from.width <= 0) {
            drop.y = 0;
            land.duration = 0;
        } else {
            fx.from = Qt.point(from.x + from.width / 2, from.y + from.height / 2);
            fx.size = from.width;
            fx.look = look;
            fx.tint = tint;
            flight.duration = Theme.expressiveDurations.expressiveDefaultSpatial * Arc.pace(fx.from, fx.to);
            // The icon is on the pill a little before its way ends
            land.duration = flight.duration * 0.85;
            flight.restart();
            dropIn.restart();
        }
        landing.restart();
    }

    anchors.fill: parent
    z: 100
    visible: showing || flight.running

    // The Shelf tab as the header draws it when it is the open one, a little smaller: a visitor
    Rectangle {
        id: pill

        objectName: "shelvedPill"
        width: content.implicitWidth + Theme.spacingM * 2
        height: Theme.buttonHeightS - Theme.spacingS
        radius: height / 2
        color: Theme.primary
        opacity: 0
        transform: Translate {
            id: drop

            y: -Theme.spacingS
        }

        Row {
            id: content

            anchors.centerIn: parent
            spacing: Theme.spacingS

            DIcon {
                id: glyph

                anchors.verticalCenter: parent.verticalCenter
                name: "inventory_2"
                size: Theme.iconSizeMedium
                color: Theme.primaryText
            }

            StyledText {
                anchors.verticalCenter: parent.verticalCenter
                text: I18n.trFor("shelf", "Shelf")
                font.pixelSize: Theme.fontSizeMedium
                font.weight: Theme.fontWeightMedium
                color: Theme.primaryText
            }
        }

        // How many went, on the pill's corner: it comes as the icon lands and goes with the pill
        Rectangle {
            id: badge

            objectName: "shelvedCount"
            x: pill.width - width / 2 - Theme.spacingXS
            y: -height / 2 + Theme.spacingXXS
            width: Math.max(height, said.implicitWidth + Theme.spacingS)
            height: Theme.fontSizeSmall + Theme.spacingXS + Theme.spacingXXS
            radius: height / 2
            color: Theme.secondaryContainer
            border.width: 1
            border.color: Theme.withAlpha(Theme.primary, 0.5)
            opacity: 0
            scale: 0.6

            StyledText {
                id: said

                anchors.centerIn: parent
                text: "+" + fx.count
                font.pixelSize: Theme.fontSizeSmall
                font.weight: Theme.fontWeightBold
                color: Theme.primary
            }
        }
    }

    // The row's leading visual, on its way: a picture, or the kind's icon on its tinted tile
    ClippingRectangle {
        id: flyer

        objectName: "shelvedFlyer"
        x: -width / 2
        y: -height / 2
        width: fx.size
        height: width
        radius: Math.min(Theme.cornerRadiusM, width * 0.3)
        // Over the rows and the header on its way: the tint on a ground of its own
        color: Qt.tint(Theme.surfaceContainerHigh, Theme.withAlpha(fx.tint, 0.2))
        visible: flight.running
        opacity: fx.worn.opacity
        transform: [
            Scale {
                origin.x: flyer.width / 2
                origin.y: flyer.height / 2
                xScale: fx.worn.scale
                yScale: xScale
            },
            Translate {
                x: fx.now.x
                y: fx.now.y
            }
        ]

        Image {
            anchors.fill: parent
            visible: fx.picture
            source: fx.picture ? fx.look : ""
            sourceSize: Qt.size(80, 80)
            fillMode: Image.PreserveAspectCrop
        }

        DIcon {
            anchors.centerIn: parent
            visible: !fx.picture
            name: fx.picture ? "" : fx.look
            filled: fx.look === "folder"
            size: Math.round(flyer.width * 0.5)
            color: fx.tint
        }
    }

    NumberAnimation {
        id: flight

        target: fx
        property: "t"
        from: 0
        to: 1
        // From one place on view to another: M3E's emphasized curve for a long trip across the face
        easing.type: Easing.BezierSpline
        easing.bezierCurve: Curves.emphasized
    }

    Motion.Effect {
        id: fadeIn

        target: pill
        property: "opacity"
        to: 1
    }

    Motion.Spatial {
        id: dropIn

        target: drop
        property: "y"
        to: 0
    }

    // The icon lands: the count is told, and the pill takes the hit, quickly up, softly back
    SequentialAnimation {
        id: landing

        PauseAnimation {
            id: land
        }
        ScriptAction {
            script: {
                fx.count += fx.coming;
                fx.coming = 0;
                badge.scale = fx.face.moving ? 0.6 : 1;
                leave.restart();
            }
        }
        ParallelAnimation {
            Motion.Effect {
                target: badge
                property: "opacity"
                to: 1
            }
            Motion.Spatial {
                target: badge
                property: "scale"
                to: 1
            }
            SequentialAnimation {
                Motion.Effect {
                    target: pill
                    property: "scale"
                    to: fx.face.moving ? 1.1 : 1
                    duration: Theme.expressiveDurations.expressiveFastEffects
                }
                Motion.Spatial {
                    target: pill
                    property: "scale"
                    to: 1
                }
            }
        }
    }

    // Read, then gone the way it came
    SequentialAnimation {
        id: leave

        // Reading time, not motion: it stays as long whatever DMS's animation speed
        PauseAnimation {
            duration: 1100
        }
        ParallelAnimation {
            Motion.Effect {
                target: pill
                property: "opacity"
                to: 0
                duration: Theme.expressiveDurations.expressiveSlowEffects
            }
            Motion.Effect {
                target: drop
                property: "y"
                to: fx.face.moving ? -Theme.spacingS : 0
                duration: Theme.expressiveDurations.expressiveSlowEffects
            }
        }
        ScriptAction {
            script: badge.opacity = 0
        }
    }
}
