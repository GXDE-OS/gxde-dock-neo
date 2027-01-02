# Note: Please, do use Qt6 and consider only support Plasma 6. We did not test 
#       with Qt5 and Plasma 5, and please do not try to build with Qt5 while 
#       you are targeting Plasma 6.

cmake_minimum_required(VERSION 3.16)

project(GxdeDock VERSION 1.0.2 LANGUAGES CXX C)

set(CMAKE_AUTOUIC ON)
set(CMAKE_AUTOMOC ON)
set(CMAKE_AUTORCC ON)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)

set(BUILD_SHARED_LIBS OFF CACHE BOOL "" FORCE)
set(ABSL_BUILD_SHARED_LIBS OFF CACHE BOOL "" FORCE)
# set(CMAKE_SKIP_INSTALL_RULES TRUE)

set(BUILD_TESTING OFF CACHE BOOL "" FORCE)
set(BUILD_EXAMPLES OFF CACHE BOOL "" FORCE)

option(USE_VENDORED_LIBS
  "Use vendored dbusmenu-lxqt and layer-shell-qt instead of system packages. \
   (abseil, gtest, material-color-utils, qwindowkit are always vendored.)"
  OFF
)

option(DEBIAN_PRESET
  "Debian/Ubuntu preset: vendor and statically link dbusmenu-lxqt; use system LayerShellQt if it is the Qt6 build with Window::setDesiredSize (>= 6.4), otherwise vendor it too."
  OFF
)

# The vendored layer-shell-qt requires a newer ECM than most non-rolling
# distros ship. A configure builds it into ecm-install by itself when it
# vendors layer-shell-qt (see below); scripts/configure_ecm.sh builds the
# same ahead of time, and this picks that up.
if(USE_VENDORED_LIBS)
  list(PREPEND CMAKE_PREFIX_PATH
      ${CMAKE_BINARY_DIR}/ecm-install
  )
endif()

find_package(PkgConfig 
  REQUIRED
)

pkg_check_modules(WaylandClient
  REQUIRED
  wayland-client
  IMPORTED_TARGET
)

pkg_check_modules(XCB REQUIRED xcb xcb-composite xcb-shape xcb-xfixes IMPORTED_TARGET)

pkg_check_modules(PULSE REQUIRED libpulse IMPORTED_TARGET)

pkg_check_modules(GIO REQUIRED gio-2.0 gio-unix-2.0 IMPORTED_TARGET)

find_package(QT 
  NAMES Qt6 
  REQUIRED COMPONENTS 
  Widgets 
  Quick 
  LinguistTools
  WaylandClient
  DBus
)

find_package(
  KF6Service 
  REQUIRED
)

find_package(Qt${QT_VERSION_MAJOR}
  REQUIRED COMPONENTS
  Widgets
  Quick
  QuickControls2
  LinguistTools
  WaylandClient
  DBus
)

find_package(ECM REQUIRED NO_MODULE)

add_subdirectory(lib/3rdparty/abseil-cpp EXCLUDE_FROM_ALL)
add_subdirectory(lib/3rdparty/gtest EXCLUDE_FROM_ALL)

# Force QWindowKit static build
set(QWINDOWKIT_BUILD_STATIC ON CACHE BOOL "" FORCE)
set(QWINDOWKIT_BUILD_STATIC ON)
set(QWINDOWKIT_BUILD_QUICK ON CACHE BOOL "" FORCE)
set(QWINDOWKIT_INSTALL OFF CACHE BOOL "" FORCE)
add_subdirectory(lib/3rdparty/qwindowkit EXCLUDE_FROM_ALL)

add_subdirectory(cmake/material-color-utils EXCLUDE_FROM_ALL)

# ---------- Switchable vendored / system libraries ----------
if(USE_VENDORED_LIBS OR DEBIAN_PRESET)
  # Force dbusmenu-lxqt static by wrapper subdirectory
  add_subdirectory(cmake/libdbusmenu)
endif()

if(TARGET PkgConfig::WaylandClient AND NOT TARGET Wayland::Client)
  add_library(Wayland::Client 
    INTERFACE 
    IMPORTED
  )

  target_link_libraries(Wayland::Client 
    INTERFACE 
    PkgConfig::WaylandClient
  )
endif()

set(TS_FILES 
  locales/HuskyPanel_ar.ts
  locales/HuskyPanel_en.ts
  locales/HuskyPanel_es.ts
  locales/HuskyPanel_fr.ts
  locales/HuskyPanel_ja.ts
  locales/HuskyPanel_ko.ts
  locales/HuskyPanel_ru.ts
  locales/HuskyPanel_zh_CN.ts
  locales/HuskyPanel_zh_HK.ts
  locales/HuskyPanel_zh_TW.ts
)

set(MATERIAL_DESIGN_DEPS
  res/resources.qrc
  src/utils/log/log.h
  src/utils/log/log.cc
  src/utils/strings/strings.h
  src/utils/strings/strings.cc
  src/utils/colors/colors.h
  src/utils/colors/colors.cc
  src/utils/color_palette_wrapper/color_palette_wrapper.h
  src/utils/color_palette_wrapper/color_palette_wrapper.cc
  src/theme_loader/theme_conf.h
  src/theme_loader/theme_loader.h
  src/theme_loader/theme_loader.cc
  src/theme_loader/quick_theme_provider.h
  src/theme_loader/quick_theme_provider.cc
  src/font_loader/font_loader.h
  src/font_loader/font_loader.cc
)

set(WIDGET_SOURCES
  # SHouldn't be any here as we migrate to QML
)

set(UTIL_SOURCES
  src/utils/dbus_def.h
  src/utils/misc/misc.h
  src/utils/misc/misc.cc
  src/utils/xdg_icon_handler/xdg_icon_handler.h
  src/utils/xdg_icon_handler/xdg_icon_handler.cc
  src/utils/user_avatar_handler/user_avatar_handler.h
  src/utils/user_avatar_handler/user_avatar_handler.cc
  src/utils/layer_shell_helper/layer_shell_helper.h
  src/utils/layer_shell_helper/layer_shell_helper.cc
  src/utils/layer_shell_helper/xorg_panel_helper.h
  src/utils/layer_shell_helper/xorg_panel_helper.cc
)

set(BACKEND_SOURCES
  src/application_services/application_services.h
  src/application_services/application_services.cc
  src/info_server/current_window/current_window_provider.h
  src/info_server/current_window/current_window_provider_factory.h
  src/info_server/current_window/current_window_provider_factory.cc
  src/info_server/current_window/current_window_kwin_impl.h
  src/info_server/current_window/current_window_kwin_impl.cc
  src/info_server/current_window/current_window_wlroots_impl.h
  src/info_server/current_window/current_window_wlroots_impl.cc
  src/info_server/current_window/current_window_xorg_impl.h
  src/info_server/current_window/current_window_xorg_impl.cc
  src/info_server/current_window/current_window_null_impl.h
  src/info_server/current_window/current_window_null_impl.cc
  src/info_server/clock/clock.h
  src/info_server/clock/clock.cc
  src/info_server/battery_info/battery_info.h
  src/info_server/battery_info/battery_info.cc
  src/info_server/wlan_info/wlan_info.h
  src/info_server/wlan_info/wlan_info.cc
  src/info_server/user_info/user_info.h
  src/info_server/user_info/user_info.cc
  src/info_server/tray_handler/tray_def.h
  src/info_server/tray_handler/tray_handler.h
  src/info_server/tray_handler/tray_handler.cc
  src/info_server/application_info/application_info.h
  src/info_server/application_info/application_info.cc
  src/info_server/power_options/power_options.h
  src/info_server/power_options/power_options.cc
  src/info_server/session_handler/session_handler.h
  src/info_server/session_handler/session_handler.cc
  src/info_server/volume_control/volume_control.h
  src/info_server/volume_control/volume_control.cc
  src/info_server/bluetooth/bluetooth_info.h
  src/info_server/bluetooth/bluetooth_info.cc
  src/info_server/network_control/network_control.h
  src/info_server/network_control/network_control.cc
)

set(FRONTEND_SOURCES
  src/components/app_indicator/app_indicator.h
  src/components/app_indicator/app_indicator.cc
  src/components/clock_btn/clock_btn.h
  src/components/clock_btn/clock_btn.cc
  src/components/app_drawer/app_info_wrapper.h
  src/components/app_drawer/app_info_wrapper.cc
  src/components/app_drawer/app_launcher.h
  src/components/app_drawer/app_launcher.cc
  src/components/krunner_btn/krunner_btn.h
  src/components/krunner_btn/krunner_btn.cc
  src/components/battery_indicator/battery_indicator.h
  src/components/battery_indicator/battery_indicator.cc
  src/components/wlan_indicator/wlan_indicator.h
  src/components/wlan_indicator/wlan_indicator.cc
  src/components/system_tray/tray_icon_item.h
  src/components/system_tray/tray_icon_item.cc
  src/components/system_tray/tray_menu.h
  src/components/system_tray/tray_menu.cc
  src/dock/plugin_paths.h
  src/dock/plugin_paths.cc
  src/components/system_tray/system_tray_handler.h
  src/components/system_tray/system_tray_handler.cc
  src/components/system_tray/tray_icon_image_handler.h
  src/components/system_tray/tray_icon_image_handler.cc
  src/components/calendar/calendar_style.h
  src/components/calendar/calendar.h
  src/components/calendar/calendar.cc
  src/components/volume_control/volume_control_handler.h
  src/components/volume_control/volume_control_handler.cc
  src/components/bluetooth/bluetooth_handler.h
  src/components/bluetooth/bluetooth_handler.cc
  src/components/network_control/network_control_handler.h
  src/components/network_control/network_control_handler.cc
)

set(DOCK_SOURCES
  src/dock/dock_settings.h
  src/dock/dock_settings.cc
  src/dock/dock_actions.h
  src/dock/dock_actions.cc
  src/dock/plugin_settings.h
  src/dock/plugin_settings.cc
  src/dock/smart_hide.h
  src/dock/smart_hide.cc
  src/dock/trash_info.h
  src/dock/trash_info.cc
  src/dock/system_stats.h
  src/dock/system_stats.cc
  src/dock/device_usage.h
  src/dock/device_usage.cc
  src/dock/dock_window.h
  src/dock/dock_window.cc
  src/dock/primary_output.h
  src/dock/primary_output.cc
  src/dock/session.h
  src/dock/session.cc
  src/dock/task_model.h
  src/dock/task_model.cc
  src/dock/window_tracker/window_tracker.h
  src/dock/window_tracker/window_tracker.cc
  src/dock/window_tracker/xcb_window_tracker.h
  src/dock/window_tracker/xcb_window_tracker.cc
  src/dock/window_tracker/kywc_window_tracker.h
  src/dock/window_tracker/kywc_window_tracker.cc
  src/dock/window_tracker/wlr_window_tracker.h
  src/dock/window_tracker/wlr_window_tracker.cc
  src/dock/window_tracker/ext_window_capture.h
  src/dock/window_tracker/ext_window_capture.cc
  src/dock/window_thumbnail.h
  src/dock/window_thumbnail.cc
)

set(CONFIG_LOADER_SOURCES
  src/config_loader/path_finder/path_finder.h
  src/config_loader/path_finder/path_finder.cc
  src/config_loader/system_tray/tray_config_handler.h
  src/config_loader/system_tray/tray_config_handler.cc
)

set(I18N_SOURCES
  src/translation_loader/translation_loader.h
  src/translation_loader/translation_loader.cc
)

set(COMMON_SOURCES
  ${TS_FILES}
  ${MATERIAL_DESIGN_DEPS}
  ${WIDGET_SOURCES}
  ${UTIL_SOURCES}
  ${BACKEND_SOURCES}
  ${FRONTEND_SOURCES}
  ${DOCK_SOURCES}
  ${CONFIG_LOADER_SOURCES}
  ${I18N_SOURCES}
)

set(PROJECT_SOURCES
  ${COMMON_SOURCES}
  src/main.cc
)

# LayerShellQt must be the Qt6 build (>= 6). Some distros (e.g. openKylin)
# still ship the Plasma 5 / Qt5 build under the same package name; linking it
# pulls Qt5Core/Qt5Gui into the process next to Qt6 and segfaults on startup.
# The dock also sizes its surface with Window::setDesiredSize, which came in
# LayerShellQt 6.4: Debian trixie (GXDE OS 25) ships 6.3.

# Sets OUT to whether the system LayerShellQt's window.h has setDesiredSize.
function(husky_layershellqt_has_desired_size out)
  set(${out} OFF PARENT_SCOPE)
  if(NOT TARGET LayerShellQt::Interface)
    return()
  endif()
  get_target_property(_dirs LayerShellQt::Interface INTERFACE_INCLUDE_DIRECTORIES)
  foreach(_dir IN LISTS _dirs)
    if(EXISTS "${_dir}/LayerShellQt/window.h")
      file(READ "${_dir}/LayerShellQt/window.h" _header)
      if(_header MATCHES "setDesiredSize")
        set(${out} ON PARENT_SCOPE)
      endif()
      return()
    endif()
  endforeach()
endfunction()

set(HUSKY_VENDOR_LAYERSHELLQT ${USE_VENDORED_LIBS})
if(NOT USE_VENDORED_LIBS)
  find_package(LayerShellQt 6 QUIET)
  husky_layershellqt_has_desired_size(HUSKY_LAYERSHELLQT_USABLE)
  if(NOT LayerShellQt_FOUND)
    set(_why "no Qt6 LayerShellQt (>= 6) on the system")
  elseif(NOT HUSKY_LAYERSHELLQT_USABLE)
    set(_why "the system LayerShellQt ${LayerShellQt_VERSION} has no Window::setDesiredSize (>= 6.4 has)")
  endif()
  if(DEFINED _why)
    if(DEBIAN_PRESET)
      message(STATUS "DEBIAN_PRESET=ON: ${_why}, falling back to vendored layer-shell-qt")
      set(HUSKY_VENDOR_LAYERSHELLQT ON)
    else()
      message(FATAL_ERROR "${_why}. Configure with -DUSE_VENDORED_LIBS=ON "
        "or -DDEBIAN_PRESET=ON to build the vendored layer-shell-qt instead.")
    endif()
  endif()
endif()

if(HUSKY_VENDOR_LAYERSHELLQT)
  message(STATUS "Building vendored layer-shell-qt (static)")

  # The vendored layer-shell-qt wants the ECM of its KF6_MIN_VERSION. Where
  # the system's is older, build the vendored ECM into the build tree (it is
  # only CMake modules: nothing to compile) and point the find at it.
  file(STRINGS lib/3rdparty/layer-shell-qt/CMakeLists.txt _ecm_line
    REGEX "set\\(KF6_MIN_VERSION")
  string(REGEX MATCH "[0-9]+\\.[0-9]+\\.[0-9]+" HUSKY_LAYERSHELLQT_ECM "${_ecm_line}")
  if(ECM_VERSION VERSION_LESS HUSKY_LAYERSHELLQT_ECM)
    set(_ecm_install "${CMAKE_BINARY_DIR}/ecm-install")
    set(_ecm_config "${_ecm_install}/share/ECM/cmake")
    if(NOT EXISTS "${_ecm_config}/ECMConfig.cmake")
      message(STATUS "System ECM ${ECM_VERSION} is older than "
        "${HUSKY_LAYERSHELLQT_ECM}: building vendored ECM")
      set(_ecm_build "${CMAKE_BINARY_DIR}/ecm-build")
      execute_process(
        COMMAND ${CMAKE_COMMAND}
          -S "${CMAKE_CURRENT_SOURCE_DIR}/lib/3rdparty/extra-cmake-modules"
          -B "${_ecm_build}"
          -DBUILD_TESTING=OFF -DBUILD_DOCS=OFF -DBUILD_HTML_DOCS=OFF
          -DBUILD_MAN_DOCS=OFF -DBUILD_QTHELP_DOCS=OFF
          "-DCMAKE_INSTALL_PREFIX=${_ecm_install}"
        RESULT_VARIABLE _ecm_result
        OUTPUT_QUIET)
      if(_ecm_result EQUAL 0)
        execute_process(COMMAND ${CMAKE_COMMAND} --build "${_ecm_build}"
          RESULT_VARIABLE _ecm_result OUTPUT_QUIET)
      endif()
      if(_ecm_result EQUAL 0)
        execute_process(COMMAND ${CMAKE_COMMAND} --install "${_ecm_build}"
          RESULT_VARIABLE _ecm_result OUTPUT_QUIET)
      endif()
      if(NOT _ecm_result EQUAL 0)
        message(FATAL_ERROR "Could not build the vendored ECM in ${_ecm_build}")
      endif()
    endif()
    # The ECM found above is cached: replace it, or the vendored
    # layer-shell-qt's find would keep the old one and fail.
    set(ECM_DIR "${_ecm_config}" CACHE PATH "The directory containing ECMConfig.cmake" FORCE)
  endif()

  # Switch off testing to accelerate 3rdparty builds
  set(BUILD_TESTING OFF CACHE BOOL "" FORCE)
  set(BUILD_EXAMPLES OFF CACHE BOOL "" FORCE)
  set(OLD_INSTALL_PREFIX ${CMAKE_INSTALL_PREFIX})

  # No, we need to explicitly prevent layershell-qt from installing to system
  # paths to avoid possible ABI mismatches...
  set(CMAKE_INSTALL_PREFIX "${CMAKE_BINARY_DIR}/dummy_install_path")
  add_subdirectory(lib/3rdparty/layer-shell-qt EXCLUDE_FROM_ALL)
  set(CMAKE_INSTALL_PREFIX ${OLD_INSTALL_PREFIX})

  set(_LAYERSHELL_STATIC  LayerShellQtInterface)
  set(_LAYERSHELL_DYNAMIC)

  # Let source files know to use vendored layer-shell-qt headers
  add_compile_definitions(HUSKY_USE_VENDORED_LAYERSHELLQT)
else()
  message(STATUS "Using system LayerShellQt ${LayerShellQt_VERSION}")

  set(_LAYERSHELL_STATIC)
  set(_LAYERSHELL_DYNAMIC  LayerShellQt::Interface)
endif()

if(USE_VENDORED_LIBS OR DEBIAN_PRESET)
  message(STATUS "Using vendored static dbusmenu-lxqt")
  set(VENDORED_STATIC_SWITCHABLE_LIBS  dbusmenu-lxqt ${_LAYERSHELL_STATIC})
  set(SYSTEM_DYNAMIC_SWITCHABLE_LIBS   ${_LAYERSHELL_DYNAMIC})
else()
  message(STATUS "Using system dbusmenu-lxqt")
  find_package(dbusmenu-lxqt REQUIRED)
  set(VENDORED_STATIC_SWITCHABLE_LIBS  ${_LAYERSHELL_STATIC})
  set(SYSTEM_DYNAMIC_SWITCHABLE_LIBS   dbusmenu-lxqt ${_LAYERSHELL_DYNAMIC})
endif()

set_source_files_properties(${TS_FILES}
  PROPERTIES OUTPUT_LOCATION "${CMAKE_BINARY_DIR}/locales"
)

file(MAKE_DIRECTORY "${CMAKE_BINARY_DIR}/locales")

if(${QT_VERSION_MAJOR} GREATER_EQUAL 6)
  # The dock's own strings only, not those of the vendored libraries.
  qt_create_translation(QM_FILES 
    ${CMAKE_SOURCE_DIR}/src
    ${CMAKE_SOURCE_DIR}/res/interfaces
    ${TS_FILES}
  )

  qt_add_executable(GxdeDock
    MANUAL_FINALIZATION
    ${PROJECT_SOURCES}
    ${QM_FILES}
    res/resources.qrc
  )

  # main.cc loads them from here.
  qt_add_resources(GxdeDock "translations"
    PREFIX "/translations/translations"
    BASE "${CMAKE_BINARY_DIR}/locales"
    FILES ${QM_FILES}
  )

  qt6_generate_wayland_protocol_client_sources(GxdeDock
    FILES
      ${CMAKE_CURRENT_SOURCE_DIR}/protocols/wlr-foreign-toplevel-management-unstable-v1.xml
      ${CMAKE_CURRENT_SOURCE_DIR}/protocols/kywc-toplevel-v1.xml
      ${CMAKE_CURRENT_SOURCE_DIR}/protocols/kywc-workspace-v1.xml
      ${CMAKE_CURRENT_SOURCE_DIR}/protocols/kde-primary-output-v1.xml
      ${CMAKE_CURRENT_SOURCE_DIR}/protocols/ext-foreign-toplevel-list-v1.xml
      ${CMAKE_CURRENT_SOURCE_DIR}/protocols/ext-image-capture-source-v1.xml
      ${CMAKE_CURRENT_SOURCE_DIR}/protocols/ext-image-copy-capture-v1.xml
  )

  if(USE_VENDORED_LIBS OR DEBIAN_PRESET)
    target_include_directories(GxdeDock PRIVATE
      "${CMAKE_CURRENT_SOURCE_DIR}/lib/3rdparty/libdbusmenu/src"
      "${CMAKE_CURRENT_BINARY_DIR}/cmake/libdbusmenu/dbusmenu-build/src"
    )
  endif()

  # Before Qt 6.9 QWindow::winId() is not the wl_surface; the surface comes
  # from QGuiApplication::platformNativeInterface(), which is in QtGui's
  # private headers.
  if(QT_VERSION_MAJOR EQUAL 6 AND QT_VERSION_MINOR LESS 9)
    target_include_directories(GxdeDock PRIVATE ${Qt6Gui_PRIVATE_INCLUDE_DIRS})
  endif()
else()
  if(ANDROID)
    message(FATAL_ERROR "Ewwww... This will never work in Android...")

  else()
    add_executable(GxdeDock
      ${PROJECT_SOURCES}
    )

  endif()

  qt5_create_translation(QM_FILES ${CMAKE_SOURCE_DIR} ${TS_FILES})
endif()

if(COMMAND qt_add_lupdate)
  qt_add_lupdate(GxdeDock
    TS_FILES 
    ${TS_FILES}
  )
endif()

target_link_libraries(GxdeDock 
  PRIVATE
  -Wl,-Bstatic
  absl::strings
  absl::flat_hash_map
  absl::raw_logging_internal
  absl::optional
  absl::log
  absl::log_initialize
  ${VENDORED_STATIC_SWITCHABLE_LIBS}
  MaterialColorUtils
  QWindowKit::Widgets
  QWindowKit::Quick

  -Wl,-Bdynamic
  ${SYSTEM_DYNAMIC_SWITCHABLE_LIBS}
  Qt${QT_VERSION_MAJOR}::Widgets
  Qt${QT_VERSION_MAJOR}::Quick
  Qt${QT_VERSION_MAJOR}::QuickControls2
  Qt${QT_VERSION_MAJOR}::WaylandClient
  Qt${QT_VERSION_MAJOR}::DBus
  KF6::Service
  PkgConfig::PULSE
  PkgConfig::GIO
  PkgConfig::XCB
)

set_target_properties(GxdeDock PROPERTIES
  OUTPUT_NAME gxde-dock
)

include(GNUInstallDirs)
install(TARGETS 
  GxdeDock
  BUNDLE DESTINATION .
  LIBRARY DESTINATION ${CMAKE_INSTALL_LIBDIR}
  RUNTIME DESTINATION ${CMAKE_INSTALL_BINDIR}
)

# ---------- KWin script plugin ----------
# Husky-Panel's: it tells the active-app indicator, which the dock does not
# have, about the active window on KWin Wayland. Off, so the package does
# not collide with Husky-Panel's files.
option(INSTALL_KWIN_PLUGIN
  "Install the KWin app-bridge script plugin to the system kwin/scripts directory."
  OFF
)

if(INSTALL_KWIN_PLUGIN)
  set(_KWIN_PLUGIN_ID "marcus-app-bridge")
  set(_KWIN_SCRIPTS_DIR "${CMAKE_INSTALL_DATADIR}/kwin/scripts/${_KWIN_PLUGIN_ID}")

  install(FILES
    plugins/kde/app-bridge/metadata.json
    DESTINATION "${_KWIN_SCRIPTS_DIR}"
  )
  install(DIRECTORY
    plugins/kde/app-bridge/contents
    DESTINATION "${_KWIN_SCRIPTS_DIR}"
  )
endif()

if(QT_VERSION_MAJOR EQUAL 6)
  qt_finalize_executable(GxdeDock)
endif()

include(CTest)
if(BUILD_TESTING)
  add_executable(GxdeDockTest
    ${COMMON_SOURCES}
    src/utils/color_palette_wrapper/color_palette_wrapper_test.cc
  )
  target_link_libraries(GxdeDockTest PRIVATE
    Qt${QT_VERSION_MAJOR}::Widgets
    Qt${QT_VERSION_MAJOR}::Quick
    QWindowKit::Widgets
    absl::base
    absl::log
    absl::log_initialize
    GTest::gtest_main
    MaterialColorUtils
  )

  include(GoogleTest)
  gtest_discover_tests(GxdeDockTest)
endif()

target_include_directories(GxdeDock PRIVATE ${PROJECT_SOURCE_DIR})
