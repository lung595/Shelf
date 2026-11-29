.pragma library

// Where the face shows: in the Island, or in the shelf's own window (window/ShelfWindow.qml)
// when the Island cannot host it. Kept out of the daemon so gjs tests cover the rule.

// The sheet DMS opens for its clipboardSize setting, [width, height]: the Island's and the
// stock modal's (Modals/Clipboard/ClipboardConstants.qml), so the window matches them
function sheet(size) {
    return {
        "micro": [500, 480],
        "medium": [720, 720],
        "large": [860, 860]
    }[size] ?? [650, 550];
}

// True for the window: asked for in the Advanced settings (or already showing), no Island
// passed the probe, or DMS would not route the request to one. route() asks DMS, which opens
// the Island when it says yes, so it runs only when the Island is still allowed.
function useWindow(forced, islands, route) {
    return forced || islands === 0 || !route();
}
