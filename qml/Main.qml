import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Dialogs
import QtQuick.Window
import WebPStudio
import "components"

ApplicationWindow {
    id: window
    width: 1180; height: 760
    minimumWidth: 620; minimumHeight: 500
    visible: true; title: "WebP Studio"
    flags: Qt.Window | Qt.FramelessWindowHint
    color: Theme.canvas
    property bool inspectorOpen: true
    readonly property bool compact: width < 860
    Binding { target: Theme; property: "dark"; value: converter.dark }
    palette.window: Theme.canvas
    palette.windowText: Theme.text
    palette.text: Theme.text
    palette.buttonText: Theme.text
    palette.base: Theme.surface
    palette.highlight: Theme.accent
    palette.highlightedText: Theme.accentText
    background: Rectangle {
        gradient: Gradient {
            GradientStop { position: 0; color: Theme.canvas }
            GradientStop { position: 1; color: Theme.canvasEnd }
        }
        // Large soft pools of light, painted once by the scene graph.
        Rectangle {
            width: parent.width * .74; height: width; radius: width/2
            x: -width * .34; y: -height * .52; opacity: Theme.dark ? .24 : .13
            gradient: Gradient { GradientStop { position: 0; color: "#6799ea" } GradientStop { position: 1; color: "#006799ea" } }
        }
        Rectangle {
            width: parent.width * .72; height: width; radius: width/2
            x: parent.width-width*.60; y: parent.height-height*.55; opacity: Theme.dark ? .22 : .14
            gradient: Gradient { GradientStop { position: 0; color: "#007d70d5" } GradientStop { position: 1; color: "#7d70d5" } }
        }
    }
    ColumnLayout {
        anchors.fill: parent; anchors.margins: 12; spacing: 10
        WindowChrome { host: window; inspectorOpen: window.inspectorOpen; Layout.fillWidth: true; onToggleInspector: window.inspectorOpen = !window.inspectorOpen; onToggleTheme: converter.dark = !converter.dark }
        SplitView {
            id: split
            Layout.fillWidth: true; Layout.fillHeight: true
            orientation: window.compact ? Qt.Vertical : Qt.Horizontal
            handle: Item {
                implicitWidth: 10; implicitHeight: 10
                Rectangle { anchors.centerIn: parent; width: window.compact ? 28 : 3; height: window.compact ? 3 : 28; radius: 2; color: Theme.line }
            }
            QueuePane {
                backend: converter
                SplitView.fillWidth: true; SplitView.fillHeight: true
                SplitView.minimumWidth: 260; SplitView.minimumHeight: 160
                onAddFiles: fileDialog.open(); onAddFolder: folderDialog.open()
            }
            SettingsPane {
                backend: converter; visible: window.inspectorOpen
                SplitView.preferredWidth: 322; SplitView.minimumWidth: 260; SplitView.maximumWidth: window.compact ? window.width : 440
                SplitView.preferredHeight: window.compact ? split.height * .45 : split.height
                SplitView.minimumHeight: 130
                onChooseOutput: outputDialog.open()
            }
        }
        StatusBar { backend: converter; Layout.fillWidth: true }
    }
    // Native resize handling preserves DPI-aware window operations.
    Repeater {
        model: [
            {edge: Qt.LeftEdge, side:0}, {edge:Qt.RightEdge,side:1},
            {edge:Qt.TopEdge,side:2}, {edge:Qt.BottomEdge,side:3},
            {edge:Qt.TopEdge|Qt.LeftEdge,side:4}, {edge:Qt.TopEdge|Qt.RightEdge,side:5},
            {edge:Qt.BottomEdge|Qt.LeftEdge,side:6}, {edge:Qt.BottomEdge|Qt.RightEdge,side:7}
        ]
        MouseArea {
            required property var modelData
            z: 20; enabled: window.visibility !== Window.Maximized
            property int s: modelData.side
            width: s<2 ? 5 : s<4 ? window.width-20 : 10
            height: s<2 ? window.height-20 : s<4 ? 5 : 10
            x: s===0||s===4||s===6 ? 0 : s===1 ? window.width-width : s===5||s===7 ? window.width-width : 10
            y: s===2||s===4||s===5 ? 0 : s===3||s===6||s===7 ? window.height-height : 10
            cursorShape: s<2 ? Qt.SizeHorCursor : s<4 ? Qt.SizeVerCursor : s===4||s===7 ? Qt.SizeFDiagCursor : Qt.SizeBDiagCursor
            onPressed: window.startSystemResize(modelData.edge)
        }
    }
    FileDialog { id:fileDialog; title:"Add images"; fileMode:FileDialog.OpenFiles; nameFilters:["Images (*.png *.jpg *.jpeg *.bmp *.tif *.tiff *.gif)","All files (*)"]; onAccepted:converter.addUrls(selectedFiles) }
    FolderDialog { id:folderDialog; title:"Add image folder"; onAccepted:converter.addUrls([selectedFolder]) }
    FolderDialog { id:outputDialog; title:"Choose output folder"; onAccepted:converter.outputFolder=selectedFolder.toLocalFile() }
    Shortcut { sequence: StandardKey.Open; enabled: !converter.busy; onActivated: fileDialog.open() }
    Shortcut { sequence: "Ctrl+Return"; enabled: !converter.busy && converter.count>0; onActivated: converter.convertAll() }
    Shortcut { sequence: "Ctrl+,"; onActivated: window.inspectorOpen = !window.inspectorOpen }
    Connections { target: converter; function onNotice(message) { toastLabel.text = message; toast.visible = true; toastTimer.restart() } }
    GlassPanel {
        id: toast; visible: false; z: 30
        width: Math.min(window.width-40, toastLabel.implicitWidth+36); height: toastLabel.implicitHeight+24
        anchors.horizontalCenter: parent.horizontalCenter; anchors.bottom: parent.bottom; anchors.bottomMargin: 108
        GlassLabel { id: toastLabel; anchors.fill: parent; anchors.margins: 12; wrapMode: Text.Wrap; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter }
        Timer { id: toastTimer; interval: 3500; onTriggered: toast.visible = false }
    }
}
