import QtQuick
import WebPStudio

Rectangle {
    id: root
    property bool highlighted: false
    radius: Theme.radius
    color: Theme.glassBottom
    border.width: 1
    border.color: highlighted ? Theme.accent : Theme.line
    gradient: Gradient {
        GradientStop { position: 0; color: Theme.glassTop }
        GradientStop { position: 1; color: Theme.glassBottom }
    }
    // Static optical-style highlights; no continuously ticking timer or offscreen layer.
    ShaderEffect {
        anchors.fill: parent
        property real phase: 0
        property vector2d panelSize: Qt.vector2d(width, height)
        property real darkMode: Theme.dark ? 1 : 0
        property real cornerRadius: root.radius
        fragmentShader: "qrc:/shaders/glass.frag.qsb"
        opacity: .7
    }
}
