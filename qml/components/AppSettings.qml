import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import WebPStudio
ColumnLayout {
    id:root
    required property var backend
    spacing:12
    SectionLabel{text:"Appearance"}
    RowLayout{
        Layout.fillWidth:true
        GlassButton{text:"Dark";symbol:"moon";selected:root.backend.dark;Layout.fillWidth:true;onClicked:root.backend.dark=true}
        GlassButton{text:"Light";symbol:"sun";selected:!root.backend.dark;Layout.fillWidth:true;onClicked:root.backend.dark=false}
    }
    GlassDivider{Layout.fillWidth:true}
    SectionLabel{text:"Performance"}
    RowLayout {
        Layout.fillWidth:true;spacing:5
        Repeater {
            model:[{label:"Eco",key:"eco"},{label:"Balanced",key:"balanced"},{label:"Maximum",key:"maximum"}]
            GlassButton{required property var modelData;text:modelData.label;selected:root.backend.performanceMode===modelData.key;Layout.fillWidth:true;enabled:!root.backend.busy;onClicked:root.backend.performanceMode=modelData.key}
        }
    }
    GlassLabel{text:root.backend.performanceMode==="eco"?"Conservative CPU and memory use.":root.backend.performanceMode==="maximum"?"Prioritize batch throughput.":"Adapt worker count to CPU and available memory.";font.pixelSize:Theme.smallText;color:Theme.muted;wrapMode:Text.Wrap;Layout.fillWidth:true}
    GlassDivider{Layout.fillWidth:true}
    SectionLabel{text:"Import"}
    GlassToggle{Layout.fillWidth:true;text:"Include nested folders";checked:root.backend.recursive;enabled:!root.backend.busy;onToggled:root.backend.recursive=checked}
}
