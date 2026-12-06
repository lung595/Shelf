import QtQuick
import QtQuick.Shapes

// An inner corner of the face's surface, where the row's tab meets the pane: a square `size` wide
// less the quarter circle centred on its far corner. `under`: the corner under the tab. Traced once
// at its `full` size and only scaled down to `size` (near the surface's top or foot), so the motion
// never traces it again
Item {
    id: fillet

    property real full: 0
    property real size: 0
    property bool under: false
    property color color: "transparent"

    // The tests find it by this name
    objectName: "fillet"
    width: size
    height: size

    Shape {
        width: fillet.full
        height: fillet.full
        // Under half a pixel the corner is square
        visible: fillet.size >= 0.5 && fillet.full > 0
        scale: fillet.full > 0 ? fillet.size / fillet.full : 0
        transformOrigin: Item.TopLeft
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            fillColor: fillet.color
            strokeColor: "transparent"

            PathSvg {
                path: {
                    const s = fillet.full;
                    return fillet.under ? `M 0 0 L ${s} 0 L ${s} ${s} A ${s} ${s} 0 0 0 0 0 Z` : `M ${s} 0 L ${s} ${s} L 0 ${s} A ${s} ${s} 0 0 0 ${s} 0 Z`;
                }
            }
        }
    }
}
