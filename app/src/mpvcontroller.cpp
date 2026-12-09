#include "mpvcontroller.h"
#include <QAudio>
#include <QDebug>
#include <QTimer>

MpvController::MpvController(QObject *parent)
    : QObject(parent)
    , m_player(new QMediaPlayer(this))
    , m_position(0)
    , m_duration(0)
    , m_volume(80)
    , m_pause(false)
    , m_state("idle")
    , m_shouldPlay(false)
    , m_playRetriesLeft(0)
    , m_playRetryTimer(new QTimer(this))
{
    m_player->setVolume(m_volume);
    m_player->setNotifyInterval(150);
    m_player->setAudioRole(QAudio::MusicRole);

    m_playRetryTimer->setInterval(750);
    connect(m_playRetryTimer, &QTimer::timeout, this, &MpvController::retryPlay);

    connect(m_player, &QMediaPlayer::mediaStatusChanged, this, &MpvController::onMediaStatusChanged);
    connect(m_player, &QMediaPlayer::stateChanged, this, &MpvController::onStateChanged);
    connect(m_player, &QMediaPlayer::positionChanged, this, &MpvController::onPositionChanged);
    connect(m_player, &QMediaPlayer::durationChanged, this, &MpvController::onDurationChanged);
    connect(m_player, SIGNAL(error(QMediaPlayer::Error)),
            this, SLOT(onError(QMediaPlayer::Error)));
}

MpvController::~MpvController()
{
}

bool MpvController::isConnected() const
{
    return m_player->mediaStatus() != QMediaPlayer::NoMedia;
}

void MpvController::loadFile(const QString &url)
{
    qDebug() << "MpvController::loadFile" << url;
    m_shouldPlay = true;
    m_player->setMedia(QMediaContent(QUrl(url)));
    m_player->play();
    startPlayRetries();
    m_state = "loading";
    emit stateChanged();
}

void MpvController::play()
{
    m_shouldPlay = true;
    m_player->play();
    if (m_player->mediaStatus() != QMediaPlayer::NoMedia
            && m_player->mediaStatus() != QMediaPlayer::InvalidMedia)
        startPlayRetries();
}

void MpvController::doPause()
{
    m_shouldPlay = false;
    stopPlayRetries();
    m_player->pause();
}

void MpvController::togglePause()
{
    if (m_player->state() == QMediaPlayer::PlayingState) {
        m_shouldPlay = false;
        stopPlayRetries();
        m_player->pause();
    } else {
        m_shouldPlay = true;
        m_player->play();
        startPlayRetries();
    }
}

void MpvController::seek(double seconds)
{
    m_player->setPosition(static_cast<qint64>(seconds * 1000));
}

void MpvController::doStop()
{
    m_shouldPlay = false;
    stopPlayRetries();
    m_player->stop();
    m_position = 0;
    m_duration = 0;
    m_state = "idle";
    emit positionChanged();
    emit durationChanged();
    emit stateChanged();
}

void MpvController::setVolume(int vol)
{
    m_volume = qBound(0, vol, 150);
    m_player->setVolume(qMin(m_volume, 100));
    emit volumeChanged();
}

void MpvController::setPaused(bool p)
{
    m_shouldPlay = !p;
    if (p) {
        stopPlayRetries();
        m_player->pause();
    } else {
        m_player->play();
        startPlayRetries();
    }
}

void MpvController::connectToMpv(const QString &socketPath)
{
    Q_UNUSED(socketPath);
}

void MpvController::getProperty(const QString &name)
{
    Q_UNUSED(name);
}

void MpvController::onMediaStatusChanged(QMediaPlayer::MediaStatus status)
{
    qDebug() << "MediaStatus changed:" << status;
    if (status == QMediaPlayer::EndOfMedia) {
        m_shouldPlay = false;
        stopPlayRetries();
        emit endOfFile();
    } else if (status == QMediaPlayer::InvalidMedia) {
        m_shouldPlay = false;
        stopPlayRetries();
    } else if (m_shouldPlay && (status == QMediaPlayer::LoadedMedia
                                || status == QMediaPlayer::BufferedMedia)) {
        m_player->play();
    }
}

void MpvController::onStateChanged(QMediaPlayer::State state)
{
    switch (state) {
    case QMediaPlayer::PlayingState:
        m_pause = false;
        m_state = "playing";
        break;
    case QMediaPlayer::PausedState:
        m_pause = true;
        m_state = "paused";
        break;
    case QMediaPlayer::StoppedState:
        m_pause = false;
        m_state = "idle";
        break;
    }
    qDebug() << "MpvController::onStateChanged ->" << m_state;
    emit pauseChanged();
    emit stateChanged();
    emit playerStateChanged();
}

void MpvController::onPositionChanged(qint64 position)
{
    m_position = position / 1000.0;
    if (position > 0)
        stopPlayRetries();
    emit positionChanged();
}

void MpvController::onDurationChanged(qint64 duration)
{
    m_duration = duration / 1000.0;
    emit durationChanged();
}

void MpvController::onError(QMediaPlayer::Error error)
{
    m_shouldPlay = false;
    stopPlayRetries();
    const QString errorString = m_player->errorString();
    qWarning() << "MpvController error:" << error << errorString;
    emit mpvError(errorString);
}

void MpvController::retryPlay()
{
    if (!m_shouldPlay || m_playRetriesLeft <= 0 || m_player->position() > 0) {
        stopPlayRetries();
        return;
    }
    qDebug() << "MpvController::retryPlay" << m_playRetriesLeft
             << "status" << m_player->mediaStatus()
             << "state" << m_player->state();
    m_player->play();
    --m_playRetriesLeft;
}

void MpvController::startPlayRetries()
{
    m_playRetriesLeft = 20;
    if (!m_playRetryTimer->isActive())
        m_playRetryTimer->start();
}

void MpvController::stopPlayRetries()
{
    m_playRetryTimer->stop();
    m_playRetriesLeft = 0;
}
