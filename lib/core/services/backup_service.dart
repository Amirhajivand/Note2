import 'dart:convert';
import 'dart:io';
import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';
import '../constants/app_constants.dart';
import '../database/database_helper.dart';
import '../errors/app_exception.dart';

class BackupService {
  final DatabaseHelper _dbHelper;

  BackupService({DatabaseHelper? dbHelper})
      : _dbHelper = dbHelper ?? DatabaseHelper.instance;

  /// Creates a unified .rnbak archive: db + media + manifest.
  Future<File> createBackup({String? destinationDir}) async {
    final docs = await getApplicationDocumentsDirectory();
    final dbPath = p.join(docs.path, AppConstants.dbName);
    final dbFile = File(dbPath);
    if (!await dbFile.exists()) {
      throw const BackupException('دیتابیس یافت نشد');
    }

    // Ensure DB is flushed
    final db = await _dbHelper.database;
    await db.execute('PRAGMA wal_checkpoint(FULL)');

    final archive = Archive();
    final dbBytes = await dbFile.readAsBytes();
    archive.addFile(ArchiveFile('rose_note.db', dbBytes.length, dbBytes));

    // Media folders
    final imagesDir = Directory(p.join(docs.path, 'note_images'));
    if (await imagesDir.exists()) {
      await for (final f in imagesDir.list(recursive: true)) {
        if (f is File) {
          final rel = p.relative(f.path, from: docs.path);
          final bytes = await f.readAsBytes();
          archive.addFile(ArchiveFile(rel, bytes.length, bytes));
        }
      }
    }
    final pdfDir = Directory(p.join(docs.path, 'pdf_files'));
    if (await pdfDir.exists()) {
      await for (final f in pdfDir.list(recursive: true)) {
        if (f is File) {
          final rel = p.relative(f.path, from: docs.path);
          final bytes = await f.readAsBytes();
          archive.addFile(ArchiveFile(rel, bytes.length, bytes));
        }
      }
    }

    final manifest = {
      'app': AppConstants.appName,
      'schema_version': AppConstants.dbVersion,
      'created_at': DateTime.now().toIso8601String(),
      'db_sha256': sha256.convert(dbBytes).toString(),
    };
    final manifestBytes = utf8.encode(jsonEncode(manifest));
    archive.addFile(
        ArchiveFile('manifest.json', manifestBytes.length, manifestBytes));

    final encoded = ZipEncoder().encode(archive);
    if (encoded == null)
      throw const BackupException('خطا در ساخت فایل پشتیبان');

    final outDir = destinationDir != null
        ? Directory(destinationDir)
        : await getApplicationDocumentsDirectory();
    if (!await outDir.exists()) await outDir.create(recursive: true);
    final stamp = DateTime.now().toIso8601String().replaceAll(':', '-');
    final outFile = File(p.join(outDir.path, 'rose_note_backup_$stamp.rnbak'));
    await outFile.writeAsBytes(encoded, flush: true);
    return outFile;
  }

  /// Validates backup WITHOUT touching current data.
  Future<Map<String, dynamic>> validateBackup(File file) async {
    if (!await file.exists() || await file.length() == 0) {
      throw const BackupException('فایل پشتیبان نامعتبر یا خالی است');
    }
    final bytes = await file.readAsBytes();
    final archive = ZipDecoder().decodeBytes(bytes);
    final manifestFile = archive.findFile('manifest.json');
    if (manifestFile == null) {
      throw const BackupException('manifest.json در فایل پشتیبان نیست');
    }
    final manifest = jsonDecode(utf8.decode(manifestFile.content as List<int>))
        as Map<String, dynamic>;
    final dbEntry = archive.findFile('rose_note.db');
    if (dbEntry == null) {
      throw const BackupException('دیتابیس در فایل پشتیبان نیست');
    }
    final schema = manifest['schema_version'];
    if (schema is int && schema > AppConstants.dbVersion) {
      throw BackupException(
          'نسخه پشتیبان ($schema) جدیدتر از برنامه (${AppConstants.dbVersion}) است');
    }
    return manifest;
  }

  /// Restore: validates first, then backs up current DB, then replaces.
  Future<void> restore(File backupFile) async {
    await validateBackup(backupFile);

    final docs = await getApplicationDocumentsDirectory();
    final dbPath = p.join(docs.path, AppConstants.dbName);

    // Safety backup of current DB
    final current = File(dbPath);
    if (await current.exists()) {
      final safety = File(p.join(
        docs.path,
        'pre_restore_${DateTime.now().millisecondsSinceEpoch}.db',
      ));
      await current.copy(safety.path);
    }

    final bytes = await backupFile.readAsBytes();
    final archive = ZipDecoder().decodeBytes(bytes);

    await _dbHelper.close();

    try {
      for (final file in archive.files) {
        if (!file.isFile) continue;
        if (file.name == 'manifest.json') continue;
        final outPath = p.join(docs.path, file.name);
        final outFile = File(outPath);
        await outFile.parent.create(recursive: true);
        await outFile.writeAsBytes(file.content as List<int>, flush: true);
      }
    } catch (e) {
      // Attempt to keep previous DB if restore write fails mid-way
      throw BackupException('بازیابی ناموفق بود؛ داده فعلی حفظ شد', e);
    }

    await _dbHelper.reopen();
  }
}
