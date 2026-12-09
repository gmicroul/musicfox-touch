cmake_minimum_required(VERSION 3.21)
project(musicfox-touch-ubuntu-touch VERSION 0.5.2 LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 14)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_AUTOMOC ON)
set(CMAKE_RUNTIME_OUTPUT_DIRECTORY "${CMAKE_BINARY_DIR}/bin")

find_package(Qt5 5.12 REQUIRED COMPONENTS Core Gui Qml Quick Network Multimedia)
find_package(Python3 REQUIRED COMPONENTS Interpreter)

set(SHARED_APP "${CMAKE_CURRENT_SOURCE_DIR}/../app")
set(GENERATOR "${CMAKE_CURRENT_SOURCE_DIR}/../luneos/generate-sources.py")
set(GENERATED_DIRECTORY "${CMAKE_CURRENT_BINARY_DIR}/generated")
set(QML_NAMES main.qml FrostedBackground.qml GlassPanel.qml VinylDisc.qml BaguaDial.qml
    KtvLyrics.qml SpectrumBars.qml kitty-dark.png trigram-recolored2.png taiji-disc.png)
file(GLOB SHARED_QML CONFIGURE_DEPENDS "${SHARED_APP}/qml/*.qml" "${SHARED_APP}/qml/*.png")
set_property(DIRECTORY APPEND PROPERTY CMAKE_CONFIGURE_DEPENDS
    ${SHARED_QML} "${SHARED_APP}/src/pulselevels.cpp" "${SHARED_APP}/src/covercache.cpp"
    "${SHARED_APP}/src/neteaseapi.cpp" "${GENERATOR}")
execute_process(COMMAND "${Python3_EXECUTABLE}" "${GENERATOR}" --platform ubuntu-touch
    "${SHARED_APP}" "${GENERATED_DIRECTORY}" COMMAND_ERROR_IS_FATAL ANY)

set(QML_RESOURCE_FILE "${GENERATED_DIRECTORY}/qml/musicfox.qrc")
file(WRITE "${QML_RESOURCE_FILE}" "<RCC>\n  <qresource prefix=\"/\">\n")
foreach(name IN LISTS QML_NAMES)
    file(APPEND "${QML_RESOURCE_FILE}" "    <file>${name}</file>\n")
endforeach()
file(APPEND "${QML_RESOURCE_FILE}" "  </qresource>\n</RCC>\n")
qt5_add_resources(MUSICFOX_QML "${QML_RESOURCE_FILE}")

set(MUSICFOX_DAEMON "${CMAKE_CURRENT_SOURCE_DIR}/build/daemon/musicfox-daemon"
    CACHE FILEPATH "aarch64/armhf Ubuntu Touch MusicFox Go daemon")
if(NOT EXISTS "${MUSICFOX_DAEMON}")
    message(FATAL_ERROR "Run ubuntu-touch/build-daemon.sh before configuring the Ubuntu Touch app")
endif()

add_executable(musicfox-touch
    src/main.cpp
    "${SHARED_APP}/src/mpvcontroller.cpp" "${SHARED_APP}/src/mpvcontroller.h"
    "${GENERATED_DIRECTORY}/neteaseapi.cpp" "${SHARED_APP}/src/neteaseapi.h"
    "${SHARED_APP}/src/playqueue.cpp" "${SHARED_APP}/src/playqueue.h"
    "${SHARED_APP}/src/lyricsync.cpp" "${SHARED_APP}/src/lyricsync.h"
    "${GENERATED_DIRECTORY}/covercache.cpp" "${SHARED_APP}/src/covercache.h"
    "${GENERATED_DIRECTORY}/pulselevels.cpp" "${SHARED_APP}/src/pulselevels.h"
    ${MUSICFOX_QML})
target_include_directories(musicfox-touch PRIVATE src "${SHARED_APP}/src")
target_link_libraries(musicfox-touch PRIVATE
    Qt5::Core Qt5::Gui Qt5::Qml Qt5::Quick Qt5::Network Qt5::Multimedia)
target_link_options(musicfox-touch PRIVATE "LINKER:--as-needed")
set_target_properties(musicfox-touch PROPERTIES INSTALL_RPATH "")

configure_file(packaging/manifest.json.in "${CMAKE_CURRENT_BINARY_DIR}/manifest.json")
install(TARGETS musicfox-touch RUNTIME DESTINATION .)
install(PROGRAMS "${MUSICFOX_DAEMON}" DESTINATION .)
install(FILES packaging/musicfox-touch.desktop DESTINATION .)
install(FILES packaging/musicfox-touch.apparmor DESTINATION .)
install(FILES "${SHARED_APP}/qml/kitty-dark.png" DESTINATION . RENAME musicfox-touch.png)
install(FILES "${CMAKE_CURRENT_BINARY_DIR}/manifest.json" DESTINATION .)
