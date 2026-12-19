cmake_minimum_required(VERSION 3.24)
project(WebPStudio VERSION 6.0.0 LANGUAGES CXX)
set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
find_package(Qt6 6.6 REQUIRED COMPONENTS Core Gui Qml Quick QuickControls2 ShaderTools Concurrent)
qt_standard_project_setup(REQUIRES 6.6)
qt_add_executable(WebPStudio WIN32 src/main.cpp src/converter.cpp src/converter.h)
set_source_files_properties(qml/Main.qml PROPERTIES QT_RESOURCE_ALIAS "Main.qml")
set_source_files_properties(qml/components/GlassPanel.qml PROPERTIES QT_RESOURCE_ALIAS "components/GlassPanel.qml")
set_source_files_properties(qml/components/GlassButton.qml PROPERTIES QT_RESOURCE_ALIAS "components/GlassButton.qml")
set_source_files_properties(qml/components/LucideIcon.qml PROPERTIES QT_RESOURCE_ALIAS "components/LucideIcon.qml")
qt_add_qml_module(WebPStudio URI WebPStudio VERSION 1.0
  QML_FILES qml/Main.qml qml/components/GlassPanel.qml qml/components/GlassButton.qml qml/components/LucideIcon.qml
  RESOURCES assets/mark.svg
    assets/lucide/sun-light.svg
    assets/lucide/sun-dark.svg
    assets/lucide/moon-light.svg
    assets/lucide/moon-dark.svg
    assets/lucide/settings-light.svg
    assets/lucide/settings-dark.svg
    assets/lucide/plus-light.svg
    assets/lucide/plus-dark.svg
    assets/lucide/folder-light.svg
    assets/lucide/folder-dark.svg
    assets/lucide/upload-light.svg
    assets/lucide/upload-dark.svg
    assets/lucide/x-light.svg
    assets/lucide/x-dark.svg
    assets/lucide/minus-light.svg
    assets/lucide/minus-dark.svg
    assets/lucide/square-light.svg
    assets/lucide/square-dark.svg
    assets/lucide/image-light.svg
    assets/lucide/image-dark.svg
    assets/lucide/external-light.svg
    assets/lucide/external-dark.svg
    assets/lucide/zap-light.svg
    assets/lucide/zap-dark.svg
    assets/lucide/stop-light.svg
    assets/lucide/stop-dark.svg
    assets/lucide/trash-light.svg
    assets/lucide/trash-dark.svg
    assets/lucide/diamond-light.svg
    assets/lucide/diamond-dark.svg
)
if(WIN32)
  set(ICON_FILE "${CMAKE_CURRENT_SOURCE_DIR}/assets/icon.ico")
  configure_file(assets/app.rc.in "${CMAKE_CURRENT_BINARY_DIR}/app.rc" @ONLY)
  target_sources(WebPStudio PRIVATE "${CMAKE_CURRENT_BINARY_DIR}/app.rc")
  set(WEBP_ROOT "${CMAKE_CURRENT_SOURCE_DIR}/third_party/libwebp-1.6.0-windows-x64")
  target_include_directories(WebPStudio PRIVATE "${WEBP_ROOT}/include")
  target_link_libraries(WebPStudio PRIVATE "${WEBP_ROOT}/lib/libwebp.lib" "${WEBP_ROOT}/lib/libwebpmux.lib")
else()
  find_package(PkgConfig REQUIRED)
  pkg_check_modules(WEBP REQUIRED IMPORTED_TARGET libwebp)
  target_link_libraries(WebPStudio PRIVATE PkgConfig::WEBP)
endif()
target_link_libraries(WebPStudio PRIVATE Qt6::Core Qt6::Gui Qt6::Qml Qt6::Quick Qt6::QuickControls2)
set_target_properties(WebPStudio PROPERTIES WIN32_EXECUTABLE TRUE MACOSX_BUNDLE TRUE)
install(TARGETS WebPStudio RUNTIME DESTINATION . BUNDLE DESTINATION .)
target_link_libraries(WebPStudio PRIVATE Qt6::Concurrent)

qt_add_shaders(WebPStudio "webpstudio_glass"
  PREFIX "/shaders"
  BASE "${CMAKE_CURRENT_SOURCE_DIR}/assets"
  FILES assets/glass.frag
)

include(CTest)
if(BUILD_TESTING)
  add_executable(webp-native-test tests/native_codec_test.cpp)
  if(WIN32)
    target_include_directories(webp-native-test PRIVATE "${WEBP_ROOT}/include")
    target_link_libraries(webp-native-test PRIVATE "${WEBP_ROOT}/lib/libwebp.lib")
  else()
    target_link_libraries(webp-native-test PRIVATE PkgConfig::WEBP)
  endif()
  add_test(NAME lossless-rgba-roundtrip COMMAND webp-native-test)
endif()
