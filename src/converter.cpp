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
#include <thread>
#include <mutex>
#include <vector>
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
    connect(&m_worker,&QFutureWatcher<void>::finished,this,[this]{
        setBusy(false); refreshSummary();
        emit notice(m_cancelled?"Conversion stopped":"Conversion finished");
    });
    connect(&m_importWorker,&QFutureWatcher<QVector<ImageJob>>::finished,this,[this]{
        const auto jobs=m_importWorker.result();
        if (!m_cancelled && !jobs.isEmpty()) {
            const int first=m_jobs.size();
            beginInsertRows({},first,first+jobs.size()-1);
            m_jobs.append(jobs);
            endInsertRows();
            emit countChanged();
            refreshSummary();
        }
        m_importing=false;
        setBusy(false);
        if(m_cancelled) emit notice("Import cancelled");
        else if(jobs.isEmpty()) emit notice("No new supported images were found");
    });
}
Converter::~Converter(){ m_cancelled=true; while(m_worker.isRunning() || m_importWorker.isRunning()){ QCoreApplication::processEvents(QEventLoop::AllEvents,50); QThread::msleep(5); } }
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
void Converter::setMode(const QString &v){if(v!="lossless"&&v!="near"&&v!="lossy")return;if(m_mode==v)return;m_mode=v;QSettings("WebP Studio","WebP Studio").setValue("mode",v);emit settingsChanged();}
void Converter::setQuality(int v){v=std::clamp(v,0,100);if(m_quality==v)return;m_quality=v;QSettings("WebP Studio","WebP Studio").setValue("quality",m_quality);emit settingsChanged();}
void Converter::setEffort(int v){v=std::clamp(v,0,9);if(m_effort==v)return;m_effort=v;QSettings("WebP Studio","WebP Studio").setValue("effort",m_effort);emit settingsChanged();}
void Converter::setSkipLarger(bool v){if(m_skipLarger==v)return;m_skipLarger=v;QSettings("WebP Studio","WebP Studio").setValue("skipLarger",v);emit settingsChanged();}
void Converter::setExactAlpha(bool v){if(m_exactAlpha==v)return;m_exactAlpha=v;QSettings("WebP Studio","WebP Studio").setValue("exactAlpha",v);emit settingsChanged();}
void Converter::setRecursive(bool v){if(m_recursive==v)return;m_recursive=v;QSettings("WebP Studio","WebP Studio").setValue("recursive",v);emit settingsChanged();}
void Converter::setDark(bool v){if(m_dark==v)return;m_dark=v;QSettings("WebP Studio","WebP Studio").setValue("darkAppearance",v);emit settingsChanged();}
void Converter::setRemoveWhite(bool v){if(m_busy||m_removeWhite==v)return;m_removeWhite=v;QSettings("WebP Studio","WebP Studio").setValue("removeWhite",v);emit settingsChanged();}
void Converter::setWhiteTolerance(int v){if(m_busy)return;v=std::clamp(v,0,100);if(m_whiteTolerance==v)return;m_whiteTolerance=v;QSettings("WebP Studio","WebP Studio").setValue("whiteTolerance",m_whiteTolerance);emit settingsChanged();}
QString Converter::readableBytes(qint64 bytes) const {double n=bytes;QStringList units={"B","KB","MB","GB"};int i=0;while(n>=1024&&i<3){n/=1024;++i;}return QString::number(n,'f',i?1:0)+" "+units[i];}
void Converter::addUrls(const QList<QUrl> &urls){QStringList paths;for(const auto &u:urls)if(u.isLocalFile())paths<<u.toLocalFile();addFiles(paths);}
void Converter::addFiles(const QStringList &paths){
    if(m_busy || paths.isEmpty()) return;
    QSet<QString> existing;
    for(const auto &job:m_jobs) existing.insert(job.canonical);
    const bool recursive=m_recursive;
    m_cancelled=false;
    m_importing=true;
    setBusy(true);
    m_importWorker.setFuture(QtConcurrent::run([this,paths,recursive,existing]() mutable {
        QVector<ImageJob> result;
        const QSet<QString> formats={"png","jpg","jpeg","bmp","tif","tiff","gif"};
        auto inspect=[&](const QString &path){
            if(m_cancelled) return;
            QFileInfo fi(path);
            if(!fi.isFile() || !formats.contains(fi.suffix().toLower())) return;
            const QString canonical=fi.canonicalFilePath();
            if(canonical.isEmpty() || existing.contains(canonical)) return;
            QImageReader reader(path);
            const QSize size=reader.size();
            if(!size.isValid() || !reader.canRead()) return;
            ImageJob job;
            job.source=fi.absoluteFilePath(); job.canonical=canonical; job.name=fi.fileName();
            job.width=size.width(); job.height=size.height(); job.inputBytes=fi.size();
            result.append(job); existing.insert(canonical);
        };
        for(const auto &path:paths){
            if(m_cancelled) break;
            if(QFileInfo(path).isDir()){
                QDirIterator it(path,QDir::Files,recursive?QDirIterator::Subdirectories:QDirIterator::NoIteratorFlags);
                while(!m_cancelled && it.hasNext()) inspect(it.next());
            } else inspect(path);
        }
        return result;
    }));
}
void Converter::trackJob(const ImageJob &job,int direction){
    if(job.status=="Converted"){
        m_done+=direction;
        m_convertedInput+=direction*job.inputBytes;
        m_convertedOutput+=direction*job.outputBytes;
    } else if(job.status=="Skipped") m_skipped+=direction;
    else if(job.status=="Failed") m_failed+=direction;
}
void Converter::removeAt(int row){
    if(m_busy||row<0||row>=m_jobs.size())return;
    trackJob(m_jobs[row],-1);
    beginRemoveRows({},row,row);m_jobs.removeAt(row);endRemoveRows();
    emit countChanged();refreshSummary();
}
void Converter::clear(){
    if(m_busy||m_jobs.isEmpty())return;
    beginResetModel();m_jobs.clear();endResetModel();
    m_done=m_skipped=m_failed=m_processed=0;
    m_convertedInput=m_convertedOutput=0;
    emit countChanged();m_progress=0;emit progressChanged();refreshSummary();
}
void Converter::setBusy(bool v){m_busy=v;emit busyChanged();}
void Converter::applyResult(int row,qint64 bytes,const QString &status,const QString &error){
    if(row<0||row>=m_jobs.size())return;
    auto &j=m_jobs[row];
    trackJob(j,-1);
    j.outputBytes=bytes;j.status=status;j.error=error;
    trackJob(j,1);
    emit dataChanged(index(row),index(row),{OutputRole,StatusRole,ErrorRole});
    m_progress=double(++m_processed)/m_jobs.size();emit progressChanged();
    refreshSummary();
}
void Converter::refreshSummary(){
    m_summary=m_jobs.isEmpty()?"Add images to get started":
        QString("%1 images  ·  %2 converted  ·  %3 skipped  ·  %4 errors")
            .arg(m_jobs.size()).arg(m_done).arg(m_skipped).arg(m_failed);
    if(m_done){
        const qint64 delta=m_convertedInput-m_convertedOutput;
        m_summary+=QString("  ·  %1 %2").arg(readableBytes(qAbs(delta)),delta>=0?"saved":"larger");
    }
    emit summaryChanged();
}
void Converter::convertAll(){
    if(m_busy||m_jobs.isEmpty())return;
    m_cancelled=false;m_processed=0;m_progress=0;emit progressChanged();setBusy(true);
    const auto jobs=m_jobs;
    const QString folder=m_outputFolder,mode=m_mode;
    const int quality=m_quality,effort=m_effort,whiteTolerance=m_whiteTolerance;
    const bool removeWhite=m_removeWhite,skip=m_skipLarger&&!removeWhite,exact=m_exactAlpha;
    // Large source images can need several full RGBA copies; use one worker for them.
    bool large=false;
    for(const auto &job:jobs) if(qint64(job.width)*job.height>16000000) {large=true;break;}
    const int workers=large?1:std::max(1,std::min({2,QThread::idealThreadCount()/2,int(jobs.size())}));
    m_worker.setFuture(QtConcurrent::run([this,jobs,folder,mode,quality,effort,skip,exact,removeWhite,whiteTolerance,workers]{
        std::atomic_int next{0};
        std::mutex outputMutex;
        auto work=[&]{
            while(!m_cancelled){
                const int i=next.fetch_add(1);
                if(i>=jobs.size())break;
                const auto &job=jobs[i];
                QString status="Converted",error;
                qint64 bytes=0;
                if(job.status=="Converted" && !removeWhite){
                    status=job.status;error=job.error;bytes=job.outputBytes;
                } else {
                    auto result=encode(job.source,mode,quality,effort,exact,removeWhite,whiteTolerance);
                    bytes=result.bytes.size();
                    if(!result.error.isEmpty()){status="Failed";error=result.error;bytes=0;}
                    else if(skip && result.bytes.size()>=job.inputBytes){status="Skipped";error="Output would not be smaller";bytes=0;}
                    else {
                        // Only the destination selection/write is serialized; concurrent encodes
                        // cannot choose the same output name, even for matching source basenames.
                        const std::lock_guard<std::mutex> lock(outputMutex);
                        const QString destDir=folder.isEmpty()?QFileInfo(job.source).absolutePath():folder;
                        QDir().mkpath(destDir);
                        const QString base=QFileInfo(job.source).completeBaseName();
                        QString dest=QDir(destDir).filePath(base+".webp");
                        int counter=2;
                        while(QFileInfo::exists(dest)) dest=QDir(destDir).filePath(QString("%1-%2.webp").arg(base).arg(counter++));
                        QSaveFile file(dest);
                        if(!file.open(QIODevice::WriteOnly)||file.write(result.bytes)!=result.bytes.size()||!file.commit()){
                            status="Failed";error="Unable to write output file";bytes=0;file.cancelWriting();
                        }
                    }
                }
                QMetaObject::invokeMethod(this,[this,i,bytes,status,error]{applyResult(i,bytes,status,error);},Qt::BlockingQueuedConnection);
            }
        };
        std::vector<std::thread> threads;
        for(int i=1;i<workers;++i) threads.emplace_back(work);
        work();
        for(auto &thread:threads) thread.join();
    }));
}
void Converter::cancel(){m_cancelled=true;}
void Converter::revealOutput(){QString path=m_outputFolder;if(path.isEmpty()&&!m_jobs.isEmpty())path=QFileInfo(m_jobs.front().source).absolutePath();if(!path.isEmpty())QDesktopServices::openUrl(QUrl::fromLocalFile(path));}
void Converter::preset(const QString &name){if(name=="Pixel Perfect"){setMode("lossless");setEffort(9);setExactAlpha(true);}else if(name=="Web Optimised"){setMode("near");setEffort(6);setQuality(90);}else if(name=="Smallest File"){setMode("lossy");setEffort(6);setQuality(76);}}
