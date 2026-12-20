import QtQuick
import qs.Common
import "ui" as Ui

// ui/EdgeFade.qml: the overlay lies in the view it fades, a view that fits or a backend without
// shaders keeps its own drawing (never a blank list), and each edge comes in with the distance
// scrolled past it. Run with tests/qml/run.sh.
Item {
    id: h

    width: 300
    height: 400

    Tally {
        id: tally
    }

    Ui.EdgeFade {
        id: edges

        target: view
        length: 40
    }

    // Moved as the face's body glides: the view itself signals nothing
    Item {
        id: mover

        // A plain ListView: DListView brings an edge fade of its own, over the one under test
        ListView {
            id: view

            width: 200
            height: 200
            model: 3
            delegate: Item {
                width: 200
                height: 50
            }
        }
    }

    Timer {
        id: later

        interval: 300
        onTriggered: {
            tally.check("an ancestor moved: the next frame finds the view where it is", edges.seen.y, 7);
            tally.finish();
        }
    }

    Component.onCompleted: {
        try {
            const source = Array.from(edges.children).find(c => c.objectName === "edgeFadeSource");
            // The offscreen tests draw without shaders unless the run asks for the GPU
            const shaders = GraphicsInfo.api !== GraphicsInfo.Software;
            tally.check("the overlay is a child of the view and covers it, the view takes no layer", [edges.parent === view, edges.width, edges.height, view.layer.enabled], [true, 200, 200, false]);
            tally.check("it draws the content's picture, not the view's", source.sourceItem === view.contentItem, true);
            tally.check("a view that fits: no overlay, its content is not hidden", [edges.needed, edges.visible, source.hideSource], [false, false, false]);
            view.model = 20;
            tally.check("a view that scrolls: the overlay shows, the content is hidden only where shaders run", [edges.needed, edges.visible, source.hideSource], [true, true, shaders]);
            tally.check("at its start the top edge is crisp, the bottom one full", [edges.above, edges.below], [0, 1]);
            view.contentY = 20;
            tally.check("an edge comes in with the distance scrolled past it", [edges.above, edges.below], [0.5, 1]);
            view.contentY = 800;
            tally.check("at its end the bottom edge is crisp", [edges.above, edges.below], [1, 0]);
            edges.blurred = false;
            tally.check("blurred off: the edges only fade", edges.sigma, 0);
            SettingsData.scrollShadowsEnabled = false;
            tally.check("DMS's scroll shadows off: no overlay, the content drawn as it is", [edges.visible, source.hideSource], [false, false]);
            SettingsData.scrollShadowsEnabled = true;
            mover.y = 7;
            later.start();
        } catch (e) {
            tally.check("no exception", String(e), "");
            tally.finish();
        }
    }
}
