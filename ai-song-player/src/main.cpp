#include <QGuiApplication>
#include <QQuickView>
#include <QQmlContext>
#include <QUrl>
#include <QCoreApplication>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QStringList>
#include <QVariantList>
#include <QVariantMap>
#include <QDebug>
#include "mpvcontroller.h"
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
// and calls it to bring up the application as a proper Silica app window.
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

static QVariantList findSongs()
{
    const QString single = QString::fromLocal8Bit(qgetenv("AI_PLAYER_AUDIO"));
    const QString requestedDir = QString::fromLocal8Bit(qgetenv("AI_PLAYER_AUDIO_DIR"));
    const QString installedDir = QString::fromUtf8("/usr/share/ai-song-player/audio");
    const QString localDir = QCoreApplication::applicationDirPath() + "/audio";

    QString directory = requestedDir;
    if (directory.isEmpty() || !QDir(directory).exists())
        directory = QDir(installedDir).exists() ? installedDir : localDir;

    QDir dir(directory);
    if (!dir.exists())
        return QVariantList();

    const QStringList suffixes = QStringList()
        << "mp3" << "m4a" << "aac" << "ogg" << "oga"
        << "wav" << "flac" << "wma";
    QFileInfoList entries = dir.entryInfoList(QStringList(), QDir::Files, QDir::Name);
    QVariantList songs;

    auto appendSong = [&](const QFileInfo &info) {
        if (!info.isFile() || !suffixes.contains(info.suffix().toLower()))
            return;
        QVariantMap song;
        song.insert("title", info.completeBaseName());
        song.insert("path", info.absoluteFilePath());
        song.insert("url", QUrl::fromLocalFile(info.absoluteFilePath()).toString());
        songs.append(song);
    };

    if (!single.isEmpty() && QFile::exists(single)) {
        appendSong(QFileInfo(single));
        return songs;
    }

    const QString traditional = QString::fromUtf8("各個國家有各個國家個國歌.mp3");
    const QString simplified = QString::fromUtf8("各个国家有各个国家的国歌.mp3");
    QString defaultPath;
    if (QFile::exists(dir.filePath(traditional)))
        defaultPath = dir.filePath(traditional);
    else if (QFile::exists(dir.filePath(simplified)))
        defaultPath = dir.filePath(simplified);

    if (!defaultPath.isEmpty())
        appendSong(QFileInfo(defaultPath));

    for (const QFileInfo &info : entries) {
        if (!defaultPath.isEmpty() && info.absoluteFilePath() == defaultPath)
            continue;
        if (QFileInfo(defaultPath).fileName() == traditional && info.fileName() == simplified)
            continue;
        appendSong(info);
    }
    return songs;
}

int sailfishapp_main(int argc, char *argv[])
{
    logFile = new QFile("/tmp/ai-song-player.log");
    logFile->open(QIODevice::WriteOnly | QIODevice::Truncate);
    qInstallMessageHandler(messageHandler);

    qDebug() << "=== AI八圭卜 starting (Silica) ===";

    QGuiApplication *app = SailfishApp::application(argc, argv);
    app->setApplicationName("ai-song-player");
    app->setOrganizationName("ai-song-player");

    qmlRegisterType<MpvController>("ai.songplayer", 1, 0, "MpvController");
    qmlRegisterType<PulseLevels>("ai.songplayer", 1, 0, "PulseLevels");

    qDebug() << "Types registered, creating Silica view...";

    QQuickView *view = SailfishApp::createView();
    view->setResizeMode(QQuickView::SizeRootObjectToView);
    view->rootContext()->setContextProperty("songs", findSongs());
    // The main QML file is embedded in the Qt resource bundle (qml.qrc),
    // not installed as a separate file, so load it from qrc directly.
    view->setSource(QUrl("qrc:///qml/ai-song-player.qml"));

    if (view->status() == QQuickView::Error) {
        qWarning() << "Failed to load QML";
        return -1;
    }

    view->showFullScreen();

    qDebug() << "View shown, entering event loop";
    return app->exec();
}

int main(int argc, char *argv[])
{
    return sailfishapp_main(argc, argv);
}
