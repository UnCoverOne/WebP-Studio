#include <QGuiApplication>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQuickStyle>
#include <QIcon>
#include <QQuickWindow>
#include <QTimer>
#include <QImage>
#include <QFont>
#include "converter.h"
int main(int argc,char **argv){
    QGuiApplication::setHighDpiScaleFactorRoundingPolicy(Qt::HighDpiScaleFactorRoundingPolicy::PassThrough);
    QGuiApplication app(argc,argv);app.setApplicationName("WebP Studio");app.setOrganizationName("WebP Studio");
    app.setFont(QFont("Segoe UI", 10));
    QQuickWindow::setTextRenderType(QQuickWindow::NativeTextRendering);
    QQuickStyle::setStyle("Basic");
    Converter converter;
    QQmlApplicationEngine engine;
    engine.rootContext()->setContextProperty("converter",&converter);
    engine.loadFromModule("WebPStudio","Main");
    if(engine.rootObjects().isEmpty())return -1;
    if(app.arguments().contains("--screenshot")){
        QTimer::singleShot(1800,&app,[&app,&engine]{
            auto *window=qobject_cast<QQuickWindow*>(engine.rootObjects().first());
            if(!window){app.exit(3);return;}
            auto captured=window->grabWindow();
            if(captured.isNull() || !captured.save("WebPStudio-preview.png")){app.exit(4);return;}
            app.exit(0);
        });
    }
    return app.exec();
}
