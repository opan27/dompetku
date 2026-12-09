import 'dart:io';

import 'package:drift/drift.dart' show QueryExecutor;
import 'package:drift/native.dart';

/// Buka file SQLite di isolate terpisah.
QueryExecutor openBackupExecutor(File file) => NativeDatabase.createInBackground(file);
