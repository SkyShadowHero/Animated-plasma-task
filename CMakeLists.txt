cmake_minimum_required(VERSION 3.20)
file(STRINGS "${CMAKE_CURRENT_SOURCE_DIR}/VERSION" SKYLER_VERSION)
project(SkylerPlasmaTaskManager VERSION ${SKYLER_VERSION})

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_AUTOMOC ON)

# ── KDE ECM ──────────────────────────────────────────
find_package(ECM REQUIRED CONFIG)
set(CMAKE_MODULE_PATH ${ECM_MODULE_PATH} ${ECM_KDE_MODULE_DIR})

# KDE install dirs are auto-detected by ECM (KDEInstallDirs).
# Do not override them here; the distro multiarch path
# (e.g. x86_64-linux-gnu/qt6/plugins) is the correct default.

# Plasma macros set LIBRARY_OUTPUT_DIRECTORY based on CMAKE_LIBRARY_OUTPUT_DIRECTORY
if(NOT DEFINED CMAKE_LIBRARY_OUTPUT_DIRECTORY)
    set(CMAKE_LIBRARY_OUTPUT_DIRECTORY ${CMAKE_BINARY_DIR})
endif()

# ── Qt ───────────────────────────────────────────────
find_package(Qt6 REQUIRED COMPONENTS Core Qml Quick)

# ── KF6 (separate packages for cleaner dependency management) ──
find_package(KF6 REQUIRED COMPONENTS I18n Notifications Service WindowSystem)
find_package(KF6Config REQUIRED)    # → KF6::ConfigGui
find_package(KF6KIO REQUIRED)       # → KF6::KIOCore KF6::KIOGui KF6::KIOFileWidgets
find_package(Plasma REQUIRED)       # → Plasma::Plasma (standalone, not under KF6)
find_package(PlasmaQuick REQUIRED)  # → Plasma::PlasmaQuick (FloatingToolTipArea)

# ── Plasma extras ────────────────────────────────────
find_package(PlasmaActivities REQUIRED)       # → Plasma::Activities
find_package(PlasmaActivitiesStats REQUIRED)   # → Plasma::ActivitiesStats
find_package(KSysGuard REQUIRED)               # → KSysGuard::ProcessCore
find_package(LibNotificationManager REQUIRED)  # → PW::LibNotificationManager

# ── Build ────────────────────────────────────────────
add_subdirectory(taskmanager-skyler)
add_subdirectory(kickoff-skyler)

# ── Install wrapper packages ─────────────────────────
# icontasks-skyler uses X-Plasma-RootPath to redirect to the
# org.kde.plasma.taskmanager.skyler package (installed by the
# taskmanager-skyler subdirectory above).
plasma_install_package(icontasks-skyler org.kde.plasma.icontasks.skyler)
plasma_install_package(kickoff-skyler org.kde.plasma.kickoff.skyler)

# ── icontasks-skyler → taskmanager-skyler translation ─
# Icons-Only Task Manager is a redirector package (X-Plasma-RootPath) and its
# QML runs under the plasma_applet_org.kde.plasma.icontasks.skyler domain, so
# each locale gets a relative symlink to the taskmanager catalog. The glob is
# prefix- and DESTDIR-aware so custom prefixes and staged packaging work too.
install(CODE "
    set(SKYLER_DOMAIN plasma_applet_org.kde.plasma.taskmanager.skyler)
    set(ICON_DOMAIN   plasma_applet_org.kde.plasma.icontasks.skyler)
    set(LOCALE_ROOT   \"\$ENV{DESTDIR}${CMAKE_INSTALL_PREFIX}/share/locale\")
    file(GLOB LOCALE_DIRS \"\${LOCALE_ROOT}/*/LC_MESSAGES\")
    foreach(LOCALE_DIR \${LOCALE_DIRS})
        set(MO_FILE \"\${LOCALE_DIR}/\${SKYLER_DOMAIN}.mo\")
        if(EXISTS \"\${MO_FILE}\")
            set(LINK \"\${LOCALE_DIR}/\${ICON_DOMAIN}.mo\")
            file(REMOVE \"\${LINK}\")
            execute_process(COMMAND \${CMAKE_COMMAND} -E create_symlink
                \"\${SKYLER_DOMAIN}.mo\" \"\${LINK}\")
            # The symlink is created outside file(INSTALL), so it would not be
            # recorded in install_manifest.txt and `make uninstall` would leave
            # it behind (dangling once the .mo it points to is gone). Append it
            # to the manifest so uninstall cleans it up too.
            string(REPLACE \"\$ENV{DESTDIR}\" \"\" MANIFEST_LINK \"\${LINK}\")
            list(APPEND CMAKE_INSTALL_MANIFEST_FILES \"\${MANIFEST_LINK}\")
        endif()
    endforeach()
")

# ── Install kickoff-skyler translations ─────────────
# kickoff-skyler now ships its own translations (merged from the original
# kickoff domain). Remove any old symlinks first — install(DIRECTORY) won't
# overwrite them.
install(CODE "
    set(DOMAIN plasma_applet_org.kde.plasma.kickoff.skyler)
    file(GLOB OLD_LINKS /usr/share/locale/*/LC_MESSAGES/\${DOMAIN}.mo)
    foreach(LINK \${OLD_LINKS})
        if(IS_SYMLINK \"\${LINK}\")
            file(REMOVE \"\${LINK}\")
        endif()
    endforeach()
")
install(
    DIRECTORY kickoff-skyler/po/
    DESTINATION "${CMAKE_INSTALL_PREFIX}/share/locale"
    FILES_MATCHING
    PATTERN "*.mo"
)

# ── Uninstall ────────────────────────────────────────
if(NOT TARGET uninstall)
    configure_file(
        "${CMAKE_CURRENT_SOURCE_DIR}/cmake_uninstall.cmake.in"
        "${CMAKE_CURRENT_BINARY_DIR}/cmake_uninstall.cmake"
        @ONLY)
    add_custom_target(uninstall
        COMMAND ${CMAKE_COMMAND} -P ${CMAKE_CURRENT_BINARY_DIR}/cmake_uninstall.cmake)
endif()

# ── Debian package (CPack) ───────────────────────────
# The CPack settings below are inert for a normal build on non-Debian systems;
# they only take effect when `cpack -G DEB` is actually run. Required tools
# (file, dpkg-shlibdeps) are checked by tools/build-deb.sh, NOT here — putting
# a FATAL_ERROR here would break configure on Arch/Fedora, which have no dpkg.
# Build the .deb inside the same distro it targets (Kubuntu 26.04).
set(CPACK_GENERATOR "DEB")
set(CPACK_PACKAGE_NAME "plasma6-applets-animated-taskmanager")
set(CPACK_PACKAGE_VENDOR "SkyShadowHero")
set(CPACK_PACKAGE_CONTACT "SkyShadowHero")
set(CPACK_PACKAGE_VERSION "${PROJECT_VERSION}")
set(CPACK_PACKAGE_HOMEPAGE_URL "https://github.com/SkyShadowHero/Animated-plasma-task")
set(CPACK_PACKAGE_DESCRIPTION_SUMMARY
    "Animated Plasma 6 task manager, icons-only task manager and Kickoff applets")
set(CPACK_DEBIAN_PACKAGE_SECTION "kde")
set(CPACK_DEBIAN_PACKAGE_PRIORITY "optional")
set(CPACK_DEBIAN_PACKAGE_HOMEPAGE "${CPACK_PACKAGE_HOMEPAGE_URL}")
set(CPACK_DEBIAN_PACKAGE_SHLIBDEPS ON)
set(CPACK_DEBIAN_PACKAGE_DEPENDS "plasma-workspace")
include(CPack)

# ── Status ───────────────────────────────────────────
message(STATUS "")
message(STATUS "Skyler Plasma Task Manager ${PROJECT_VERSION}")
message(STATUS "  Install prefix: ${CMAKE_INSTALL_PREFIX}")
message(STATUS "  Plugin IDs:")
message(STATUS "    - org.kde.plasma.icontasks.skyler   (Icons-Only Task Manager)")
message(STATUS "    - org.kde.plasma.taskmanager.skyler (Task Manager)")
message(STATUS "    - org.kde.plasma.kickoff.skyler     (Application Launcher)")
message(STATUS "")
