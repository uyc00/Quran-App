import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

const _url =
    'https://quran-app-translations.umutyavuz1805.workers.dev/translations.db';
const _appKey = String.fromEnvironment('APP_KEY');
const _refreshAfter = Duration(days: 5);
const _expectedWords = 77429;

class TranslationsUnavailable implements Exception {}

Future<Database>? _database;
DateTime _nextCheck = DateTime(2000);
String? _etag;
bool _checking = false;

Future<Database> openTranslationsDb() async {
  final opening = _database ??= _openOrDownload();
  try {
    final db = await opening;
    unawaited(_refreshIfOld());
    return db;
  } catch (_) {
    if (identical(_database, opening)) {
      _database = null;
    }
    rethrow;
  }
}

Future<Database> _openOrDownload() async {
  final folder = await getDatabasesPath();
  await Directory(folder).create(recursive: true);

  final saved = await _readSaved(folder);
  await _deleteOldFiles(folder, saved?['file']);
  if (saved != null) {
    _etag = saved['etag'];
    _nextCheck = DateTime.parse(saved['checked_at']!).add(_refreshAfter);
    return openDatabase(join(folder, saved['file']!), readOnly: true);
  }

  final downloaded = await _download(folder);
  if (downloaded == null) {
    throw TranslationsUnavailable();
  }
  return downloaded;
}

Future<void> _refreshIfOld() async {
  if (_checking || DateTime.now().isBefore(_nextCheck)) {
    return;
  }

  _checking = true;
  try {
    final fresh = await _download(await getDatabasesPath());
    if (fresh != null) {
      _database = Future.value(fresh);
    }
  } on TranslationsUnavailable {
    _nextCheck = DateTime.now().add(Duration(hours: 1));
  } finally {
    _checking = false;
  }
}

Future<Database?> _download(String folder) async {
  if (_appKey.isEmpty) {
    throw StateError('APP_KEY is missing, start with --dart-define-from-file');
  }

  final now = DateTime.now();
  final name = 'translations_${now.millisecondsSinceEpoch}.db';
  final file = File(join(folder, name));
  final client = HttpClient()..connectionTimeout = Duration(seconds: 15);

  try {
    final request = await client.getUrl(Uri.parse(_url));
    request.headers.set('x-app-key', _appKey);
    if (_etag != null) {
      request.headers.set(HttpHeaders.ifNoneMatchHeader, _etag!);
    }

    final response = await request.close().timeout(Duration(seconds: 30));
    if (response.statusCode == HttpStatus.notModified) {
      await response.drain<void>();
      final saved = await _readSaved(folder);
      if (saved != null) {
        await _save(folder, saved['file']!, _etag, now);
      }
      return null;
    }
    if (response.statusCode != HttpStatus.ok) {
      throw TranslationsUnavailable();
    }

    await response.pipe(file.openWrite()).timeout(Duration(minutes: 3));
    final db = await openDatabase(file.path, readOnly: true);
    if (!await _isComplete(db)) {
      await db.close();
      throw TranslationsUnavailable();
    }

    _etag = response.headers.value(HttpHeaders.etagHeader);
    await _save(folder, name, _etag, now);
    return db;
  } catch (_) {
    if (await file.exists()) {
      await file.delete();
    }
    throw TranslationsUnavailable();
  } finally {
    client.close(force: true);
  }
}

Future<bool> _isComplete(Database db) async {
  final check = await db.rawQuery('PRAGMA quick_check');
  final words = await db.rawQuery(
    'SELECT COUNT(*) AS total, COUNT(transliteration) AS spoken '
    'FROM word_translations',
  );
  final meanings = await db.rawQuery('SELECT COUNT(*) AS total FROM meanings');

  return check.first.values.first == 'ok' &&
      words.first['total'] == _expectedWords &&
      words.first['spoken'] == _expectedWords &&
      (meanings.first['total'] as int) > 0;
}

Future<Map<String, String?>?> _readSaved(String folder) async {
  try {
    final text = await File(join(folder, 'translations.json')).readAsString();
    final saved = Map<String, String?>.from(jsonDecode(text) as Map);
    final exists = await File(join(folder, saved['file']!)).exists();
    return exists ? saved : null;
  } catch (_) {
    return null;
  }
}

Future<void> _save(
  String folder,
  String name,
  String? etag,
  DateTime checkedAt,
) async {
  _nextCheck = checkedAt.add(_refreshAfter);
  await File(join(folder, 'translations.json')).writeAsString(
    jsonEncode({
      'file': name,
      'etag': etag,
      'checked_at': checkedAt.toIso8601String(),
    }),
    flush: true,
  );
}

Future<void> _deleteOldFiles(String folder, String? current) async {
  await for (final item in Directory(folder).list()) {
    final name = basename(item.path);
    final isOld =
        name.startsWith('translations') &&
        name.endsWith('.db') &&
        name != current;
    if (item is File && isOld) {
      await item.delete();
    }
  }
}
