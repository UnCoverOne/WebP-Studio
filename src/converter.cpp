#include "converter.h"
#include <QFileInfo>
#include <QDir>
#include <QDirIterator>
#include <QImageReader>
#include <QImage>
#include <QFile>
#include <QTemporaryFile>
#include <QDesktopServices>
#include <QSettings>
#include <QThread>
#include <QFuture>
#include <QtConcurrent/QtConcurrentRun>
#include <QSet>
#include <algorithm>
#include <thread>
#include <mutex>
#include <vector>
#include <list>
#include <condition_variable>
#include <chrono>
#include <limits>
#include <cstring>
#include <new>
#include <system_error>
#if defined(Q_OS_WIN)
#ifndef NOMINMAX
#define NOMINMAX
#endif
#include <windows.h>
#elif defined(Q_OS_LINUX)
#include <unistd.h>
#endif
#include <webp/encode.h>
#include <webp/decode.h>

namespace {
struct Encoded { QByteArray bytes; QString error; };
constexpr qint64 MiB = 1024LL * 1024;
qint64 availableMemory() {
#if defined(Q_OS_WIN)
    MEMORYSTATUSEX stats{};
    stats.dwLength=sizeof(stats);
    if(GlobalMemoryStatusEx(&stats)) return qint64(stats.ullAvailPhys);
#elif defined(Q_OS_LINUX)
    const long pages=sysconf(_SC_AVPHYS_PAGES), pageSize=sysconf(_SC_PAGESIZE);
    if(pages>0 && pageSize>0) return qint64(pages)*pageSize;
#endif
    return 1024*MiB; // conservative fallback if OS memory information is unavailable
}
struct ResourcePolicy {
    int workers;
    int memoryPercent;
    qint64 ceiling;
    bool internalThreads;
};
ResourcePolicy resourcePolicy(const QString &profile,int jobs) {
    const int cores=std::max(1,QThread::idealThreadCount());
    int workers=1, percent=20; qint64 ceiling=1024*MiB;
    if(profile=="maximum") { workers=std::min(24,cores);percent=65;ceiling=8192*MiB; }
    else if(profile=="balanced") { workers=std::min(12,std::max(1,cores-std::max(1,cores/4)));percent=45;ceiling=4096*MiB; }
    else workers=std::max(1,std::min(2,cores/4));
    workers=std::max(1,std::min(workers,jobs));
    return {workers,percent,ceiling,workers==1 && cores>1 && profile!="eco"};
}
qint64 memoryEstimate(const ImageJob &job,const QString &mode,int effort,bool removeWhite,bool verify) {
    // Includes decoded image(s), encoder workspace, compressed output and optional verification.
    // High effort uses more encoder scratch memory; this is a conservative admission estimate,
    // not a hard cap on libwebp's internal allocations.
    if(job.width>WEBP_MAX_DIMENSION || job.height>WEBP_MAX_DIMENSION) return 32*MiB;
    const qint64 pixels=std::max<qint64>(1,qint64(job.width)*job.height);
    const qint64 bytesPerPixel=(mode=="lossy"?28:44)+(effort>=7?20:0)+(removeWhite?12:0)+(verify&&mode=="lossless"?4:0);
    return 32*MiB+pixels*bytesPerPixel;
}
int appendEncoded(const uint8_t *data,size_t size,const WebPPicture *picture) {
    auto &buffer=*static_cast<QByteArray*>(picture->custom_ptr);
    if(size>size_t(std::numeric_limits<qsizetype>::max()-buffer.size())) return 0;
    try { buffer.append(reinterpret_cast<const char*>(data),qsizetype(size)); }
    catch(...) { return 0; }
    return 1;
}
// Flood only border-connected near-white pixels; preserve enclosed white details.
void removeWhiteBackground(QImage &image, int tolerance) {
    const int w=image.width(), h=image.height();
    const int threshold=255-std::clamp(tolerance,0,100);
    if(w<=0 || h<=0) return;
    // Flood entire horizontal runs instead of queuing an index for each pixel.
    // Alpha zero remains a barrier exactly as in the original four-connected flood.
    struct Span { int y,left,right; };
    std::vector<Span> stack;
    auto eligible=[&](const uchar *p){return p[3]!=0 && std::min({p[0],p[1],p[2]})>=threshold;};
    auto mark=[&](int x,int y){
        uchar *line=image.scanLine(y);
        if(!eligible(line+4*x)) return;
        int left=x,right=x;
        while(left>0 && eligible(line+4*(left-1))) --left;
        while(right+1<w && eligible(line+4*(right+1))) ++right;
        for(int i=left;i<=right;++i) line[4*i+3]=0;
        stack.push_back({y,left,right});
    };
    auto flood=[&](int x,int y){
        mark(x,y);
        while(!stack.empty()){
            const Span span=stack.back();stack.pop_back();
            for(int dy:{-1,1}){
                const int nextY=span.y+dy;
                if(nextY<0 || nextY>=h) continue;
                for(int i=span.left;i<=span.right;++i) mark(i,nextY);
            }
        }
    };
    for(int x=0;x<w;++x){flood(x,0);if(h>1)flood(x,h-1);}
    for(int y=1;y<h-1;++y){flood(0,y);if(w>1)flood(w-1,y);}
}
Encoded encode(const QString &source, const QString &mode, int quality, int effort, bool exactAlpha, bool removeWhite, int whiteTolerance, bool verify, bool internalThreads, qint64 verifyBelow) {
    QImageReader reader(source);
    reader.setAutoTransform(true);
    const QSize sourceSize=reader.size();
    if(sourceSize.width()>WEBP_MAX_DIMENSION || sourceSize.height()>WEBP_MAX_DIMENSION)
        return {{}, "Image exceeds the WebP maximum dimension of 16383 pixels"};
    QImage image=reader.read();
    if (image.isNull()) return {{}, "Unable to read image: " + reader.errorString()};
    // WebP is 8-bit per channel; never silently truncate a high-bit-depth source.
    if (image.format()==QImage::Format_RGBA64 || image.format()==QImage::Format_RGBA64_Premultiplied || image.format()==QImage::Format_RGBX64)
        return {{}, "16-bit/channel input is unsupported for pixel-perfect conversion"};
    image.convertTo(QImage::Format_RGBA8888);
    if(image.isNull()) return {{}, "Unable to allocate RGBA image"};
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
    config.thread_level=internalThreads?1:0;
    if (!WebPValidateConfig(&config)) return {{}, "Invalid encoder settings"};
    WebPPicture picture;
    if (!WebPPictureInit(&picture)) return {{}, "libwebp picture ABI mismatch"};
    picture.width=image.width(); picture.height=image.height();
    picture.use_argb=(mode=="lossy")?0:1;
    if (!WebPPictureImportRGBA(&picture, image.constBits(), static_cast<int>(image.bytesPerLine()))) {
        WebPPictureFree(&picture); return {{}, "Unable to import pixel data"};
    }
    // Write directly to the returned QByteArray rather than copying the complete
    // output from a separate WebPMemoryWriter buffer.
    QByteArray result;
    picture.writer=appendEncoded;
    picture.custom_ptr=&result;
    const bool success=WebPEncode(&config,&picture);
    const int code=static_cast<int>(picture.error_code);
    WebPPictureFree(&picture);
    if (!success) return {{}, QString("WebP encoding failed (%1)").arg(code)};
    // For true lossless encoding verify every stored RGBA byte with libwebp's independent decoder.
    if (mode=="lossless" && verify && (verifyBelow<0 || result.size()<verifyBelow)) {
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
            if(exactAlpha) { mismatch=std::memcmp(original,actual,size_t(stride))!=0; continue; }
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
    m_effort=std::clamp(settings.value("effort",5).toInt(),0,9);
    m_verifyLossless=settings.value("verifyLossless",true).toBool();
    m_performanceMode=settings.value("performanceMode","balanced").toString();
    if(m_performanceMode!="eco"&&m_performanceMode!="balanced"&&m_performanceMode!="maximum")m_performanceMode="balanced";
    m_resultTimer.setInterval(80);
    connect(&m_resultTimer,&QTimer::timeout,this,&Converter::flushResults);
    m_skipLarger=settings.value("skipLarger",true).toBool();
    m_exactAlpha=settings.value("exactAlpha",true).toBool();
    m_dark=settings.value("darkAppearance",true).toBool();
    m_removeWhite=settings.value("removeWhite",false).toBool();
    m_whiteTolerance=std::clamp(settings.value("whiteTolerance",20).toInt(),0,100);
    m_recursive=settings.value("recursive",true).toBool();
    connect(&m_worker,&QFutureWatcher<void>::finished,this,[this]{
        m_resultTimer.stop();flushResults();setBusy(false);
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
Converter::~Converter(){ m_cancelled=true; m_resultTimer.stop(); m_worker.waitForFinished(); m_importWorker.waitForFinished(); }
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
void Converter::setPerformanceMode(const QString &v){
    if(m_busy||m_performanceMode==v||(v!="eco"&&v!="balanced"&&v!="maximum"))return;
    m_performanceMode=v;QSettings("WebP Studio","WebP Studio").setValue("performanceMode",v);emit settingsChanged();
}
void Converter::setVerifyLossless(bool v){
    if(m_busy||m_verifyLossless==v)return;
    m_verifyLossless=v;QSettings("WebP Studio","WebP Studio").setValue("verifyLossless",v);emit settingsChanged();
}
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
void Converter::flushResults(){
    QVector<ConversionResult> results;
    { const std::lock_guard<std::mutex> lock(m_resultsMutex); results.swap(m_pendingResults); }
    if(results.isEmpty())return;
    std::sort(results.begin(),results.end(),[](const auto &a,const auto &b){return a.row<b.row;});
    int first=-1,last=-1,processed=0;
    for(const auto &result:results){
        if(result.row<0||result.row>=m_jobs.size())continue;
        auto &job=m_jobs[result.row];
        trackJob(job,-1);
        job.outputBytes=result.outputBytes;job.status=result.status;job.error=result.error;
        trackJob(job,1);
        if(first>=0 && result.row!=last+1){
            emit dataChanged(index(first),index(last),{OutputRole,StatusRole,ErrorRole});
            first=-1;
        }
        if(first<0)first=result.row;
        last=result.row;++processed;
    }
    if(first>=0)emit dataChanged(index(first),index(last),{OutputRole,StatusRole,ErrorRole});
    m_processed+=processed;
    m_progress=m_jobs.isEmpty()?0.0:double(m_processed)/m_jobs.size();
    emit progressChanged();refreshSummary();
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
    const bool removeWhite=m_removeWhite,skip=m_skipLarger&&!removeWhite,exact=m_exactAlpha,verify=m_verifyLossless;
    const ResourcePolicy policy=resourcePolicy(m_performanceMode,int(jobs.size()));
    m_resultTimer.start();
    m_worker.setFuture(QtConcurrent::run([this,jobs,folder,mode,quality,effort,skip,exact,removeWhite,whiteTolerance,verify,policy]{
        QVector<qint64> estimates; estimates.reserve(jobs.size());
        std::list<int> pending;
        for(int i=0;i<jobs.size();++i){
            estimates.append(jobs[i].status=="Converted"&&!removeWhite?0:memoryEstimate(jobs[i],mode,effort,removeWhite,verify));
            pending.push_back(i);
        }
        const qint64 initialBudget=std::max(64*MiB,std::min(policy.ceiling,availableMemory()*policy.memoryPercent/100));
        std::mutex schedulerMutex,outputMutex;
        std::condition_variable changed;
        qint64 reserved=0;
        int running=0;
        QSet<QString> reservedPaths;
        // A temporary file in the destination directory permits simultaneous writes;
        // QFile::rename refuses an existing destination, including an external collision.
        auto writeOutput=[&](const ImageJob &job,const QByteArray &bytes)->QString {
            const QString dir=folder.isEmpty()?QFileInfo(job.source).absolutePath():QDir(folder).absolutePath();
            if(!QDir().mkpath(dir))return "Unable to create output folder";
            QTemporaryFile temp(QDir(dir).filePath(".webpstudio-XXXXXX"));
            if(!temp.open()||temp.write(bytes)!=bytes.size()||!temp.flush())return "Unable to write output file";
            temp.close();
            const QString base=QFileInfo(job.source).completeBaseName();
            int suffix=1;
            for(;;){
                QString dest,key;
                {
                    const std::lock_guard<std::mutex> lock(outputMutex);
                    do {
                        const QString name=suffix==1?base+".webp":QString("%1-%2.webp").arg(base).arg(suffix);
                        ++suffix;
                        dest=QDir(dir).filePath(name);
                        key=QDir::cleanPath(dest);
#if defined(Q_OS_WIN)
                        key=key.toCaseFolded();
#endif
                    } while(reservedPaths.contains(key)||QFileInfo::exists(dest));
                    reservedPaths.insert(key);
                }
                const bool renamed=temp.rename(dest);
                const bool collision=!renamed&&QFileInfo::exists(dest);
                { const std::lock_guard<std::mutex> lock(outputMutex); reservedPaths.remove(key); }
                if(renamed){temp.setAutoRemove(false);return {};}
                if(!collision)return "Unable to finalize output file: "+temp.errorString();
            }
        };
        auto worker=[&]{
            while(true){
                int i=-1;
                {
                    std::unique_lock<std::mutex> lock(schedulerMutex);
                    while(!m_cancelled && !pending.empty()){
                        // Re-evaluate free RAM at admission time. Outstanding reservations
                        // account for active jobs whose allocations may not yet be resident.
                        const qint64 budget=std::max(64*MiB,std::min(initialBudget,availableMemory()*policy.memoryPercent/100+reserved));
                        auto fit=pending.begin();
                        if(running>0)
                            fit=std::find_if(pending.begin(),pending.end(),[&](int j){return estimates[j]<=budget-reserved;});
                        // Permit one oversized job on its own rather than stalling the queue.
                        if(fit!=pending.end()){
                            i=*fit;pending.erase(fit);reserved+=estimates[i];++running;break;
                        }
                        changed.wait_for(lock,std::chrono::milliseconds(100));
                    }
                }
                if(i<0)break;
                const auto &job=jobs[i];
                QString status="Converted",error;
                qint64 bytes=0;
                try {
                    if(job.status=="Converted" && !removeWhite){
                        status=job.status;error=job.error;bytes=job.outputBytes;
                    } else {
                        auto result=encode(job.source,mode,quality,effort,exact,removeWhite,whiteTolerance,verify,policy.internalThreads,skip?job.inputBytes:-1);
                        bytes=result.bytes.size();
                        if(!result.error.isEmpty()){status="Failed";error=result.error;bytes=0;}
                        else if(skip && bytes>=job.inputBytes){status="Skipped";error="Output would not be smaller";bytes=0;}
                        else {
                            error=writeOutput(job,result.bytes);
                            if(!error.isEmpty()){status="Failed";bytes=0;}
                        }
                    }
                } catch(const std::bad_alloc &) {status="Failed";error="Insufficient memory for this image";bytes=0;}
                catch(...) {status="Failed";error="Unexpected conversion error";bytes=0;}
                { const std::lock_guard<std::mutex> lock(m_resultsMutex);m_pendingResults.append({i,bytes,status,error}); }
                { const std::lock_guard<std::mutex> lock(schedulerMutex);reserved-=estimates[i];--running; }
                changed.notify_all();
            }
        };
        std::vector<std::thread> threads;
        threads.reserve(policy.workers-1);
        // If a system cannot create all requested threads, use those already started.
        for(int i=1;i<policy.workers;++i){try{threads.emplace_back(worker);}catch(const std::system_error&){break;}}
        worker();
        for(auto &thread:threads)thread.join();
    }));
}
void Converter::cancel(){m_cancelled=true;}
void Converter::revealOutput(){QString path=m_outputFolder;if(path.isEmpty()&&!m_jobs.isEmpty())path=QFileInfo(m_jobs.front().source).absolutePath();if(!path.isEmpty())QDesktopServices::openUrl(QUrl::fromLocalFile(path));}
void Converter::preset(const QString &name){
    if(m_busy)return;
    if(name=="Fast"||name=="Balanced"||name=="Optimized"||name=="Maximum compression"||name=="Pixel Perfect"){
        setMode("lossless");
        setEffort(name=="Fast"?2:name=="Optimized"?7:name=="Maximum compression"?9:5);
        setExactAlpha(true);
    }else if(name=="Web Optimised"){setMode("near");setEffort(6);setQuality(90);}
    else if(name=="Smallest File"){setMode("lossy");setEffort(6);setQuality(76);}
}
