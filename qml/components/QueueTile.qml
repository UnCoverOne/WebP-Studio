import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import WebPStudio
Rectangle {
    id: tile
    required property string fileKey
    required property string fileName
    required property string filePath
    required property url thumbnail
    required property string inputSize
    required property string outputSize
    required property string fileStatus
    required property string dimensions
    required property string fileError
    required property string outputPath
    required property string savingText
    property bool selected: false
    property bool gridMode: false
    property bool compact: false
    property bool comfortable: false
    signal choose(string key,int modifiers,bool context)
    signal inspect(string key)
    readonly property color stateColor: fileStatus==="Converted"?Theme.success:fileStatus==="Failed"?Theme.danger:fileStatus==="Skipped"||fileStatus==="Cancelled"?Theme.warning:fileStatus==="Ready"||fileStatus==="Waiting"?Theme.muted:Theme.accent
    height: gridMode ? 150 : comfortable ? 61 : 46
    radius: Theme.controlRadius
    color: selected ? Theme.hover : pointer.containsMouse ? "#12ffffff" : "transparent"
    border.color: selected ? Theme.accent : "transparent"
    Accessible.name: fileName+" "+fileStatus
    RowLayout {
        visible: !tile.gridMode
        anchors.fill: parent; anchors.margins: 5; spacing: 8
        Rectangle {
            Layout.preferredWidth: tile.comfortable?48:32; Layout.preferredHeight: tile.comfortable?48:32; radius: 5; color: Theme.surface; clip: true
            Image { anchors.fill: parent; anchors.margins: 2; source: tile.thumbnail; asynchronous: true; sourceSize: Qt.size(96,96); fillMode: Image.PreserveAspectFit }
        }
        ColumnLayout {
            Layout.fillWidth: true; spacing: 2
            GlassLabel { text: tile.fileName; font.weight: Font.Medium; elide: Text.ElideMiddle; Layout.fillWidth: true }
            GlassLabel { text: tile.dimensions+(tile.compact?" · "+tile.inputSize+(tile.outputPath!==""?" → "+tile.outputSize:""):""); color: Theme.muted; font.pixelSize: Theme.smallText; elide: Text.ElideRight; Layout.fillWidth: true }
        }
        GlassLabel { visible: !tile.compact; Layout.preferredWidth: 65; text: tile.inputSize; font.pixelSize: Theme.smallText; color: Theme.muted }
        GlassLabel { visible: !tile.compact; Layout.preferredWidth: 65; text: tile.outputSize; font.pixelSize: Theme.smallText }
        GlassLabel { visible: !tile.compact; Layout.preferredWidth: 54; text: tile.savingText; color: tile.savingText.startsWith("-")?Theme.warning:tile.stateColor; font.pixelSize: Theme.smallText }
        GlassLabel { Layout.preferredWidth: 75; text: tile.fileStatus; color: tile.stateColor; font.pixelSize: Theme.smallText; elide: Text.ElideRight }
    }
    ColumnLayout {
        visible: tile.gridMode; anchors.fill: parent; anchors.margins: 7; spacing: 4
        Rectangle {
            Layout.fillWidth: true; Layout.fillHeight: true; radius: 6; color: Theme.surface; clip: true
            Image { anchors.fill: parent; anchors.margins: 3; source: tile.thumbnail; asynchronous: true; sourceSize: Qt.size(240,240); fillMode: Image.PreserveAspectFit }
        }
        GlassLabel { text: tile.fileName; Layout.fillWidth: true; font.weight: Font.Medium; elide: Text.ElideMiddle }
        RowLayout {
            Layout.fillWidth: true
            GlassLabel { text: tile.inputSize; font.pixelSize: Theme.smallText; color: Theme.muted; Layout.fillWidth: true; elide: Text.ElideRight }
            GlassLabel { text: tile.fileStatus; color: tile.stateColor; font.pixelSize: Theme.smallText }
        }
    }
    MouseArea {
        id: pointer; anchors.fill: parent; acceptedButtons: Qt.LeftButton|Qt.RightButton; hoverEnabled: true
        onClicked: function(mouse){tile.choose(tile.fileKey,mouse.modifiers,mouse.button===Qt.RightButton)}
        onDoubleClicked: function(mouse){if(mouse.button===Qt.LeftButton)tile.inspect(tile.fileKey)}
    }
    ToolTip.visible: pointer.containsMouse
    ToolTip.delay: 700
    ToolTip.text: tile.filePath+(tile.outputPath?"\nOutput: "+tile.outputPath:"")+(tile.fileError?"\n"+tile.fileError:"")
}
