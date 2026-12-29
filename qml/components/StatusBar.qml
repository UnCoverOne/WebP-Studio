import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import WebPStudio
GlassPanel {
    id:root
    required property var backend
    property var selectedKeys:[]
    signal chooseOutput()
    signal showSettings()
    signal clearSelection()
    readonly property bool compact:width<750
    readonly property var batch:backend.batch
    implicitHeight:content.implicitHeight+20
    ColumnLayout {
        id:content
        anchors.fill:parent;anchors.margins:10;spacing:6
        RowLayout {
            visible:root.backend.busy||root.batch.finished;Layout.fillWidth:true;spacing:6
            GlassLabel {
                text:root.backend.importing?"Scanning images…":root.backend.cancelling?"Stopping after active files finish…":root.backend.busy?
                  root.batch.processed+" / "+root.batch.total+" · "+root.batch.active+" active"+(root.batch.etaSeconds>=0?" · ~"+(root.batch.etaSeconds<60?root.batch.etaSeconds+"s":Math.ceil(root.batch.etaSeconds/60)+"m")+" left":""):
                  root.batch.converted+" converted · "+root.batch.skipped+" skipped · "+root.batch.failed+" failed"+(root.batch.cancelled?" · "+root.batch.cancelled+" cancelled":"")
                Layout.fillWidth:true;elide:Text.ElideRight;font.pixelSize:Theme.smallText;color:Theme.muted
            }
            GlassLabel{visible:root.backend.busy&&!root.backend.importing;text:Math.round(root.backend.progress*100)+"%";color:Theme.accent;font.pixelSize:Theme.smallText}
            GlassButton{visible:root.batch.finished&&!root.backend.busy&&root.backend.failedCount>0;text:"Retry failed";onClicked:root.backend.retryFailed()}
            GlassButton{visible:root.batch.finished&&!root.backend.busy;symbol:"x";hint:"Dismiss results";onClicked:root.backend.resetBatch()}
        }
        Rectangle{
            visible:root.backend.busy&&!root.backend.importing;Layout.fillWidth:true;Layout.preferredHeight:4;radius:2;color:Theme.surface
            Rectangle{width:parent.width*root.backend.progress;height:4;radius:2;color:Theme.accent;Behavior on width{NumberAnimation{duration:Theme.motion}}}
        }
        RowLayout {
            Layout.fillWidth:true;spacing:8
            ColumnLayout{
                Layout.fillWidth:true;spacing:2
                SectionLabel{text:"Output destination"}
                RowLayout{
                    Layout.fillWidth:true;spacing:4
                    GlassButton{text:root.backend.outputFolder||"Source folders";symbol:"folder";hint:root.backend.outputFolder||"Choose output folder";enabled:!root.backend.busy;Layout.fillWidth:true;Layout.minimumWidth:0;onClicked:root.chooseOutput()}
                    GlassButton{visible:root.backend.outputFolder!=="";symbol:"x";hint:"Use source folders";enabled:!root.backend.busy;onClicked:root.backend.outputFolder=""}
                }
            }
            ColumnLayout {
                visible:!root.compact;Layout.fillWidth:true;spacing:2
                GlassLabel{text:root.backend.count+" images · "+root.backend.queueSize;elide:Text.ElideRight;Layout.fillWidth:true;font.pixelSize:Theme.smallText}
                GlassLabel{text:root.backend.convertedCount?root.backend.totalSavings:(root.backend.mode==="near"?"Near-lossless":root.backend.mode==="lossy"?"Lossy":"Lossless")+" · effort "+root.backend.effort;color:Theme.muted;elide:Text.ElideRight;Layout.fillWidth:true;font.pixelSize:Theme.smallText}
            }
            GlassButton{visible:!root.compact;symbol:"external";hint:"Open output folder";enabled:root.backend.convertedCount>0;onClicked:root.backend.revealOutputs()}
            GlassButton{visible:!root.compact;primary:true;symbol:root.backend.busy?"stop":"zap";text:root.backend.busy?(root.backend.cancelling?"Stopping…":"Cancel"):"Convert "+(root.selectedKeys.length||root.backend.count)+" files";enabled:root.backend.busy?!root.backend.cancelling:root.backend.count>0;onClicked:root.runAction()}
        }
        RowLayout {
            visible:root.compact;Layout.fillWidth:true;spacing:6
            GlassLabel{text:root.backend.count+" images · "+root.backend.queueSize;color:Theme.muted;font.pixelSize:Theme.smallText;Layout.fillWidth:true;elide:Text.ElideRight}
            GlassButton{symbol:"external";hint:"Open output folder";enabled:root.backend.convertedCount>0;onClicked:root.backend.revealOutputs()}
            GlassButton{primary:true;symbol:root.backend.busy?"stop":"zap";text:root.backend.busy?(root.backend.cancelling?"Stopping…":"Cancel"):"Convert "+(root.selectedKeys.length||root.backend.count)+" files";enabled:root.backend.busy?!root.backend.cancelling:root.backend.count>0;onClicked:root.runAction()}
        }
    }
    function runAction(){
        if(backend.busy)backend.cancel()
        else if(selectedKeys.length)backend.convertSelected(selectedKeys)
        else backend.convertAll()
    }
}
