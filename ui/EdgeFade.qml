import QtQuick
import qs.Common

// The soft edges of what scrolls, as Apple's progressive blur: what nears an edge blurs more and
// more, then melts into whatever is behind it. Drawn from the content's own picture, never a
// painted colour: the panel is tinted glass, and a strip in a guessed surface colour (DMS's
// fadeEdges) shows as a grey slab over it. Each edge comes in with the distance scrolled past
// it, as Material's fading edge does, so a list at its top has a sharp top. Declared beside the
// view: it lays itself over it, under its scrollbar, and the view takes no layer.
// Shelf's own: DMS 2.2's DEdgeFade fades the top edge only. It follows DMS's scroll shadows setting
// (the .qsb is built with: qsb --glsl "100 es,120,150" --hlsl 50 --msl 12 -o edge_blur.frag.qsb edge_blur.frag)
Item {
    id: edges

    required property Flickable target
    property real length: Theme.spacingXL
    // A list of short rows turns this off: a row half blurred reads as a fault of the drawing,
    // not as a hint that more scrolls. Its edges then only fade
    property bool blurred: true
    readonly property real above: Math.min(1, Math.max(0, (target.contentY - target.originY) / length))
    readonly property real below: Math.min(1, Math.max(0, (target.originY + target.contentHeight - target.height - target.contentY) / length))
    // Only a view with something to scroll is drawn through the shader: one that fits stays as it
    // is, and so does every view when the user turned DMS's scroll shadows off
    readonly property bool needed: SettingsData.scrollShadowsEnabled && target.contentHeight > target.height + 1

    readonly property real pixelRatio: Window.window?.devicePixelRatio ?? Screen.devicePixelRatio
    // Where the view sat in the window at the last frame (the Connections below)
    property point seen
    // Where the view starts within a device pixel: the texture is filled on the window's grid.
    // An ancestor moving the view signals nothing, so this is read again on scroll, move, resize
    // and when a frame finds the view elsewhere
    readonly property point phase: {
        void [target.contentY, target.x, target.y, target.width, target.height, seen];
        const at = target.mapToItem(null, 0, 0);
        return Qt.point(within(at.x), within(at.y));
    }
    readonly property size texels: Qt.size(Math.max(1, Math.ceil(phase.x + target.width * pixelRatio - 0.01)), Math.max(1, Math.ceil(phase.y + target.height * pixelRatio - 0.01)))
    // OpenGL textures are filled upside down, which flips how an edge through pixel centres rounds
    readonly property real tie: GraphicsInfo.api === GraphicsInfo.OpenGL ? 0.01 / pixelRatio : 0
    readonly property real sigma: blurred ? length * pixelRatio * 0.2 : 0
    readonly property real side: Math.floor(phase.x)
    readonly property real head: Math.floor(phase.y)
    readonly property real foot: Math.ceil(phase.y + target.height * pixelRatio - 0.01)
    // A view too short for two bands gets none
    readonly property vector2d strength: foot - head < 2 ? Qt.vector2d(0, 0) : Qt.vector2d(above, below)
    readonly property real rows: Math.max(1, Math.min(Math.round(length * pixelRatio), Math.floor((foot - head) / 2)))
    readonly property vector4d band: Qt.vector4d(side, head, foot - rows, rows)

    function within(position) {
        const pixels = Math.round(position * pixelRatio * 64) / 64;
        return pixels - Math.floor(pixels);
    }

    parent: target
    anchors.fill: parent
    visible: needed

    // An ancestor gliding (the face's body as the places fold, a column sliding) left `phase` stale:
    // the list drawn off the pixel grid lost its thin lines at 150 %. Frames the window draws anyway
    // look where the view is, and write it only when it moved, so a still window stays still
    Connections {
        target: edges.Window.window
        enabled: edges.needed

        function onAfterAnimating() {
            const now = edges.target.mapToItem(null, 0, 0);
            if (now.x !== edges.seen.x || now.y !== edges.seen.y)
                edges.seen = now;
        }
    }

    ShaderEffectSource {
        id: content

        objectName: "edgeFadeSource"
        sourceItem: edges.target.contentItem
        sourceRect: Qt.rect(edges.target.contentX + picture.x, edges.target.contentY + picture.y - edges.tie, picture.width, picture.height)
        textureSize: edges.texels
        // Without a working shader (the Software backend, a load error) the content stays as it is
        hideSource: edges.needed && GraphicsInfo.api !== GraphicsInfo.Software && picture.status !== ShaderEffect.Error
        visible: false
    }

    // Both bands blurred down their columns; the picture blurs them along their rows
    ShaderEffect {
        id: bands

        readonly property ShaderEffectSource source: content
        readonly property ShaderEffectSource soft: content
        readonly property real columns: 1
        readonly property real sigma: edges.sigma
        readonly property size texels: edges.texels
        readonly property vector2d strength: edges.strength
        readonly property vector4d band: edges.band

        width: picture.width - 2 * edges.side / edges.pixelRatio
        height: 2 * edges.rows / edges.pixelRatio
        visible: false
        // On from the start: turned on later, with the view's rows arriving, its texture stayed
        // empty and both edges blank. Unseen while the view fits, it draws nothing then
        layer.enabled: true
        layer.smooth: true
        layer.textureSize: Qt.size(edges.texels.width - 2 * edges.side, 2 * edges.rows)
        fragmentShader: picture.fragmentShader
    }

    ShaderEffect {
        id: picture

        readonly property ShaderEffectSource source: content
        readonly property ShaderEffect soft: bands
        readonly property real columns: 0
        readonly property real sigma: edges.sigma
        readonly property size texels: edges.texels
        readonly property vector2d strength: edges.strength
        readonly property vector4d band: edges.band

        x: -edges.phase.x / edges.pixelRatio
        y: -edges.phase.y / edges.pixelRatio
        width: edges.texels.width / edges.pixelRatio
        height: edges.texels.height / edges.pixelRatio
        fragmentShader: Qt.resolvedUrl("shaders/edge_blur.frag.qsb")
    }
}
