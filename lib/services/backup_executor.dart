// Pembuka DB SQLite untuk file backup. Native (Android/iOS/test) pakai
// `drift/native` (dart:ffi); build web (preview di browser) dapat stub.
export 'backup_executor_stub.dart' if (dart.library.ffi) 'backup_executor_native.dart';
