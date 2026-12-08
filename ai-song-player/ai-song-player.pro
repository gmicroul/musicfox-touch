QT += quick qml network multimedia dbus
TARGET = ai-song-player
CONFIG += c++14 link_pkgconfig
QMAKE_LFLAGS += -pie -rdynamic
PKGCONFIG += Qt5Gui sailfishsilica
LIBS += -l:libsailfishapp.so.1

SOURCES += \
    src/main.cpp \
    ../app/src/mpvcontroller.cpp \
    ../app/src/pulselevels.cpp

HEADERS += \
    ../app/src/mpvcontroller.h \
    ../app/src/pulselevels.h

INCLUDEPATH += ../app/src

RESOURCES += qml.qrc
