import 'dart:io';

import 'package:drift/drift.dart' show QueryExecutor;

/// Web tidak punya akses file SQLite native.
QueryExecutor openBackupExecutor(File file) =>
    throw UnsupportedError('Backup belum tersedia di versi web.');
