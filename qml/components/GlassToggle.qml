import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import WebPStudio
Switch {
    id: root
    property string description: ""
    hoverEnabled: true
    padding: 0
    spacing: 10
    implicitHeight: Math.max(36, contentItem.implicitHeight)
    opacity: enabled ? 1 : .48
    indicator: Rectangle {
        width: 36; height: 20; radius: 10
        x: root.width - width; y: (root.height-height)/2
        color: root.checked ? Theme.accent : Theme.surface
        border.color: root.activeFocus ? Theme.accent : Theme.line
        Rectangle {
            width: 14; height: 14; radius: 7
            x: root.checked ? 19 : 3; y: 3
            color: root.checked ? Theme.accentText : Theme.muted
            Behavior on x { NumberAnimation { duration: Theme.motion } }
        }
    }
    contentItem: ColumnLayout {
        width: Math.max(0, root.width - 46)
        spacing: 3
        GlassLabel { text: root.text; wrapMode: Text.Wrap; Layout.fillWidth: true; font.weight: Font.Medium }
        GlassLabel { visible: root.description !== ""; text: root.description; wrapMode: Text.Wrap; Layout.fillWidth: true; color: Theme.muted; font.pixelSize: Theme.smallText }
    }
    rightPadding: 46
}
