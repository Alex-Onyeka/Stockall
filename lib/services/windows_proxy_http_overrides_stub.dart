/// No-op web stub for [WindowsProxyHttpOverrides].
///
/// Browsers handle system proxy configuration automatically, and `dart:ffi` /
/// `package:win32` cannot be compiled for Flutter Web.
class WindowsProxyHttpOverrides {
  static void installIfWindows() {}
}
