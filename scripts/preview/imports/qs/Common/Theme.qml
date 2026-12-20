pragma Singleton
import QtQuick

// Preview stand-in for the DMS theme: only the tokens shelf reads, with DMS's
// default sizes. "light" among the arguments switches to the light palette;
// "still" turns motion off (SettingsData.motionDuration -1), as DMS's "Off" does, so every
// Behavior jumps and the looping motions stop. Not loaded by the plugin.
// Adapted from smartTimer/scripts/preview/imports/qs/Common/Theme.qml (same author).
QtObject {
    id: root

    readonly property bool light: Qt.application.arguments.indexOf("light") >= 0
    property bool isLightMode: light
    // A made-up picture (mock/wallpaper.png, a gradient made with ffmpeg): previews never show the
    // user's own, and the seed's first row still has a true picture to show
    property string wallpaperPath: decodeURIComponent(Qt.resolvedUrl("../../../mock/wallpaper.png").toString().replace(/^file:\/\//, ""))

    property color primary: light ? "#6750A4" : "#D0BCFF"
    property color primaryText: light ? "#FFFFFF" : "#381E72"
    property color secondary: light ? "#625B71" : "#CCC2DC"
    property color tertiary: light ? "#7D5260" : "#EFB8C8"
    property color error: light ? "#B3261E" : "#F2B8B5"
    // The "on…" colours get their value in Component.onCompleted: given where they are declared,
    // a property of that name is read as a signal handler and stays black (DMS sets its own
    // through Bindings)
    property color onError
    property color errorContainer: light ? "#F9DEDC" : "#8C1D18"
    property color onErrorContainer
    property color secondaryContainer: light ? "#E8DEF8" : "#4A4458"
    property color primaryContainer: light ? "#EADDFF" : "#4F378B"
    property color onSecondaryContainer
    property color warning: light ? "#8A5100" : "#FFB95C"
    property color success: "#4CAF50"
    property color surface: light ? "#FEF7FF" : "#141218"
    property color surfaceContainer: light ? "#F3EDF7" : "#211F26"
    property color surfaceContainerHigh: light ? "#ECE6F0" : "#2B2930"
    property color surfaceContainerHighest: light ? "#E6E0E9" : "#36343B"
    property color outline: light ? "#79747E" : "#938F99"
    property color surfaceText: light ? "#1D1B20" : "#E6E0E9"
    property color surfaceVariantText: light ? "#49454F" : "#CAC4D0"
    // The tooltip's: DMS wears the inverse surface and the ink that reads on it
    property color inverseSurface: light ? "#313033" : "#E6E1E5"
    property color inverseOnSurface: light ? "#F4EFF4" : "#313033"
    readonly property color tooltipSurface: inverseSurface
    readonly property color tooltipText: inverseOnSurface
    // The context menu's: its selected row, its lines, a destructive row's states
    property color tertiaryContainer: light ? "#FFD8E4" : "#633B48"
    property color onTertiaryContainer
    // DMS's categorical accents (DCommon/Common/Accents.js derives them from primary): per slot,
    // a container fill and the glyph that reads on it. Fixed stand-ins here
    readonly property var accents: ({
            "red": slot(isLightMode ? "#FFDAD5" : "#FFB4A9", isLightMode ? "#8C1D18" : "#5F1410"),
            "orange": slot(isLightMode ? "#FFDCC2" : "#FFB77C", isLightMode ? "#7A3E00" : "#4F2500"),
            "yellow": slot(isLightMode ? "#F5E28A" : "#E3C76A", isLightMode ? "#5C4A00" : "#3A2F00"),
            "green": slot(isLightMode ? "#C8EDB0" : "#A8D891", isLightMode ? "#245A12" : "#163A08"),
            "teal": slot(isLightMode ? "#B5EEE4" : "#86D5C8", isLightMode ? "#005047" : "#00332D"),
            "blue": slot(isLightMode ? "#D6E3FF" : "#AAC7FF", isLightMode ? "#1D4785" : "#0A305F"),
            "purple": slot(isLightMode ? "#EBDCFF" : "#D3BBFF", isLightMode ? "#5A3A8E" : "#3B1E6B"),
            "pink": slot(isLightMode ? "#FFD9E2" : "#FFB1C6", isLightMode ? "#82294A" : "#5C1130")
        })
    // What dims a picture under something drawn over it
    readonly property color scrimColor: "#000000"
    // The plain black and white DMS falls back to for ink that must read on any colour
    readonly property color contrastDark: "#000000"
    readonly property color contrastLight: "#ffffff"
    readonly property color outlineHeavy: withAlpha(outline, 0.2)
    readonly property color errorHover: withAlpha(error, 0.12)
    readonly property color errorSelected: withAlpha(error, 0.3)
    readonly property real stateLayerHover: 0.08
    readonly property real stateLayerPressed: 0.1
    readonly property real stateLayerFocus: 0.1
    // DMS's selection colour with a themed secondary container: that container and its ink
    readonly property color selectedContainer: secondaryContainer
    property color onSelectedContainer
    // DMS's keyboard focus ring, at its default settings
    readonly property real focusRingWidth: 2
    readonly property real focusRingOffset: 3
    readonly property color focusRingColor: primary
    // DMS's slider sizes (M3E XS)
    readonly property real sliderTrackHeight: 16
    readonly property real sliderHandleWidth: 4
    readonly property real sliderHandleWidthPressed: 2
    readonly property real sliderHandleHeight: 28
    readonly property real sliderHandleGap: 6
    readonly property real outlineWidth: 1
    readonly property real outlineWidthFocused: 2
    readonly property real dividerWidth: 1
    readonly property real menuItemHeight: 40
    readonly property real fieldDefaultWidth: 200
    // DMS's disabled look: a control's ink at 38 %, its container at 10 %. From surfaceText: a
    // property named onSurface reads as a signal handler here and stayed black
    readonly property color onSurface_10: withAlpha(surfaceText, 0.1)
    readonly property color onSurface_38: withAlpha(surfaceText, 0.38)

    property real fontSizeXSmall: 10
    property real fontSizeSmall: 12
    property real fontSizeMedium: 14
    property real fontSizeLarge: 16
    property real fontSizeXLarge: 20
    property real fontSizeXXLarge: 28
    property real fontSizeDisplay: 36
    property real iconSize: 24
    property real iconSizeSmall: 16
    property real iconSizeLarge: 32
    readonly property real iconSizeMedium: 20
    property real spacingXXS: 2
    property real spacingXS: 4
    property real spacingS: 8
    property real spacingM: 12
    property real spacingL: 16
    property real spacingXL: 24
    property real cornerRadiusXS: 4
    property real cornerRadiusS: 8
    property real cornerRadiusM: 12
    property real cornerRadiusL: 16
    property real cornerRadiusXLIncreased: 32
    property real cornerRadiusFull: 9999
    readonly property real cornerRadius: cornerRadiusM
    // DMS's shadow under what floats (qs.Common ElevationShadow)
    readonly property bool elevationEnabled: true
    readonly property var elevationLevel2: ({
            "blurPx": 8,
            "offsetX": 0,
            "offsetY": 4,
            "spreadPx": 0,
            "alpha": 0.25
        })
    readonly property var elevationLevel3: ({
            "blurPx": 12,
            "offsetX": 0,
            "offsetY": 6,
            "spreadPx": 0,
            "alpha": 0.3
        })
    property string fontFamily: Qt.application.font.family
    // DMS's weights: the user's normal one, and Medium and Bold shifted with it (defaults here)
    readonly property int fontWeight: Font.Normal
    readonly property int fontWeightMedium: Font.Medium
    readonly property int fontWeightBold: Font.Bold
    readonly property real buttonHeightXXS: 28
    property real buttonHeightXS: 32
    property real buttonHeightS: 40
    property real buttonHeightM: 56
    property real listItemHeight: 56
    readonly property real groupedListGap: spacingXXS

    // DMS 2.2's motion tokens (Common/Theme.qml): SettingsData.motionDuration picks the speed,
    // -1 is "off"; with reduce motion on as well, reduceMotion is true
    readonly property var motionDurationScales: [0.5, 0.75, 1, 1.5, 2]
    readonly property bool motionOff: SettingsData.motionDuration < 0
    readonly property bool reduceMotion: motionOff || SettingsData.reduceMotion
    readonly property real motionScale: motionOff ? 0 : motionDurationScales[SettingsData.motionDuration] ?? 1
    readonly property real springScale: motionOff ? 1 : motionScale

    function motionMs(specMs) {
        return Math.round(specMs * motionScale);
    }

    readonly property int shorterDuration: motionMs(100)
    readonly property int shortDuration: motionMs(150)
    readonly property int mediumDuration: motionMs(300)
    readonly property int longDuration: motionMs(500)
    readonly property int extraLongDuration: motionMs(1000)
    readonly property int standardEasing: Easing.OutCubic
    readonly property int emphasizedEasing: Easing.OutQuart
    readonly property var expressiveDurations: ({
            "expressiveFastSpatial": motionMs(350),
            "expressiveDefaultSpatial": motionMs(500),
            "expressiveSlowSpatial": motionMs(650),
            "expressiveFastEffects": motionMs(150),
            "expressiveEffects": motionMs(200),
            "expressiveSlowEffects": motionMs(300)
        })
    readonly property var expressiveCurves: ({
            "expressiveFastSpatial": [0.42, 1.67, 0.21, 0.9, 1, 1],
            "expressiveDefaultSpatial": [0.38, 1.21, 0.22, 1, 1, 1],
            "expressiveSlowSpatial": [0.39, 1.29, 0.35, 0.98, 1, 1],
            "expressiveFastEffects": [0.31, 0.94, 0.34, 1, 1, 1],
            "expressiveEffects": [0.34, 0.8, 0.34, 1, 1, 1],
            "expressiveSlowEffects": [0.34, 0.88, 0.34, 1, 1, 1]
        })

    // DMS's springs ([stiffness, damping], unit mass), scaled by the speed as Theme.qml does;
    // the bounce setting is left at its default
    readonly property var springSpecs: ({
            "fastSpatial": [800, 2 * 0.6 * Math.sqrt(800)],
            "defaultSpatial": [380, 2 * 0.8 * Math.sqrt(380)],
            "slowSpatial": [200, 2 * 0.8 * Math.sqrt(200)],
            "standardDefaultSpatial": [700, 2 * 0.9 * Math.sqrt(700)],
            "fastEffects": [3800, 2 * Math.sqrt(3800)],
            "defaultEffects": [1600, 2 * Math.sqrt(1600)],
            "slowEffects": [800, 2 * Math.sqrt(800)]
        })

    function springPreset(name) {
        const spec = springSpecs[name];
        return {
            "stiffness": spec[0] / (springScale * springScale),
            "damping": spec[1] / springScale,
            "mass": 1
        };
    }

    // DMS's radius strength at its default
    readonly property real shapeScale: 1

    function slot(container, onContainer) {
        return {
            "container": Qt.color(container),
            "onContainer": Qt.color(onContainer)
        };
    }

    function accent(name) {
        return accents[name] ?? null;
    }

    function withAlpha(c, a) {
        return Qt.rgba(c.r, c.g, c.b, a);
    }

    // DMS's mix of two colours, alpha included: r of the way from c1 to c2
    function blend(c1, c2, r) {
        return Qt.rgba(c1.r * (1 - r) + c2.r * r, c1.g * (1 - r) + c2.g * r, c1.b * (1 - r) + c2.b * r, c1.a * (1 - r) + c2.a * r);
    }

    // DMS's brightness test (Theme.qml): a weighted sum of the channels against a threshold
    function luminance(c) {
        if (!c || c.r === undefined)
            return 0;
        return 0.299 * c.r + 0.587 * c.g + 0.114 * c.b;
    }

    function isLightColor(c, threshold = 0.5) {
        return luminance(c) > threshold;
    }

    // A button's corner as DMS's (DCommon/Common/Shape.js) with its default shape settings:
    // round at rest, a smaller corner under a press
    function buttonRadius(width, height, sizeHeight, pressed, round) {
        if (pressed)
            return sizeHeight <= 40 ? cornerRadiusS : sizeHeight <= 56 ? cornerRadiusM : cornerRadiusL;
        return round ? Math.min(width, height) / 2 : sizeHeight <= 40 ? cornerRadiusM : sizeHeight <= 56 ? cornerRadiusL : cornerRadiusL * 1.5;
    }

    // The bar's height for its inner padding, at DMS's default bar size
    function barThickness(innerPadding, dpr) {
        return 32 + innerPadding;
    }

    Component.onCompleted: {
        onError = light ? "#FFFFFF" : "#601410";
        onErrorContainer = light ? "#410E0B" : "#F9DEDC";
        onSecondaryContainer = light ? "#1D192B" : "#E8DEF8";
        onSelectedContainer = onSecondaryContainer;
        onTertiaryContainer = light ? "#31111D" : "#FFD8E4";
    }
}
