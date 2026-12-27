# CMake toolchain file for SDL's source build (sdl3-sys, through Flight's desktop build on Linux).
# lime/tools/flight/build-flight-desktop.mjs names it in CMAKE_TOOLCHAIN_FILE for cargo, so SDL configures the same
# backends as stock SDL on a desktop Linux (X11, Wayland, GL/GLX/EGL, ALSA, PulseAudio, D-Bus, udev) on a machine
# with no -dev packages and no pkg-config or wayland-scanner:
# - every compile, configure checks included, reads the headers vendored beside this file (and the PulseAudio and
#   ALSA headers in ../audio-headers) before the system's;
# - pkg-config and wayland-scanner are the scripts beside this file;
# - SDL loads each of these libraries at run time (dlopen), so it needs their sonames, not the libraries: the
#   find_library results its checks look for are set to the soname each library has had since its current ABI.
# Nothing here selects a compiler or a platform; CMake's defaults stand.

get_filename_component(_flight_sdl "${CMAKE_CURRENT_LIST_DIR}" ABSOLUTE)
get_filename_component(_flight_audio "${_flight_sdl}/../audio-headers" ABSOLUTE)

set(CMAKE_C_STANDARD_INCLUDE_DIRECTORIES "${_flight_sdl}/include;${_flight_audio}")
set(CMAKE_CXX_STANDARD_INCLUDE_DIRECTORIES "${_flight_sdl}/include;${_flight_audio}")
list(PREPEND CMAKE_INCLUDE_PATH "${_flight_sdl}/include" "${_flight_audio}")

set(PKG_CONFIG_EXECUTABLE "${_flight_sdl}/pkg-config.mjs" CACHE FILEPATH "pkg-config for SDL's source build")
set(WAYLAND_SCANNER "${_flight_sdl}/wayland-scanner.mjs" CACHE FILEPATH "wayland-scanner for SDL's source build")

# The library SDL loads, by soname: SDL takes the soname from the file name, and its configure checks that link a
# program pass these files to the linker. Each is an empty linker script (dlopen/), so those checks link without the
# library and the program needs nothing at run time; SDL itself loads the library by that soname when it runs.
foreach(_flight_entry
    X11_X11_LIB=libX11.so.6 X11_LIB=libX11.so.6 XEXT_LIB=libXext.so.6 XCURSOR_LIB=libXcursor.so.1
    XI_LIB=libXi.so.6 XFIXES_LIB=libXfixes.so.3 XRANDR_LIB=libXrandr.so.2 XRENDER_LIB=libXrender.so.1
    XSS_LIB=libXss.so.1 XTST_LIB=libXtst.so.6
    ALSA_LIBRARY=libasound.so.2 ASOUND_LIB=libasound.so.2 PULSE_LIB=libpulse.so.0
    WAYLAND_CLIENT_LIB=libwayland-client.so.0 WAYLAND_EGL_LIB=libwayland-egl.so.1
    WAYLAND_CURSOR_LIB=libwayland-cursor.so.0 XKBCOMMON_LIB=libxkbcommon.so.0
    UDEV_LIB=libudev.so.1)
  string(REPLACE "=" ";" _flight_pair "${_flight_entry}")
  list(GET _flight_pair 0 _flight_var)
  list(GET _flight_pair 1 _flight_soname)
  set(${_flight_var} "${_flight_sdl}/dlopen/${_flight_soname}" CACHE FILEPATH "${_flight_soname}, loaded at run time")
endforeach()
