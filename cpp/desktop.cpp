#include "desktop.h"

#include <QClipboard>
#include <QDBusConnection>
#include <QDBusConnectionInterface>
#include <QDBusMessage>
#include <QDBusPendingCallWatcher>
#include <QDBusPendingReply>
#include <QDBusVariant>
#include <QDesktopServices>
#include <QDir>
#include <QFile>
#include <QGuiApplication>
#include <QStyleHints>
#include <QUrl>
#if QT_VERSION >= QT_VERSION_CHECK(6, 12, 0)
#include <QAccessibilityHints>
#endif

static const QString kService = QStringLiteral("io.github.niruxx.Channex");
static const QString kPath = QStringLiteral("/io/github/niruxx/Channex");
static const QString kInterface = QStringLiteral("org.freedesktop.Application");
static const QString kPortal = QStringLiteral("org.freedesktop.portal.Desktop");
static const QString kPortalPath = QStringLiteral("/org/freedesktop/portal/desktop");

Desktop::Desktop(QObject *parent) : QObject(parent) {
#if QT_VERSION >= QT_VERSION_CHECK(6, 12, 0)
    const auto *hints = QGuiApplication::styleHints()->accessibility();
    const auto update = [this, hints] {
        if (hints->motionPreference() == Qt::MotionPreference::ReducedMotion)
            setReduceMotion(true);
        else
            readPortalMotion();
    };
    connect(hints, &QAccessibilityHints::motionPreferenceChanged, this, update);
    update();
#else
    readPortalMotion();
#endif
}

Desktop *Desktop::instance() {
    static auto *desktop = new Desktop(qApp);
    return desktop;
}

Desktop *Desktop::create(QQmlEngine *, QJSEngine *) {
    QJSEngine::setObjectOwnership(instance(), QJSEngine::CppOwnership);
    return instance();
}

void Desktop::setReduceMotion(bool reduce) {
    if (m_reduceMotion != reduce) {
        m_reduceMotion = reduce;
        Q_EMIT reduceMotionChanged();
    }
}

/// Asks the settings portal, in the spellings GNOME and Plasma use.
void Desktop::readPortalMotion() {
    struct Key {
        const char *group;
        const char *name;
        bool (*reduced)(const QVariant &);
    };
    static const Key keys[] = {
        {"org.freedesktop.appearance", "reduced-motion", [](const QVariant &v) { return v.toUInt() == 1; }},
        {"org.gnome.desktop.interface", "enable-animations", [](const QVariant &v) { return !v.toBool(); }},
        {"org.kde.kdeglobals.KDE", "AnimationDurationFactor",
         [](const QVariant &v) { return v.toString() == QLatin1String("0"); }},
    };
    for (const Key &key : keys) {
        QDBusMessage call = QDBusMessage::createMethodCall(
            kPortal, kPortalPath, QStringLiteral("org.freedesktop.portal.Settings"), QStringLiteral("ReadOne"));
        call << QString::fromLatin1(key.group) << QString::fromLatin1(key.name);
        auto *watcher = new QDBusPendingCallWatcher(QDBusConnection::sessionBus().asyncCall(call, 2000), this);
        connect(watcher, &QDBusPendingCallWatcher::finished, this, [this, watcher, key] {
            const QDBusPendingReply<QDBusVariant> reply = *watcher;
            if (reply.isValid() && key.reduced(reply.value().variant()))
                setReduceMotion(true);
            watcher->deleteLater();
        });
    }
}

bool Desktop::openUrl(const QString &address) {
    const QUrl url(address);
    static const QStringList allowed{QStringLiteral("http"), QStringLiteral("https"), QStringLiteral("mailto")};
    return allowed.contains(url.scheme()) && QDesktopServices::openUrl(url);
}

bool Desktop::openFolder(const QString &path) {
    return QDir(path).exists() && QDesktopServices::openUrl(QUrl::fromLocalFile(path));
}

void Desktop::copy(const QString &text) { QGuiApplication::clipboard()->setText(text); }

void Desktop::notify(const QString &title, const QString &body) {
    if (QFile::exists(QStringLiteral("/.flatpak-info"))) {
        QDBusMessage call =
            QDBusMessage::createMethodCall(kPortal, kPortalPath, QStringLiteral("org.freedesktop.portal.Notification"),
                                           QStringLiteral("AddNotification"));
        call << QStringLiteral("downloads")
             << QVariantMap{{QStringLiteral("title"), title}, {QStringLiteral("body"), body}};
        QDBusConnection::sessionBus().asyncCall(call);
        return;
    }
    QDBusMessage call = QDBusMessage::createMethodCall(
        QStringLiteral("org.freedesktop.Notifications"), QStringLiteral("/org/freedesktop/Notifications"),
        QStringLiteral("org.freedesktop.Notifications"), QStringLiteral("Notify"));
    // Servers may render markup in the body; ours is plain text.
    call << QStringLiteral("Channex") << 0U << kService << title << body.toHtmlEscaped() << QStringList()
         << QVariantMap{{QStringLiteral("desktop-entry"), kService}} << -1;
    QDBusConnection::sessionBus().asyncCall(call);
}

bool Desktop::activateRunningInstance(const QStringList &urls) {
    QDBusConnection bus = QDBusConnection::sessionBus();
    if (!bus.isConnected() || !bus.interface()->isServiceRegistered(kService))
        return false;
    QVariantMap data;
    // Passes on this launch's right to take focus.
    const QString token = qEnvironmentVariable("XDG_ACTIVATION_TOKEN");
    if (!token.isEmpty())
        data.insert(QStringLiteral("activation-token"), token);
    QDBusMessage call = QDBusMessage::createMethodCall(kService, kPath, kInterface,
                                                       urls.isEmpty() ? QStringLiteral("Activate")
                                                                      : QStringLiteral("Open"));
    if (!urls.isEmpty())
        call << urls;
    call << data;
    return bus.call(call, QDBus::Block, 3000).type() == QDBusMessage::ReplyMessage;
}

void Desktop::listenForInstances() {
    QDBusConnection bus = QDBusConnection::sessionBus();
    bus.registerObject(kPath, new ApplicationService(this), QDBusConnection::ExportAllSlots);
    bus.registerService(kService);
}

void ApplicationService::Activate(const QVariantMap &platformData) { Open({QString()}, platformData); }

void ApplicationService::Open(const QStringList &uris, const QVariantMap &platformData) {
    const QString token = platformData.value(QStringLiteral("activation-token")).toString();
    if (!token.isEmpty())
        qputenv("XDG_ACTIVATION_TOKEN", token.toUtf8());
    Q_EMIT m_desktop->activated(uris.value(0));
}
