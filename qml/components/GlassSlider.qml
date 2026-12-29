import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import WebPStudio
ColumnLayout {
    id: root
    property string label
    property string suffix: ""
    property alias from: slider.from
    property alias to: slider.to
    property alias value: slider.value
    signal moved(real value)
    spacing: 2
    RowLayout {
        Layout.fillWidth: true
        GlassLabel { text: root.label; Layout.fillWidth: true }
        GlassLabel { text: Math.round(slider.value) + root.suffix; color: Theme.accent }
    }
    Slider {
        id: slider
        Layout.fillWidth: true
        from: 0; to: 100; stepSize: 1
        implicitHeight: 26
        onMoved: root.moved(value)
        Accessible.name: root.label
        background: Rectangle {
            x: slider.leftPadding; y: slider.topPadding + (slider.availableHeight-height)/2
            width: slider.availableWidth; height: 4; radius: 2; color: Theme.surface
            Rectangle { width: slider.visualPosition * parent.width; height: parent.height; radius: 2; color: Theme.accent }
        }
        handle: Rectangle {
            width: 14; height: 14; radius: 7
            x: slider.leftPadding + slider.visualPosition * (slider.availableWidth-width)
            y: slider.topPadding + (slider.availableHeight-height)/2
            color: Theme.accent
            border.color: slider.activeFocus ? Theme.text : Theme.line
        }
    }
}
