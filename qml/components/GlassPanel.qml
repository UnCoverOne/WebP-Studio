import QtQuick

Rectangle {
    id: panel
    property bool subtle: false
    property bool dark: false
    radius: 22
    color: dark ? (subtle ? "#a52b4555" : "#b824354d") : (subtle ? "#a8ffffff" : "#c9ffffff")
    Behavior on color { ColorAnimation { duration: 180 } }
    border.width: 1
    border.color: dark ? "#50f7ffff" : "#eaffffff"
    // Geometry fallback remains visible on software renderers; shader adds GPU glints.
    Rectangle {
        z: -1
        anchors.fill: parent
        anchors.margins: -5
        radius: panel.radius + 5
        color: panel.dark ? "#15243d62" : "#23526b94"
    }
    Rectangle {
        anchors { left: parent.left; right: parent.right; top: parent.top; margins: 1 }
        height: parent.height * 0.38
        radius: parent.radius
        opacity: panel.dark ? 0.22 : 0.38
        gradient: Gradient { GradientStop { position: 0; color: "#ffffff" } GradientStop { position: 1; color: "#00ffffff" } }
    }
    ShaderEffect {
        id: sheen
        anchors.fill: parent
        property real phase: 0
        property vector2d panelSize: Qt.vector2d(width, height)
        property real darkMode: panel.dark ? 1.0 : 0.0
        fragmentShader: "qrc:/shaders/glass.frag.qsb"
        opacity: .35
        Timer { interval: 80; running: panel.visible; repeat: true; onTriggered: sheen.phase += .016 }
    }
    Rectangle { anchors { left: parent.left; right: parent.right; top: parent.top; leftMargin: 22; rightMargin: 22; topMargin: 1 } height: 1; radius: 1; color: "#bbffffff" }
}
