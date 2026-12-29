import QtQuick
import QtQuick.Controls
import QtQuick.Controls as Controls
import QtQuick.Layouts
import QtQuick.Dialogs as NativeDialogs
import QtQuick.Window
import WebPStudio
import "components"

ApplicationWindow {
    id: window
    width: 1180; height: 760
    minimumWidth: 560; minimumHeight: 450
    visible: true; title: "WebP Studio"
    flags: Qt.Window | Qt.FramelessWindowHint
    color: Theme.canvas
    property bool inspectorOpen: true
    readonly property bool compact: width < 850 || height < 550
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
    }
    ColumnLayout {
        anchors.fill:parent;anchors.margins:10;spacing:8
        WindowChrome {host:window;inspectorOpen:window.compact?conversionDrawer.opened:window.inspectorOpen;Layout.fillWidth:true
            onToggleInspector:window.toggleConversion()
            onOpenSettings:appSettings.open()
        }
        SplitView {
            id:split;Layout.fillWidth:true;Layout.fillHeight:true;orientation:Qt.Horizontal
            handle:Item {implicitWidth:8;Rectangle{anchors.centerIn:parent;width:2;height:25;radius:1;color:Theme.line}}
            QueuePane {
                id:queue;backend:converter;SplitView.fillWidth:true;SplitView.minimumWidth:320
                onAddFiles:fileDialog.open();onAddFolder:folderDialog.open();onInspectFile:function(key){preview.inspect(key)}
            }
            SettingsPane {
                backend:converter;visible:window.inspectorOpen&&!window.compact
                SplitView.preferredWidth:290;SplitView.minimumWidth:245;SplitView.maximumWidth:400
            }
        }
        StatusBar {id:status;backend:converter;selectedKeys:queue.selectedKeys;Layout.fillWidth:true;onChooseOutput:outputDialog.open()}
    }
    function toggleConversion(){if(window.compact){if(conversionDrawer.opened)conversionDrawer.close();else conversionDrawer.open()}else inspectorOpen=!inspectorOpen}
    onCompactChanged:if(!compact&&conversionDrawer)conversionDrawer.close()
    Popup {
        id:conversionDrawer;parent:Overlay.overlay;modal:true;focus:true
        width:Math.min(340,window.width-20);height:Math.max(0,window.height-30)
        x:window.width-width-10;y:15;padding:6
        background:GlassPanel{}
        contentItem:ColumnLayout{
            RowLayout{Layout.fillWidth:true;Item{Layout.fillWidth:true}GlassButton{symbol:"x";hint:"Close conversion settings";onClicked:conversionDrawer.close()}}
            SettingsPane{backend:converter;Layout.fillWidth:true;Layout.fillHeight:true}
        }
    }
    Controls.Dialog {
        id:appSettings;title:"Application settings";modal:true;anchors.centerIn:Overlay.overlay
        width:Math.min(380,window.width-24);padding:16
        background:GlassPanel{}
        contentItem:AppSettings{backend:converter}
        standardButtons:Controls.Dialog.Close
    }
    PreviewDialog{id:preview;backend:converter}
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
    NativeDialogs.FileDialog { id:fileDialog; title:"Add images"; fileMode:NativeDialogs.FileDialog.OpenFiles; nameFilters:["Images (*.png *.jpg *.jpeg *.bmp *.tif *.tiff *.gif)","All files (*)"]; onAccepted:converter.addUrls(selectedFiles) }
    NativeDialogs.FolderDialog { id:folderDialog; title:"Add image folder"; onAccepted:converter.addUrls([selectedFolder]) }
    NativeDialogs.FolderDialog { id:outputDialog; title:"Choose output folder"; onAccepted:converter.outputFolder=selectedFolder.toLocalFile() }
    Shortcut { sequence: StandardKey.Open; enabled: !converter.busy; onActivated: fileDialog.open() }
    Shortcut { sequence: "Ctrl+Return"; enabled: !converter.busy && converter.count>0; onActivated: status.runAction() }
    Shortcut { sequence: "Ctrl+,"; onActivated: appSettings.open() }
    Connections { target: converter; function onNotice(message) { toastLabel.text = message; toast.visible = true; toastTimer.restart() } }
    GlassPanel {
        id: toast; visible: false; z: 30
        width: Math.min(window.width-40, toastLabel.implicitWidth+36); height: toastLabel.implicitHeight+24
        anchors.horizontalCenter: parent.horizontalCenter; anchors.bottom: parent.bottom; anchors.bottomMargin: 108
        GlassLabel { id: toastLabel; anchors.fill: parent; anchors.margins: 12; wrapMode: Text.Wrap; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter }
        Timer { id: toastTimer; interval: 3500; onTriggered: toast.visible = false }
    }
}
