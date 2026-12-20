pragma Singleton
import QtQuick

// Stands in for DMS's AudioService offscreen: only the volume icon Shelf asks it for
QtObject {
    // volume 0..1, as DMS's
    function volumeIcon(volume, muted) {
        if (muted)
            return "volume_off";
        if (volume === 0)
            return "volume_mute";
        return volume <= 0.33 ? "volume_down" : "volume_up";
    }
}
