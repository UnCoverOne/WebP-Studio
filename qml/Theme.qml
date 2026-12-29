pragma Singleton
import QtQuick

QtObject {
    property bool dark: true
    readonly property color canvas: dark ? "#101116" : "#e4ecf7"
    readonly property color canvasEnd: dark ? "#171922" : "#cdd9ed"
    readonly property color glassTop: dark ? "#dd292b35" : "#eafaffff"
    readonly property color glassBottom: dark ? "#e5191b22" : "#dce4effc"
    readonly property color line: dark ? "#35cad0de" : "#a5ffffff"
    readonly property color text: dark ? "#f2f6ff" : "#17243a"
    readonly property color muted: dark ? "#a5b1c8" : "#526279"
    readonly property color surface: dark ? "#20212a" : "#eef3fa"
    readonly property color hover: dark ? "#3e8b97b7" : "#b9d1eb"
    readonly property color pressed: dark ? "#576b7fa8" : "#a3c4e7"
    readonly property color accent: dark ? "#b8caff" : "#235aab"
    readonly property color accentEnd: dark ? "#829ce5" : "#3e77cf"
    readonly property color accentText: dark ? "#1b243b" : "#ffffff"
    readonly property color success: dark ? "#8de1c2" : "#177757"
    readonly property color warning: dark ? "#f5c780" : "#986419"
    readonly property color danger: dark ? "#ff9cad" : "#ad304b"
    readonly property int padding: 12
    readonly property int gap: 10
    readonly property int radius: 12
    readonly property int controlRadius: 7
    readonly property int controlHeight: 32
    readonly property int textSize: 13
    readonly property int smallText: 11
    readonly property int motion: 120
}
