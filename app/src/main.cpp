#include <QGuiApplication>
#include <QPointer>
#include <QQuickItem>
#include <QQuickView>
#include <QUrl>
#include <QDir>
#include <QFile>
#include <QTimer>
#include <QJsonArray>
#include <QJsonObject>
#include <QDebug>
#include "neteaseapi.h"
#include "mpvcontroller.h"
#include "playqueue.h"
#include "lyricsync.h"
#include "covercache.h"
#include "pulselevels.h"

// The standard sailfishapp.h header is not installed in this build
// environment, so declare the SailfishApp symbols we use manually.
// They are provided by libsailfishapp (linked via LIBS += -lsailfishapp).
namespace SailfishApp {
    QGuiApplication *application(int &argc, char **argv);
    QQuickView *createView();
    QUrl pathToMainQml();
}

// The mapplauncherd silica-qt5 booster looks this symbol up via dlsym()
// and calls it to bring up the application as a proper Silica app window
// (which is what connects our Cover to the lipstick desktop cards).
extern "C" int sailfishapp_main(int argc, char *argv[]);

static QFile *logFile = nullptr;

void messageHandler(QtMsgType type, const QMessageLogContext &context, const QString &msg)
{
    Q_UNUSED(type);
    Q_UNUSED(context);
    QByteArray ba = msg.toUtf8() + "\n";
    if (logFile && logFile->isOpen()) {
        logFile->write(ba);
        logFile->flush();
    }
    fprintf(stderr, "%s", ba.constData());
}

int sailfishapp_main(int argc, char *argv[])
{
    logFile = new QFile("/tmp/musicfox.log");
    logFile->open(QIODevice::WriteOnly | QIODevice::Truncate);
    qInstallMessageHandler(messageHandler);

    qDebug() << "=== MusicFox starting (Silica) ===";

    QString searchTest;
    QString audioTest;
    qint64 songUrlTest = 0;
    qint64 lyricTest = 0;
    bool playlistsTest = false;
    for (int index = 1; index < argc; ++index) {
        const QString argument = QString::fromLocal8Bit(argv[index]);
        if (argument == "--test-search" && index + 1 < argc) {
            searchTest = QString::fromLocal8Bit(argv[++index]);
        } else if (argument == "--test-audio" && index + 1 < argc) {
            audioTest = QString::fromLocal8Bit(argv[++index]);
        } else if (argument == "--test-song-url" && index + 1 < argc) {
            songUrlTest = QString::fromLocal8Bit(argv[++index]).toLongLong();
        } else if (argument == "--test-lyric" && index + 1 < argc) {
            lyricTest = QString::fromLocal8Bit(argv[++index]).toLongLong();
        } else if (argument == "--test-playlists") {
            playlistsTest = true;
        }
    }

    QGuiApplication *app = SailfishApp::application(argc, argv);
    app->setApplicationName("harbour-musicfox");
    app->setOrganizationName("harbour-musicfox");

    qmlRegisterType<NeteaseApi>("harbour.musicfox", 1, 0, "NeteaseApi");
    qmlRegisterType<MpvController>("harbour.musicfox", 1, 0, "MpvController");
    qmlRegisterType<PlayQueue>("harbour.musicfox", 1, 0, "PlayQueue");
    qmlRegisterType<LyricSync>("harbour.musicfox", 1, 0, "LyricSync");
    qmlRegisterType<CoverCache>("harbour.musicfox", 1, 0, "CoverCache");
    qmlRegisterType<PulseLevels>("harbour.musicfox", 1, 0, "PulseLevels");

    qDebug() << "Types registered, creating Silica view...";

    QQuickView *view = SailfishApp::createView();
    view->setResizeMode(QQuickView::SizeRootObjectToView);
    // The main QML file is embedded in the Qt resource bundle (qml.qrc),
    // not installed as a separate file, so load it from qrc directly.
    view->setSource(QUrl("qrc:///qml/harbour-musicfox.qml"));

    if (view->status() == QQuickView::Error) {
        qWarning() << "Failed to load QML";
        return -1;
    }

    view->showFullScreen();

    if (!searchTest.isEmpty() || !audioTest.isEmpty() || songUrlTest > 0 ||
        lyricTest > 0 || playlistsTest) {
        NeteaseApi *api = view->rootObject() ? view->rootObject()->findChild<NeteaseApi *>() : nullptr;
        if (!api || !api->ready()) {
            qWarning() << "MusicFox daemon did not start";
            return 1;
        }

        if (!searchTest.isEmpty()) {
            QPointer<QQuickView> viewPtr(view);
            QObject::connect(api, &NeteaseApi::searchResult, app, [app, viewPtr](const QJsonObject &result) {
                const int songs = result.value("songs").toArray().size();
                qInfo() << "MUSICFOX_SEARCH_RESULT songs" << songs;
                QTimer::singleShot(500, app, [app, viewPtr, songs] {
                    QObject *root = viewPtr ? viewPtr->rootObject() : nullptr;
                    QObject *model = root ? root->findChild<QObject *>("searchModel") : nullptr;
                    const int count = model ? model->property("count").toInt() : -1;
                    QObject *page = root ? root->findChild<QObject *>("searchPage") : nullptr;
                    const int hidden = page ? page->property("hiddenCount").toInt() : -1;
                    qInfo() << "MUSICFOX_SEARCH_MODEL" << count << "hidden" << hidden;
                    if (viewPtr) viewPtr->close();
                    QCoreApplication::exit(songs > 0 && count > 0 ? 0 : 1);
                });
            });
            QObject::connect(api, &NeteaseApi::apiError, app, [](const QString &message) {
                qWarning() << "MUSICFOX_API_ERROR" << message;
                QCoreApplication::exit(1);
            });
            QTimer::singleShot(20000, app, [] { QCoreApplication::exit(1); });
            if (view->rootObject())
                QMetaObject::invokeMethod(view->rootObject(), "showPage", Q_ARG(QVariant, QVariant("search")));
            QTimer::singleShot(0, api, [api, searchTest] { api->search(searchTest, 1, 50); });
        } else if (songUrlTest > 0) {
            QObject::connect(api, &NeteaseApi::songUrlResult, app, [](const QJsonObject &result) {
                const QString url = result.value("url").toString();
                qInfo() << "MUSICFOX_SONG_URL" << url << "br" << result.value("br").toInt()
                        << "code" << result.value("code").toInt();
                QCoreApplication::exit(url.isEmpty() ? 1 : 0);
            });
            QObject::connect(api, &NeteaseApi::apiError, app, [](const QString &message) {
                qWarning() << "MUSICFOX_API_ERROR" << message;
                QCoreApplication::exit(1);
            });
            QTimer::singleShot(20000, app, [] { QCoreApplication::exit(1); });
            QTimer::singleShot(0, api, [api, songUrlTest] { api->getSongUrl(songUrlTest, 320000); });
        } else if (lyricTest > 0) {
            LyricSync *lyrics = view->rootObject() ? view->rootObject()->findChild<LyricSync *>() : nullptr;
            if (!lyrics)
                return 1;
            QPointer<QQuickView> viewPtr(view);
            QObject::connect(api, &NeteaseApi::lyricResult, app, [app, lyrics, viewPtr](const QJsonObject &result) {
                const int lines = result.value("lines").toArray().size();
                const int rows = lyrics->lines().size();
                qInfo() << "MUSICFOX_LYRIC_RESULT lines" << lines << "rows" << rows;
                if (viewPtr) viewPtr->close();
                QCoreApplication::exit(lines > 0 && rows > 0 ? 0 : 1);
            });
            QObject::connect(api, &NeteaseApi::apiError, app, [](const QString &message) {
                qWarning() << "MUSICFOX_API_ERROR" << message;
                QCoreApplication::exit(1);
            });
            QTimer::singleShot(20000, app, [] { QCoreApplication::exit(1); });
            QTimer::singleShot(0, api, [api, lyricTest] { api->getLyric(lyricTest); });
        } else if (playlistsTest) {
            QPointer<QQuickView> viewPtr(view);
            int stage = 0;
            auto checkModel = [app, viewPtr](const QString &name, const QJsonArray &result, const char *label) {
                QObject *root = viewPtr ? viewPtr->rootObject() : nullptr;
                QObject *model = root ? root->findChild<QObject *>(name) : nullptr;
                const int count = model ? model->property("count").toInt() : -1;
                qInfo() << label << "entries" << result.size() << "model" << count;
                return result.size() > 0 && count > 0
                       ? result.first().toObject().value("id").toVariant().toLongLong() : 0;
            };
            QObject::connect(api, &NeteaseApi::toplistResult, app, [app, api, viewPtr, checkModel, &stage](const QJsonArray &result) {
                const qint64 id = checkModel("toplistModel", result, "MUSICFOX_TOPLIST");
                if (id <= 0) { QCoreApplication::exit(1); return; }
                stage = 1;
                QMetaObject::invokeMethod(viewPtr ? viewPtr->rootObject() : nullptr,
                                          "showPage", Q_ARG(QVariant, QVariant("playlistDetail")));
                QTimer::singleShot(0, api, [api, id] { api->getPlaylistDetail(id, true); });
            });
            QObject::connect(api, &NeteaseApi::topPlaylistsResult, app, [app, api, viewPtr, checkModel, &stage](const QJsonArray &result) {
                const qint64 id = checkModel("topPlModel", result, "MUSICFOX_TOP_PLAYLISTS");
                if (id <= 0) { QCoreApplication::exit(1); return; }
                stage = 2;
                QMetaObject::invokeMethod(viewPtr ? viewPtr->rootObject() : nullptr,
                                          "showPage", Q_ARG(QVariant, QVariant("playlistDetail")));
                QTimer::singleShot(0, api, [api, id] { api->getPlaylistDetail(id, true); });
            });
            QObject::connect(api, &NeteaseApi::playlistDetailResult, app,
                [app, api, viewPtr, &stage, checkModel](const QJsonObject &result) {
                    QTimer::singleShot(300, app, [app, api, viewPtr, &stage, checkModel, result] {
                        const int songs = result.value("songs").toArray().size();
                        QObject *root = viewPtr ? viewPtr->rootObject() : nullptr;
                        QObject *model = root ? root->findChild<QObject *>("plDetailModel") : nullptr;
                        const int count = model ? model->property("count").toInt() : -1;
                        qInfo() << "MUSICFOX_PLAYLIST_DETAIL songs" << songs << "model" << count;
                        if (songs <= 0 || count <= 0) { QCoreApplication::exit(1); return; }
                        if (stage == 1) {
                            QMetaObject::invokeMethod(root, "showPage", Q_ARG(QVariant, QVariant("topPlaylists")));
                            QTimer::singleShot(0, api, [api] { api->getTopPlaylists(QString(), 30); });
                        } else {
                            qInfo() << "MUSICFOX_PLAYLISTS_OK";
                            if (viewPtr) viewPtr->close();
                            QCoreApplication::exit(0);
                        }
                    });
                });
            QObject::connect(api, &NeteaseApi::apiError, app, [](const QString &message) {
                qWarning() << "MUSICFOX_API_ERROR" << message;
                QCoreApplication::exit(1);
            });
            QTimer::singleShot(90000, app, [] { QCoreApplication::exit(1); });
            QMetaObject::invokeMethod(view->rootObject(), "showPage", Q_ARG(QVariant, QVariant("toplist")));
            QTimer::singleShot(0, api, [api] { api->getToplist(); });
        } else {
            MpvController *player = view->rootObject() ? view->rootObject()->findChild<MpvController *>() : nullptr;
            if (!player)
                return 1;
            player->setVolume(0);
            QPointer<MpvController> playerPtr(player);
            QObject::connect(player, &MpvController::positionChanged, app, [playerPtr] {
                if (playerPtr && playerPtr->position() >= 0.25) {
                    qInfo() << "MUSICFOX_AUDIO_OK position" << playerPtr->position();
                    QCoreApplication::exit(0);
                }
            });
            QObject::connect(player, &MpvController::endOfFile, app, [] {
                qInfo() << "MUSICFOX_AUDIO_OK end";
                QCoreApplication::exit(0);
            });
            QObject::connect(player, &MpvController::mpvError, app, [](const QString &message) {
                qWarning() << "MUSICFOX_AUDIO_ERROR" << message;
                QCoreApplication::exit(1);
            });
            QTimer::singleShot(15000, app, [] { QCoreApplication::exit(1); });
            QTimer::singleShot(0, player, [player, audioTest] { player->loadFile(audioTest); player->play(); });
        }
    }

    qDebug() << "View shown, entering event loop";
    return app->exec();
}

int main(int argc, char *argv[])
{
    return sailfishapp_main(argc, argv);
}
