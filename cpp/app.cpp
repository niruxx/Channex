#include "app.h"

#include <QApplication>
#ifdef CHANNEX_WEBENGINE
#include <QtWebEngineQuick/qtwebenginequickglobal.h>
#endif
#include <QIcon>
#include <QMessageBox>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQuickStyle>
#include <QQuickWindow>

#include "channex/src/native.cxx.h"
#include "desktop.h"
#include "images.h"
#ifdef CHANNEX_DEV
#include "dev_driver.h"
#endif

static QString appId() { return QStringLiteral("io.github.niruxx.Channex"); }

int runApp(const QString &version, const QString &url) {
    static int argc = 1;
    static char name[] = "channex";
    static char *argv[] = {name, nullptr};
    // QApplication rather than QGuiApplication: desktops only offer their
    // own file dialogs to it.
#ifdef CHANNEX_WEBENGINE
    QtWebEngineQuick::initialize();
#endif
    QApplication app(argc, argv);
    QApplication::setApplicationName(QStringLiteral("channex"));
    QApplication::setApplicationDisplayName(QStringLiteral("Channex"));
    QApplication::setApplicationVersion(version);
    QApplication::setDesktopFileName(appId());
    QApplication::setWindowIcon(QIcon::fromTheme(appId(), QIcon(QStringLiteral(":/icons/app.svg"))));

    if (Desktop::activateRunningInstance(url.isEmpty() ? QStringList() : QStringList{url}))
        return 0;

    // The unstyled base: every control Channex shows is its own.
    QQuickStyle::setStyle(QStringLiteral("Basic"));
    QQuickWindow::setTextRenderType(QQuickWindow::NativeTextRendering);

    const QString problem = start_backend();
    if (!problem.isEmpty()) {
        fprintf(stderr, "channex: couldn't start: %s\n", qPrintable(problem));
        QMessageBox::critical(nullptr, QStringLiteral("Channex"),
                              QCoreApplication::translate("main", "Channex couldn't start.\n\n%1").arg(problem));
        return 1;
    }
    Desktop::instance()->listenForInstances();

    QQmlApplicationEngine engine;
    engine.addImageProvider(QStringLiteral("remote"), new RemoteImageProvider);
    engine.addImageProvider(QStringLiteral("media"), new MediaImageProvider);
    engine.addImageProvider(QStringLiteral("icon"), new IconProvider);
    QVariantMap initial{{QStringLiteral("startUrl"), url}};
#ifdef CHANNEX_WEBENGINE
    initial.insert(QStringLiteral("webAvailable"), true);
#endif
    engine.setInitialProperties(initial);
    QObject::connect(
        &engine, &QQmlApplicationEngine::objectCreationFailed, &app, [] { QCoreApplication::exit(1); },
        Qt::QueuedConnection);
    engine.loadFromModule("io.github.niruxx.Channex", "Main");
#ifdef CHANNEX_DEV
    DevDriver::attach(&engine);
#endif
    const int code = QApplication::exec();
    stop_backend();
    // Background threads may still be delivering images or reading video.
    // Everything is saved by now, so leave without racing them through the
    // destructors.
    fflush(nullptr);
    std::_Exit(code);
}
