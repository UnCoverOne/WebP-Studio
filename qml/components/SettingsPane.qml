import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import WebPStudio
GlassPanel {
    id: root
    required property var backend
    signal chooseOutput()
    ColumnLayout {
        anchors.fill: parent; anchors.margins: Theme.padding; spacing: Theme.gap
        RowLayout {
            Layout.fillWidth: true
            GlassLabel { text: "Conversion settings"; font.pixelSize: 16; font.weight: Font.DemiBold; Layout.fillWidth: true }
            LucideIcon { name: "settings"; light: Theme.dark }
        }
        GlassDivider { Layout.fillWidth: true }
        ScrollView {
            id: scroll
            Layout.fillWidth: true; Layout.fillHeight: true
            clip: true; contentWidth: availableWidth
            ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
            ColumnLayout {
                width: Math.max(0, scroll.availableWidth - 8); spacing: 10
                enabled: !root.backend.busy
                SectionLabel { text: "Presets" }
                RowLayout {
                    Layout.fillWidth: true; spacing: 5
                    Repeater {
                        model: [{label:"Pixel perfect",key:"Pixel Perfect"},{label:"Web",key:"Web Optimised"},{label:"Smallest",key:"Smallest File"}]
                        GlassButton {
                            required property var modelData
                            text: modelData.label; hint: modelData.key
                            Layout.fillWidth: true; Layout.minimumWidth: 0
                            onClicked: root.backend.preset(modelData.key)
                        }
                    }
                }
                SectionLabel { text: "Compression mode" }
                RowLayout {
                    Layout.fillWidth: true; spacing: 5
                    Repeater {
                        model: [{label:"Lossless",key:"lossless"},{label:"Near",key:"near"},{label:"Lossy",key:"lossy"}]
                        GlassButton {
                            required property var modelData
                            text: modelData.label; selected: root.backend.mode === modelData.key
                            Layout.fillWidth: true; Layout.minimumWidth: 0
                            onClicked: root.backend.mode = modelData.key
                        }
                    }
                }
                GlassSlider { visible: root.backend.mode !== "lossless"; Layout.fillWidth: true; label: "Image quality"; suffix: "%"; value: root.backend.quality; onMoved: function(v) { root.backend.quality = Math.round(v) } }
                GlassSlider { Layout.fillWidth: true; label: "Compression effort"; suffix: " / 9"; to: 9; value: root.backend.effort; onMoved: function(v) { root.backend.effort = Math.round(v) } }
                GlassDivider { Layout.fillWidth: true }
                SectionLabel { text: "Processing" }
                GlassToggle { Layout.fillWidth: true; text: "Remove white background"; checked: root.backend.removeWhite; onToggled: root.backend.removeWhite = checked }
                GlassSlider { visible: root.backend.removeWhite; Layout.fillWidth: true; label: "White tolerance"; suffix: " / 255"; value: root.backend.whiteTolerance; onMoved: function(v) { root.backend.whiteTolerance = Math.round(v) } }
                GlassToggle { Layout.fillWidth: true; text: "Skip larger results"; description: "Not applied when removing backgrounds."; checked: root.backend.skipLarger; enabled: !root.backend.removeWhite; onToggled: root.backend.skipLarger = checked }
                GlassToggle { Layout.fillWidth: true; text: "Exact transparent RGB"; description: "Preserve RGB values beneath transparency."; checked: root.backend.exactAlpha; onToggled: root.backend.exactAlpha = checked }
                GlassToggle { Layout.fillWidth: true; text: "Include nested folders"; checked: root.backend.recursive; onToggled: root.backend.recursive = checked }
                GlassDivider { Layout.fillWidth: true }
                SectionLabel { text: "Output destination" }
                RowLayout {
                    Layout.fillWidth: true
                    GlassLabel { text: root.backend.outputFolder || "Source folders"; elide: Text.ElideMiddle; Layout.fillWidth: true; ToolTip.visible: folderHover.hovered; ToolTip.text: text; HoverHandler { id: folderHover } }
                    GlassButton { symbol: "folder"; hint: "Choose output folder"; onClicked: root.chooseOutput() }
                }
                GlassButton { text: "Use source folders"; enabled: root.backend.outputFolder !== ""; Layout.fillWidth: true; onClicked: root.backend.outputFolder = "" }
                Item { Layout.preferredHeight: 4 }
            }
        }
    }
}
