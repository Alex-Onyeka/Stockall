/// No-op web stub for [WindowsProxyHttpOverrides].
///
/// Browsers handle system proxy configuration and TLS certificate trust
/// automatically, and `dart:ffi` / `package:win32` cannot be compiled for
/// Flutter Web.
class WindowsProxyHttpOverrides {
  static int loadedWindowsCertCount = 0;

  static void installIfWindows() {}
}
