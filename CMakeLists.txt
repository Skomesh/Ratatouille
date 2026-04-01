cmake_minimum_required(VERSION 3.21)

project(Ratatouille VERSION 0.1.0 LANGUAGES CXX)

set(CMAKE_AUTOMOC ON)
set(CMAKE_AUTORCC ON)
set(CMAKE_AUTOUIC ON)
set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)

find_package(OpenGL REQUIRED)
if(TARGET OpenGL::OpenGL AND NOT TARGET OpenGL::GL)
    add_library(OpenGL::GL INTERFACE IMPORTED)
    target_link_libraries(OpenGL::GL INTERFACE OpenGL::OpenGL)
endif()

find_package(Qt6 REQUIRED COMPONENTS Core DBus Gui Qml Quick)
qt_standard_project_setup(REQUIRES 6.8)

qt_add_executable(ratatouille
    native/main.cpp
    native/AppController.cpp
    native/AppController.h
)

qt_add_qml_module(ratatouille
    URI Ratatouille
    VERSION 1.0
    QML_FILES
        qml/Main.qml
        qml/ColorEditor.qml
)

target_link_libraries(ratatouille
    PRIVATE
        Qt6::Core
        Qt6::DBus
        Qt6::Gui
        Qt6::Qml
        Qt6::Quick
)

install(TARGETS ratatouille RUNTIME DESTINATION bin)

enable_testing()
add_test(
    NAME ratatouille-smoke
    COMMAND ratatouille --smoke-test
)
set_tests_properties(
    ratatouille-smoke
    PROPERTIES
        ENVIRONMENT "QT_QPA_PLATFORM=offscreen;RATATOUILLE_SMOKE_TEST=1"
)
