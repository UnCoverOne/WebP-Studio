import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import WebPStudio

Button {
    id: root
    property string symbol: ""
    property bool primary: false
    property bool selected: false
    property bool destructive: false
    property string hint: text
    hoverEnabled: true
    leftPadding: 9; rightPadding: 9; topPadding: 5; bottomPadding: 5
    spacing: 7
    implicitHeight: Theme.controlHeight
    implicitWidth: Math.max(Theme.controlHeight, contentItem.implicitWidth + leftPadding + rightPadding)
    opacity: enabled ? 1 : .45
    Accessible.name: hint
    ToolTip.visible: hovered && hint !== "" && (text === "" || hint !== text)
    ToolTip.text: hint
    ToolTip.delay: 450
    contentItem: RowLayout {
        spacing: root.spacing
        Item { Layout.fillWidth: true }
        LucideIcon {
            visible: root.symbol !== ""
            name: root.symbol
            light: root.primary || root.selected ? !Theme.dark : Theme.dark
            Layout.preferredWidth: 16; Layout.preferredHeight: 16
        }
        Text {
            visible: root.text !== ""
            text: root.text
            color: root.primary || root.selected ? Theme.accentText : Theme.text
            font.pixelSize: Theme.textSize
            font.weight: Font.Medium
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignHCenter
            elide: Text.ElideRight
        }
        Item { Layout.fillWidth: true }
    }
    background: Rectangle {
        radius: Theme.controlRadius
        color: root.down ? Theme.pressed : root.hovered ? (root.destructive ? "#65b73447" : Theme.hover) : "#0affffff"
        border.width: 1
        border.color: root.activeFocus ? Theme.accent : root.hovered || root.primary || root.selected ? Theme.line : "#12ffffff"
        gradient: root.primary || root.selected ? accentGradient : null
        Gradient {
            id: accentGradient
            GradientStop { position: 0; color: root.down ? Theme.accentEnd : Theme.accent }
            GradientStop { position: 1; color: root.hovered ? Theme.accent : Theme.accentEnd }
        }
        Behavior on color { ColorAnimation { duration: Theme.motion } }
    }
    scale: down ? .98 : 1
    Behavior on scale { NumberAnimation { duration: Theme.motion; easing.type: Easing.OutCubic } }
}
