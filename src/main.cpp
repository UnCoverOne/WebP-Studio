#include <QGuiApplication>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQuickStyle>
#include <QIcon>
#include <QQuickWindow>
#include <QTimer>
#include <QImage>
#include <QFont>
#include <QDebug>
#include <QByteArray>
#include <cstdio>
#include <cstring>
#include <mutex>
#include "converter.h"
namespace {
std::mutex smokeLogMutex;
void smokeMessageHandler(QtMsgType type,const QMessageLogContext &context,const QString &message){
    const std::lock_guard<std::mutex> lock(smokeLogMutex);
    (void)context;
    const QByteArray text=message.toUtf8();
    if(FILE *log=std::fopen("WebPStudio-smoke.log","ab")){
        std::fwrite(text.constData(),1,size_t(text.size()),log);
        std::fputc('\n',log);std::fclose(log);
    }
    if(type==QtFatalMsg)std::fflush(stderr);
}
}
int main(int argc,char **argv){
    bool screenshot=false;
    for(int i=1;i<argc;++i)if(std::strcmp(argv[i],"--screenshot")==0)screenshot=true;
    if(screenshot){
        if(FILE *log=std::fopen("WebPStudio-smoke.log","wb"))std::fclose(log);
        qInstallMessageHandler(smokeMessageHandler);
    }
    QGuiApplication::setHighDpiScaleFactorRoundingPolicy(Qt::HighDpiScaleFactorRoundingPolicy::PassThrough);
    if(screenshot)qInfo("Initializing Qt application");
    QGuiApplication app(argc,argv);app.setApplicationName("WebP Studio");app.setOrganizationName("WebP Studio");
    app.setFont(QFont("Segoe UI", 10));
    QQuickWindow::setTextRenderType(QQuickWindow::NativeTextRendering);
    QQuickStyle::setStyle("Basic");
    if(screenshot)qInfo("Initializing conversion backend");
    Converter converter;
    QQmlApplicationEngine engine;
    engine.rootContext()->setContextProperty("converter",&converter);
    if(screenshot)qInfo("Loading WebP Studio QML");
    engine.loadFromModule("WebPStudio","Main");
    if(engine.rootObjects().isEmpty()){qCritical("WebP Studio QML root could not be created");return -1;}
    if(screenshot){
        qInfo("QML root loaded; entering render loop");
        QTimer::singleShot(1800,&app,[&app,&engine]{
            auto *window=qobject_cast<QQuickWindow*>(engine.rootObjects().first());
            if(!window){app.exit(3);return;}
            qInfo("Capturing startup screenshot");
            auto captured=window->grabWindow();
            if(captured.isNull() || !captured.save("WebPStudio-preview.png")){app.exit(4);return;}
            qInfo("Startup screenshot saved");
            app.exit(0);
        });
    }
    return app.exec();
}
