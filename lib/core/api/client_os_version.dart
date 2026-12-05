// Contract v0.18.202 X-Movera-Client: the phone system's own version string
// (dart:io on iOS / Android; nothing on the web, which never sends it).
export 'client_os_version_stub.dart'
    if (dart.library.io) 'client_os_version_io.dart';
