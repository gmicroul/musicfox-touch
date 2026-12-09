#include <QGuiApplication>
#include <QJsonObject>
#include <QQuickItem>
#include <QQuickView>
#include <QScreen>
#include <QTimer>
#include <QDebug>
#include "neteaseapi.h"
#include "mpvcontroller.h"
#include "playqueue.h"
#include "lyricsync.h"
#include "covercache.h"
#include "pulselevels.h"

int main(int argc, char *argv[])
{
    bool smokeTest = false;
    QString searchTest;
    qint64 songUrlTest = 0;
    qint64 audioTest = 0;
    for (int index = 1; index < argc; ++index) {
        const QString argument = QString::fromLocal8Bit(argv[index]);
        if (argument == "--smoke-test")
            smokeTest = true;
        if (argument == "--test-search" && index + 1 < argc)
            searchTest = QString::fromLocal8Bit(argv[++index]);
        if (argument == "--test-song-url" && index + 1 < argc)
            songUrlTest = QString::fromLocal8Bit(argv[++index]).toLongLong();
        if (argument == "--test-audio" && index + 1 < argc)
            audioTest = QString::fromLocal8Bit(argv[++index]).toLongLong();
    }
    if (smokeTest || !searchTest.isEmpty() || songUrlTest > 0 || audioTest > 0) {
        qputenv("QT_QPA_PLATFORM", "offscreen");
        qputenv("QT_QUICK_BACKEND", "software");
    }

    QGuiApplication application(argc, argv);
    application.setApplicationName("musicfox-touch");
    application.setApplicationDisplayName("MusicFox");
    application.setOrganizationName("MusicFox.UbuntuTouch");
    application.setDesktopFileName("musicfox-touch");
    application.setApplicationVersion("0.5.2");

    qmlRegisterType<NeteaseApi>("harbour.musicfox", 1, 0, "NeteaseApi");
    qmlRegisterType<MpvController>("harbour.musicfox", 1, 0, "MpvController");
    qmlRegisterType<PlayQueue>("harbour.musicfox", 1, 0, "PlayQueue");
    qmlRegisterType<LyricSync>("harbour.musicfox", 1, 0, "LyricSync");
    qmlRegisterType<CoverCache>("harbour.musicfox", 1, 0, "CoverCache");
    qmlRegisterType<PulseLevels>("harbour.musicfox", 1, 0, "PulseLevels");

    QQuickView view;
    view.setTitle("MusicFox");
    view.setResizeMode(QQuickView::SizeRootObjectToView);
    if (application.primaryScreen())
        view.resize(application.primaryScreen()->size());
    else
        view.resize(540, 960);
    view.setSource(QUrl("qrc:/main.qml"));
    if (view.status() == QQuickView::Error || !view.rootObject())
        return 1;
    if (audioTest > 0)
        view.rootObject()->setProperty("externalAudioTest", true);
    view.showFullScreen();

    if (!searchTest.isEmpty()) {
        auto *api = view.rootObject()->findChild<NeteaseApi *>();
        if (!api || !api->ready())
            return 1;
        QMetaObject::invokeMethod(view.rootObject(), "showPage", Q_ARG(QVariant, QVariant("search")));
        QObject::connect(api, &NeteaseApi::searchResult, &application, [&application](const QJsonObject &result) {
            const int count = result.value("songs").toArray().size();
            qInfo() << "MUSICFOX_SEARCH_OK songs" << count;
            QTimer::singleShot(500, &application, [&application, count] { application.exit(count > 0 ? 0 : 1); });
        });
        QObject::connect(api, &NeteaseApi::apiError, &application, [&application](const QString &message) {
            qWarning() << message;
            application.exit(1);
        });
        QTimer::singleShot(20000, &application, [&application] { application.exit(1); });
        QTimer::singleShot(0, api, [api, searchTest] { api->search(searchTest, 1, 3); });
    } else if (songUrlTest > 0) {
        auto *api = view.rootObject()->findChild<NeteaseApi *>();
        if (!api || !api->ready())
            return 1;
        QObject::connect(api, &NeteaseApi::songUrlResult, &application, [&application](const QJsonObject &result) {
            const QString url = result.value("url").toString();
            qInfo() << "MUSICFOX_SONG_URL" << url << "br" << result.value("br").toInt()
                    << "code" << result.value("code").toInt();
            application.exit(url.isEmpty() ? 1 : 0);
        });
        QObject::connect(api, &NeteaseApi::apiError, &application, [&application](const QString &message) {
            qWarning() << "MUSICFOX_API_ERROR" << message;
            application.exit(1);
        });
        QTimer::singleShot(20000, &application, [&application] { application.exit(1); });
        QTimer::singleShot(0, api, [api, songUrlTest] { api->getSongUrl(songUrlTest, 320000); });
    } else if (audioTest > 0) {
        auto *api = view.rootObject()->findChild<NeteaseApi *>();
        auto *mpv = view.rootObject()->findChild<MpvController *>();
        if (!api || !api->ready() || !mpv)
            return 1;
        QObject::connect(api, &NeteaseApi::songUrlResult, &application, [&application, mpv](const QJsonObject &result) {
            const QString url = result.value("url").toString();
            if (url.isEmpty()) {
                qWarning() << "MUSICFOX_AUDIO_NO_URL code" << result.value("code").toInt();
                application.exit(1);
                return;
            }
            qInfo() << "MUSICFOX_AUDIO_URL" << url;
            mpv->loadFile(url);
        });
        QObject::connect(api, &NeteaseApi::apiError, &application, [&application](const QString &message) {
            qWarning() << "MUSICFOX_API_ERROR" << message;
            application.exit(1);
        });
        QObject::connect(mpv, &MpvController::mpvError, &application, [&application](const QString &message) {
            qWarning() << "MUSICFOX_AUDIO_ERROR" << message;
            application.exit(1);
        });
        QObject::connect(mpv, &MpvController::positionChanged, &application, [&application, mpv] {
            if (mpv->position() > 0.1) {
                qInfo() << "MUSICFOX_AUDIO_OK position" << mpv->position()
                        << "duration" << mpv->duration();
                application.exit(0);
            }
        });
        QTimer::singleShot(30000, &application, [&application] { application.exit(1); });
        QTimer::singleShot(0, api, [api, audioTest] { api->getSongUrl(audioTest, 320000); });
    } else if (smokeTest) {
        QTimer::singleShot(1500, &application, [&application, &view] {
            auto *api = view.rootObject()->findChild<NeteaseApi *>();
            if (api && api->ready()) {
                qInfo() << "MUSICFOX_SMOKE_OK Qt" << qVersion();
                application.exit(0);
            } else {
                qWarning() << "MusicFox daemon did not start";
                application.exit(1);
            }
        });
    }

    qInfo() << "MusicFox Ubuntu Touch started, Qt" << qVersion();
    return application.exec();
}
