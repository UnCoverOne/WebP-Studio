#include "converter.h"
#include <QFileInfo>
#include <QDir>
#include <QDirIterator>
#include <QImageReader>
#include <QImage>
#include <QFile>
#include <QSaveFile>
#include <QDesktopServices>
#include <QSettings>
#include <QMetaObject>
#include <QThread>
#include <QFuture>
#include <QCoreApplication>
#include <QEventLoop>
#include <QtConcurrent/QtConcurrentRun>
#include <QSet>
#include <algorithm>
#include <webp/encode.h>
#include <webp/decode.h>

namespace {
struct Encoded { QByteArray bytes; QString error; };
// Flood only border-connected near-white pixels; preserve enclosed white details.
void removeWhiteBackground(QImage &image, int tolerance) {
    const int w=image.width(), h=image.height();
    const int threshold=255-std::clamp(tolerance,0,100);
    QVector<qsizetype> queue;
    auto visit=[&](int x,int y) {
        uchar *p=image.scanLine(y)+4*x;
        if(p[3]==0 || std::min({p[0],p[1],p[2]})<threshold) return;
        p[3]=0;
        queue.append(qsizetype(y)*w+x);
    };
    for(int x=0;x<w;++x){visit(x,0);visit(x,h-1);}
    for(int y=0;y<h;++y){visit(0,y);visit(w-1,y);}
    for(qsizetype i=0;i<queue.size();++i){
        int x=int(queue[i]%w), y=int(queue[i]/w);
        if(x>0)visit(x-1,y);
        if(x+1<w)visit(x+1,y);
        if(y>0)visit(x,y-1);
        if(y+1<h)visit(x,y+1);
    }
}
Encoded encode(const QString &source, const QString &mode, int quality, int effort, bool exactAlpha, bool removeWhite, int whiteTolerance) {
    QImageReader reader(source);
    reader.setAutoTransform(true);
    QImage image=reader.read();
    if (image.isNull()) return {{}, "Unable to read image: " + reader.errorString()};
    // WebP is 8-bit per channel; never silently truncate a high-bit-depth source.
    if (image.format()==QImage::Format_RGBA64 || image.format()==QImage::Format_RGBA64_Premultiplied || image.format()==QImage::Format_RGBX64)
        return {{}, "16-bit/channel input is unsupported for pixel-perfect conversion"};
    image=image.convertToFormat(QImage::Format_RGBA8888);
    if(removeWhite) removeWhiteBackground(image,whiteTolerance);
    WebPConfig config;
    if (!WebPConfigInit(&config)) return {{}, "libwebp ABI mismatch"};
    if (mode == "lossless") {
        if (!WebPConfigLosslessPreset(&config, effort)) return {{}, "Invalid lossless compression level"};
    } else if (mode == "near") {
        if (!WebPConfigLosslessPreset(&config, effort)) return {{}, "Invalid near-lossless level"};
        config.near_lossless=quality;
    } else {
        config.lossless=0;
        config.quality=quality;
        config.method=std::min(effort,6);
    }
    config.exact=exactAlpha ? 1:0;
    config.thread_level=1;
    if (!WebPValidateConfig(&config)) return {{}, "Invalid encoder settings"};
    WebPPicture picture;
    if (!WebPPictureInit(&picture)) return {{}, "libwebp picture ABI mismatch"};
    picture.width=image.width(); picture.height=image.height();
    picture.use_argb=(mode=="lossy")?0:1;
    if (!WebPPictureImportRGBA(&picture, image.constBits(), static_cast<int>(image.bytesPerLine()))) {
        WebPPictureFree(&picture); return {{}, "Unable to import pixel data"};
    }
    WebPMemoryWriter writer;
    WebPMemoryWriterInit(&writer);
    picture.writer=WebPMemoryWrite;
    picture.custom_ptr=&writer;
    const bool success=WebPEncode(&config,&picture);
    QByteArray result;
    if (success) result=QByteArray(reinterpret_cast<const char*>(writer.mem),static_cast<qsizetype>(writer.size));
    const int code=static_cast<int>(picture.error_code);
    WebPMemoryWriterClear(&writer);
    WebPPictureFree(&picture);
    if (!success) return {{}, QString("WebP encoding failed (%1)").arg(code)};
    // For true lossless encoding verify every stored RGBA byte with libwebp's independent decoder.
    if (mode=="lossless") {
        int width=0, height=0;
        uint8_t *decoded=WebPDecodeRGBA(reinterpret_cast<const uint8_t*>(result.constData()),static_cast<size_t>(result.size()),&width,&height);
        if (!decoded || width!=image.width() || height!=image.height()) {
            if(decoded) WebPFree(decoded); return {{}, "Lossless verification failed: decoder error"};
        }
        bool mismatch=false;
        const int stride=width*4;
        for(int y=0;y<height && !mismatch;++y) {
            const uchar *original=image.constScanLine(y);
            const uchar *actual=decoded+static_cast<size_t>(y)*stride;
            for(int x=0;x<width;++x) {
                const uchar *a=original+x*4, *b=actual+x*4;
                if(a[3]!=b[3] || (a[3] || exactAlpha) && (a[0]!=b[0] || a[1]!=b[1] || a[2]!=b[2])) {mismatch=true;break;}
            }
        }
        WebPFree(decoded);
        if(mismatch) return {{}, "Lossless verification failed: pixels differ"};
    }
    return {result,{}};
}
}
Converter::Converter(QObject *parent):QAbstractListModel(parent) {
    QSettings settings("WebP Studio","WebP Studio");
    m_outputFolder=settings.value("outputFolder").toString();
    m_mode=settings.value("mode","lossless").toString();
    m_quality=settings.value("quality",92).toInt();
    m_effort=settings.value("effort",9).toInt();
    m_skipLarger=settings.value("skipLarger",true).toBool();
    m_exactAlpha=settings.value("exactAlpha",true).toBool();
    m_dark=settings.value("darkAppearance",true).toBool();
    m_removeWhite=settings.value("removeWhite",false).toBool();
    m_whiteTolerance=std::clamp(settings.value("whiteTolerance",20).toInt(),0,100);
    m_recursive=settings.value("recursive",true).toBool();
    connect(&m_worker,&QFutureWatcher<void>::finished,this,[this]{setBusy(false); refreshSummary(); emit notice(m_cancelled?"Conversion stopped":"Conversion finished");});
}
Converter::~Converter(){ m_cancelled=true; while(m_worker.isRunning()){ QCoreApplication::processEvents(QEventLoop::AllEvents,50); QThread::msleep(5); } }
int Converter::rowCount(const QModelIndex &parent) const {return parent.isValid()?0:m_jobs.size();}
QVariant Converter::data(const QModelIndex &index,int role) const {
    if(!index.isValid() || index.row()<0 || index.row()>=m_jobs.size())return {};
    const auto &j=m_jobs.at(index.row());
    switch(role){case NameRole:return j.name;case PathRole:return j.source;case ThumbnailRole:return QUrl::fromLocalFile(j.source);
    case InputRole:return readableBytes(j.inputBytes);case OutputRole:return j.outputBytes?readableBytes(j.outputBytes):QString("—");
    case StatusRole:return j.status;case DimensionsRole:return QString("%1 × %2").arg(j.width).arg(j.height);
    case ErrorRole:return j.error;default:return {};}
}
QHash<int,QByteArray> Converter::roleNames() const{return {{NameRole,"fileName"},{PathRole,"filePath"},{ThumbnailRole,"thumbnail"},{InputRole,"inputSize"},{OutputRole,"outputSize"},{StatusRole,"fileStatus"},{DimensionsRole,"dimensions"},{ErrorRole,"fileError"}};}
void Converter::setOutputFolder(const QString &v){if(m_outputFolder==v)return;m_outputFolder=v;QSettings("WebP Studio","WebP Studio").setValue("outputFolder",v);emit outputFolderChanged();}
void Converter::setMode(const QString &v){if(v!="lossless"&&v!="near"&&v!="lossy")return;m_mode=v;QSettings("WebP Studio","WebP Studio").setValue("mode",v);emit settingsChanged();}
void Converter::setQuality(int v){m_quality=std::clamp(v,0,100);QSettings("WebP Studio","WebP Studio").setValue("quality",m_quality);emit settingsChanged();}
void Converter::setEffort(int v){m_effort=std::clamp(v,0,9);QSettings("WebP Studio","WebP Studio").setValue("effort",m_effort);emit settingsChanged();}
void Converter::setSkipLarger(bool v){m_skipLarger=v;QSettings("WebP Studio","WebP Studio").setValue("skipLarger",v);emit settingsChanged();}
void Converter::setExactAlpha(bool v){m_exactAlpha=v;QSettings("WebP Studio","WebP Studio").setValue("exactAlpha",v);emit settingsChanged();}
void Converter::setRecursive(bool v){m_recursive=v;QSettings("WebP Studio","WebP Studio").setValue("recursive",v);emit settingsChanged();}
void Converter::setDark(bool v){if(m_dark==v)return;m_dark=v;QSettings("WebP Studio","WebP Studio").setValue("darkAppearance",v);emit settingsChanged();}
void Converter::setRemoveWhite(bool v){if(m_busy||m_removeWhite==v)return;m_removeWhite=v;QSettings("WebP Studio","WebP Studio").setValue("removeWhite",v);emit settingsChanged();}
void Converter::setWhiteTolerance(int v){if(m_busy)return;m_whiteTolerance=std::clamp(v,0,100);QSettings("WebP Studio","WebP Studio").setValue("whiteTolerance",m_whiteTolerance);emit settingsChanged();}
QString Converter::readableBytes(qint64 bytes) const {double n=bytes;QStringList units={"B","KB","MB","GB"};int i=0;while(n>=1024&&i<3){n/=1024;++i;}return QString::number(n,'f',i?1:0)+" "+units[i];}
void Converter::addUrls(const QList<QUrl> &urls){QStringList paths;for(const auto &u:urls)if(u.isLocalFile())paths<<u.toLocalFile();addFiles(paths);}
void Converter::addFiles(const QStringList &paths){
    if(m_busy)return;
    QStringList candidates; const QSet<QString> formats={"png","jpg","jpeg","bmp","tif","tiff","gif"};
    for(const QString &path:paths){QFileInfo fi(path);if(fi.isDir()){
        QDirIterator it(path, QDir::Files, m_recursive?QDirIterator::Subdirectories:QDirIterator::NoIteratorFlags);
        while(it.hasNext()){QString f=it.next();if(formats.contains(QFileInfo(f).suffix().toLower()))candidates<<f;}
    } else if(fi.isFile() && formats.contains(fi.suffix().toLower())) candidates<<fi.absoluteFilePath();}
    QSet<QString> existing;for(const auto &j:m_jobs)existing.insert(QFileInfo(j.source).canonicalFilePath());
    int added=0;
    for(const auto &path:candidates){QFileInfo fi(path);QString canonical=fi.canonicalFilePath();if(existing.contains(canonical))continue;
        QImageReader reader(path);QSize size=reader.size();if(!size.isValid()||!reader.canRead())continue;
        ImageJob j;j.source=fi.absoluteFilePath();j.name=fi.fileName();j.width=size.width();j.height=size.height();j.inputBytes=fi.size();
        beginInsertRows({},m_jobs.size(),m_jobs.size());m_jobs.push_back(j);endInsertRows();existing.insert(canonical);++added;
    }
    if(added){emit countChanged();refreshSummary();}else emit notice("No new supported images were found");
}
void Converter::removeAt(int row){if(m_busy||row<0||row>=m_jobs.size())return;beginRemoveRows({},row,row);m_jobs.removeAt(row);endRemoveRows();emit countChanged();refreshSummary();}
void Converter::clear(){if(m_busy||m_jobs.isEmpty())return;beginResetModel();m_jobs.clear();endResetModel();emit countChanged();m_progress=0;emit progressChanged();refreshSummary();}
void Converter::setBusy(bool v){m_busy=v;emit busyChanged();}
void Converter::applyResult(int row,qint64 bytes,const QString &status,const QString &error){if(row<0||row>=m_jobs.size())return;auto &j=m_jobs[row];j.outputBytes=bytes;j.status=status;j.error=error;emit dataChanged(index(row),index(row));m_progress=double(row+1)/m_jobs.size();emit progressChanged();refreshSummary();}
void Converter::refreshSummary(){int done=0,skipped=0,failed=0; qint64 original=0,output=0;for(auto &j:m_jobs){if(j.status=="Converted"){++done;original+=j.inputBytes;output+=j.outputBytes;}if(j.status=="Skipped")++skipped;if(j.status=="Failed")++failed;}m_summary=m_jobs.isEmpty()?"Add images to get started":QString("%1 images  ·  %2 converted  ·  %3 skipped  ·  %4 errors").arg(m_jobs.size()).arg(done).arg(skipped).arg(failed);if(done){const qint64 delta=original-output; m_summary+=QString("  ·  %1 %2").arg(readableBytes(qAbs(delta)),delta>=0?"saved":"larger");}emit summaryChanged();}
void Converter::convertAll(){
    if(m_busy||m_jobs.isEmpty())return;
    m_cancelled=false;m_progress=0;emit progressChanged();setBusy(true);
    const auto jobs=m_jobs;const QString folder=m_outputFolder,mode=m_mode;const int quality=m_quality,effort=m_effort;const bool removeWhite=m_removeWhite;const int whiteTolerance=m_whiteTolerance;const bool skip=m_skipLarger&&!removeWhite,exact=m_exactAlpha;
    m_worker.setFuture(QtConcurrent::run([this,jobs,folder,mode,quality,effort,skip,exact,removeWhite,whiteTolerance]{
        for(int i=0;i<jobs.size();++i){if(m_cancelled)break;const auto &job=jobs[i];
            if(job.status=="Converted" && !removeWhite) {QMetaObject::invokeMethod(this,[this,i,job]{applyResult(i,job.outputBytes,job.status,job.error);},Qt::BlockingQueuedConnection);continue;}
            QString destDir=folder.isEmpty()?QFileInfo(job.source).absolutePath():folder;
            QDir().mkpath(destDir);
            QString dest=QDir(destDir).filePath(QFileInfo(job.source).completeBaseName()+".webp");
            // Avoid overwriting unrelated existing outputs; assign deterministic numbered names.
            if(QFileInfo::exists(dest)){int counter=2;const QString base=QFileInfo(job.source).completeBaseName();while(QFileInfo::exists(dest))dest=QDir(destDir).filePath(QString("%1-%2.webp").arg(base).arg(counter++));}
            auto result=encode(job.source,mode,quality,effort,exact,removeWhite,whiteTolerance);
            QString status="Converted",error; qint64 bytes=result.bytes.size();
            if(!result.error.isEmpty()){status="Failed";error=result.error;bytes=0;}
            else if(skip && result.bytes.size()>=job.inputBytes){status="Skipped";error="Output would not be smaller";bytes=0;}
            else {QSaveFile file(dest);if(!file.open(QIODevice::WriteOnly)||file.write(result.bytes)!=result.bytes.size()||!file.commit()) {status="Failed";error="Unable to write output file";bytes=0;file.cancelWriting();}}
            QMetaObject::invokeMethod(this,[this,i,bytes,status,error]{applyResult(i,bytes,status,error);},Qt::BlockingQueuedConnection);
        }
    }));
}
void Converter::cancel(){m_cancelled=true;}
void Converter::revealOutput(){QString path=m_outputFolder;if(path.isEmpty()&&!m_jobs.isEmpty())path=QFileInfo(m_jobs.front().source).absolutePath();if(!path.isEmpty())QDesktopServices::openUrl(QUrl::fromLocalFile(path));}
void Converter::preset(const QString &name){if(name=="Pixel Perfect"){setMode("lossless");setEffort(9);setExactAlpha(true);}else if(name=="Web Optimised"){setMode("near");setEffort(6);setQuality(90);}else if(name=="Smallest File"){setMode("lossy");setEffort(6);setQuality(76);}}
