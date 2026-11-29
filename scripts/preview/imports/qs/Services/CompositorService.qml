pragma Singleton
import QtQuick

// Preview stand-in: every screen at scale 1
QtObject {
    function getScreenScale(screen) {
        return 1;
    }
}
