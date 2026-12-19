#include <QGuiApplication>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQuickStyle>
#include <QIcon>
#include "converter.h"
int main(int argc,char **argv){
    QGuiApplication::setHighDpiScaleFactorRoundingPolicy(Qt::HighDpiScaleFactorRoundingPolicy::PassThrough);
    QGuiApplication app(argc,argv);app.setApplicationName("WebP Studio");app.setOrganizationName("WebP Studio");
    QQuickStyle::setStyle("Basic");
    Converter converter;
    QQmlApplicationEngine engine;
    engine.rootContext()->setContextProperty("converter",&converter);
    engine.loadFromModule("WebPStudio","Main");
    if(engine.rootObjects().isEmpty())return -1;
    return app.exec();
}
