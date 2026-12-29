pragma Singleton
import QtQuick

QtObject {
    property bool dark: true
    readonly property color canvas: dark ? "#090e19" : "#e4ecf7"
    readonly property color canvasEnd: dark ? "#171629" : "#cdd9ed"
    readonly property color glassTop: dark ? "#b52b3448" : "#eafaffff"
    readonly property color glassBottom: dark ? "#c0131b2b" : "#dce4effc"
    readonly property color line: dark ? "#35dceaff" : "#a5ffffff"
    readonly property color text: dark ? "#f2f6ff" : "#17243a"
    readonly property color muted: dark ? "#a5b1c8" : "#526279"
    readonly property color surface: dark ? "#191f30" : "#eef3fa"
    readonly property color hover: dark ? "#386e8aa9" : "#b9d1eb"
    readonly property color pressed: dark ? "#4c8caecb" : "#a3c4e7"
    readonly property color accent: dark ? "#a7d8ff" : "#235aab"
    readonly property color accentEnd: dark ? "#779cf2" : "#3e77cf"
    readonly property color accentText: dark ? "#101b32" : "#ffffff"
    readonly property color success: dark ? "#8de1c2" : "#177757"
    readonly property color warning: dark ? "#f5c780" : "#986419"
    readonly property color danger: dark ? "#ff9cad" : "#ad304b"
    readonly property int padding: 16
    readonly property int gap: 10
    readonly property int radius: 16
    readonly property int controlRadius: 9
    readonly property int controlHeight: 34
    readonly property int textSize: 13
    readonly property int smallText: 11
    readonly property int motion: 120
}
