import 'dart:io';

/// macOS, Windows or Linux.
bool get isDesktop =>
    Platform.isMacOS || Platform.isWindows || Platform.isLinux;

bool get isMobile => Platform.isAndroid || Platform.isIOS;
