import QtQuick

// The grab IPC hook writes only into Shelf's cache folder: a bare .png name is saved there and its
// path answered; a path, a hidden name or another extension is refused and nothing is saved.
// The saved name starts with "grab-", so it can never be a shelf row's cache copy.
// A fake face records what grabToImage would have saved. Run with tests/qml/run.sh.
Item {
    id: h

    function find(node, test) {
        if (test(node))
            return node;
        for (const kid of Array.from(node.children ?? []).concat(Array.from(node.data ?? []))) {
            const hit = kid !== node && find(kid, test);
            if (hit)
                return hit;
        }
        return null;
    }

    // Stands in for the face: grabToImage hands back a result whose saveToFile is recorded
    QtObject {
        id: face

        property var saved: []

        function grabToImage(callback) {
            callback({
                "saveToFile": path => saved.push(path)
            });
            return true;
        }
    }

    ShelfDaemon {
        id: daemon

        mock: true
    }
    Tally {
        id: tally
    }

    Component.onCompleted: {
        try {
            const ipc = h.find(daemon, o => o.target === "shelf" && typeof o.queue === "function");
            daemon.face = face;
            const cache = daemon.store.cacheRoot;
            tally.check("a path outside the cache is refused", ["/home/u/.ssh/authorized_keys", "../x.png", "a/b.png", ".png", "notes.txt", ""].map(p => ipc.grab(p)), new Array(6).fill("SHELF_USAGE: grab NAME.png"));
            tally.check("... and nothing was saved", face.saved, []);
            tally.check("a bare name is saved in the cache, its path answered", ipc.grab("shot-1.png"), cache + "/grab-shot-1.png");
            tally.check("... there and nowhere else", face.saved, [cache + "/grab-shot-1.png"]);
            // A shelved picture's cache copy is named <id>-<name>, ids start with "i": a grab never replaces it
            tally.check("a name like a shelf copy's does not overwrite it", ipc.grab("i1-photo.png"), cache + "/grab-i1-photo.png");
            daemon.mock = false;
            tally.check("still mock mode only", ipc.grab("shot.png"), "SHELF_MOCK_ONLY");
        } catch (e) {
            tally.check("no exception", String(e), "");
        }
        tally.finish();
    }
}
