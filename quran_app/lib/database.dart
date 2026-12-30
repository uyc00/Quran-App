import 'dart:core';
import 'dart:io';
import 'dart:math';
import 'package:flutter/services.dart';
import 'package:fsrs/fsrs.dart' as fsrs;
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';
import 'package:quran_app/surah.dart';
import 'package:quran_app/flash_card.dart';
import 'package:quran_app/stats.dart';

// Copies a database from the assets to the phone and opens it.
Future<Database> _copyAndOpen(String name) async {
  final path = join(await getDatabasesPath(), name);
  await Directory(dirname(path)).create(recursive: true);

  final data = await rootBundle.load('assets/$name');
  await File(path).writeAsBytes(data.buffer.asUint8List(), flush: true);

  return openDatabase(path, readOnly: true);
}

// Dart fills these the first time they are used, and only once.
final Future<Database> _quranDb = _copyAndOpen('quran.db');
final Future<Database> _translationsDb = _copyAndOpen('translations.db');

Future<Database> openQuranDb() => _quranDb;
Future<Database> openTranslationsDb() => _translationsDb;

Future<Database> openUserDb() async {
  final path = join(await getDatabasesPath(), 'user.db');

  return openDatabase(
    path,
    version: 1,
    onCreate: (db, version) async {
      await db.execute('''
        CREATE TABLE known_surahs(
          chapter_number INTEGER PRIMARY KEY,
          added_at TEXT DEFAULT CURRENT_TIMESTAMP
        )
      ''');
      await db.execute('''
        CREATE TABLE card_progress(
          word_key    TEXT PRIMARY KEY NOT NULL,
          state       INTEGER NOT NULL,
          step        INTEGER,
          stability   REAL,
          difficulty  REAL,
          due         TEXT NOT NULL,
          last_review TEXT
        )
      ''');
      await db.execute('''
        CREATE TABLE review_log(
          id          INTEGER PRIMARY KEY,
          word_key    TEXT NOT NULL,
          rating      INTEGER NOT NULL,
          reviewed_at TEXT NOT NULL
        )
      ''');
    },
  );
}

Future<List<Surah>> getSurah() async{
  final db = await openQuranDb();
  final rows = await db.query('surah', orderBy: 'chapter_number');

  return rows.map((row) => Surah.fromMap(row)).toList();

}

Future<void> addKnownSurah(int surahNumber) async{
  final userDb = await openUserDb();
  await userDb.insert('known_surahs', {'chapter_number':surahNumber});
}

Future<void> removeKnownSurah(int surahNumber) async{
  final userDb = await openUserDb();
  await userDb.delete('known_surahs', where: 'chapter_number = ?', whereArgs: [surahNumber]);
}

Future<Set<int>> getKnownSurah() async {
  final userDb = await openUserDb();
  final rows = await userDb.query('known_surahs');

  return rows.map((row) => row['chapter_number'] as int).toSet();
}


Future<Map<int, int>> getWordCounts(Database quranDb) async {
  final rows = await quranDb.rawQuery('''
    SELECT unique_word_id, COUNT(*) AS occurrences
    FROM Arabic_Words
    GROUP BY unique_word_id
  ''');

  final counts = <int, int>{};
  for (final row in rows) {
    final id = row['unique_word_id'] as int;
    counts[id] = row['occurrences'] as int;
  }

  return counts;
}

// How often each word occurs in the whole Quran, with the word key as the key.
Future<Map<String, int>> getWordKeyCounts() async {
  final quranDb = await openQuranDb();
  final rows = await quranDb.rawQuery('''
    SELECT u.word_key, COUNT(*) AS occurrences
    FROM Arabic_Words w
    JOIN Unique_Words u ON u.id = w.unique_word_id
    GROUP BY u.word_key
  ''');

  final counts = <String, int>{};
  for (final row in rows) {
    counts[row['word_key'] as String] = row['occurrences'] as int;
  }

  return counts;
}

// The English words of one surah, with "verse:word" as the key.
Future<Map<String, String>> getTranslations(
  Database translationsDb,
  int chapter,
) async {
  final rows = await translationsDb.query(
    'word_translations',
    where: 'chapter = ?',
    whereArgs: [chapter],
  );

  final translations = <String, String>{};
  for (final row in rows) {
    translations['${row['verse']}:${row['word']}'] = row['english'] as String;
  }

  return translations;
}

// How you pronounce the words of one surah, with "verse:word" as the key.
Future<Map<String, String?>> getTransliterations(
  Database translationsDb,
  int chapter,
) async {
  final rows = await translationsDb.query(
    'word_translations',
    where: 'chapter = ?',
    whereArgs: [chapter],
  );

  final transliterations = <String, String?>{};
  for (final row in rows) {
    transliterations['${row['verse']}:${row['word']}'] =
        row['transliteration'] as String?;
  }

  return transliterations;
}

// The most common meanings of each word, with the word key as the key.
Future<Map<String, List<String>>> getMeanings(Database translationsDb) async {
  final rows = await translationsDb.query('meanings', orderBy: 'word_key, rank');

  final meanings = <String, List<String>>{};
  for (final row in rows) {
    final wordKey = row['word_key'] as String;
    meanings.putIfAbsent(wordKey, () => []).add(row['english'] as String);
  }

  return meanings;
}

// True for "[from]" and "(is)", false for "(of) Allah" and "from".
bool isInBrackets(String text) {
  return RegExp(r'^[\[(][^\[\]()]*[\])]$').hasMatch(text.trim());
}

// Only for comparing, never shown: "(of) Allah" and "Allah" are the same.
String plainMeaning(String text) {
  var plain = text.replaceAll(RegExp(r'\([^)]*\)|\[[^\]]*\]'), ' ').trim();
  if (plain.isEmpty) {
    plain = text;
  }
  plain = plain.toLowerCase().replaceAll(RegExp(r"[^a-z'’ -]"), '').trim();
  return plain.replaceFirst(RegExp(r'^(a|an|the) '), '');
}

Future<List<FlashCard>> getKnownWords() async {
  final quranDb = await openQuranDb();
  final counts = await getWordCounts(quranDb);
  final progress = await getProgress();
  final chapters = await getKnownSurah();
  final words = <int, Map<String, Object?>>{};
  final english = <int, String>{};
  final verseWords = <int, List<String>>{};
  final pronunciation = <int, String?>{};
  final translationsDb = await openTranslationsDb();
  final meanings = await getMeanings(translationsDb);

  for (final chapter in chapters) {
    
    final rows = await quranDb.rawQuery('''
  SELECT w.*, s.name_transliterated, u.word_key, t.verse_text, r.arabic as root
  FROM Arabic_Words w
  JOIN Surah s ON s.chapter_number = w.chapter
  JOIN Arabic_Texts t ON t.chapter = w.chapter AND t.verse = w.verse
  JOIN Unique_Words u ON u.id = w.unique_word_id
  LEFT JOIN Roots r ON r.root = u.root
  WHERE w.chapter = ?
  ORDER BY w.verse, w.word
''', [chapter]);

    final translations = await getTranslations(translationsDb, chapter);
    final transliterations = await getTransliterations(translationsDb, chapter);

    // All words of each verse, in order: verse number -> words
    final verses = <int, List<String>>{};
    for (final row in rows) {
      verses
          .putIfAbsent(row['verse'] as int, () => [])
          .add(row['word_arabic'] as String);
    }

    for (final row in rows) {
      final id = row['unique_word_id'] as int;
      final text = translations['${row['verse']}:${row['word']}']!;
      final current = english[id];

      // Take the first place, but prefer one where the translation is not
      // completely between brackets, like "[from]".
      if (current == null || (isInBrackets(current) && !isInBrackets(text))) {
        words[id] = row;
        english[id] = text;
        verseWords[id] = verses[row['verse']]!;
        pronunciation[id] = transliterations['${row['verse']}:${row['word']}'];
      }
    }
  }

  final sorted = words.values.toList();
  sorted.sort((a, b) {
    final countA = counts[a['unique_word_id']]!;
    final countB = counts[b['unique_word_id']]!;
    return countB.compareTo(countA);
  });

  final cards = <FlashCard>[];
  for (final word in sorted) {
    final meaning = english[word['unique_word_id']]!;
    final otherMeanings = (meanings[word['word_key']] ?? <String>[])
        .where((other) => plainMeaning(other) != plainMeaning(meaning))
        .toList();

    cards.add(
      FlashCard(
        uniqueWordId: word['unique_word_id'] as int,
        arabic: word['word_arabic'] as String,
        transliteration: pronunciation[word['unique_word_id']],
        english: meaning,
        otherMeanings: otherMeanings,
        root: word['root'] as String?,
        verseText: word['verse_text'] as String,
        verseWords: verseWords[word['unique_word_id']]!,
        wordNumber: word['word'] as int,
        surahName: word['name_transliterated'] as String,
        verseNumber: word['verse'] as int,
        occurrences: counts[word['unique_word_id']]!,
        wordkey: word['word_key'] as String, 
        progress: progress[word['word_key']],
      ),
    );
  }

  return cards;
}

Future<void> saveProgress(
  String wordKey,
  fsrs.Card card,
  fsrs.Rating rating,
) async {
  final userDb = await openUserDb();
  await userDb.insert(
    'card_progress',
    {
      'word_key': wordKey,
      'state': card.state.value,
      'step': card.step,
      'stability': card.stability,
      'difficulty': card.difficulty,
      'due': card.due.toIso8601String(),
      'last_review': card.lastReview?.toIso8601String(),
    },
    conflictAlgorithm: ConflictAlgorithm.replace,
  );

  await userDb.insert('review_log', {
    'word_key': wordKey,
    'rating': rating.value,
    'reviewed_at': card.lastReview!.toIso8601String(),
  });
}

Future<Map<String, fsrs.Card>> getProgress() async {
  final userDb = await openUserDb();
  final rows = await userDb.query('card_progress');

  final progress = <String, fsrs.Card>{};
  for (final row in rows) {
    final wordKey = row['word_key'] as String;
    progress[wordKey] = fsrs.Card(
      cardId: 0,
      state: fsrs.State.fromValue(row['state'] as int),
      step: row['step'] as int?,
      stability: row['stability'] as double?,
      difficulty: row['difficulty'] as double?,
      due: DateTime.parse(row['due'] as String),
      lastReview: DateTime.parse(row['last_review'] as String),
    );
  }

  return progress;
}

const newWordsPerDay = 10;

Future<int> countNewWordsToday() async {
  final now = DateTime.now();
  final startOfToday = DateTime(now.year, now.month, now.day).toUtc();

  final userDb = await openUserDb();
  final rows = await userDb.rawQuery('''
    SELECT word_key
    FROM review_log
    GROUP BY word_key
    HAVING MIN(reviewed_at) >= ?
  ''', [startOfToday.toIso8601String()]);

  return rows.length;
}

Future<List<FlashCard>> getTodaysCards() async {
  final allCards = await getKnownWords();
  final newWordsLeft = max(0, newWordsPerDay - await countNewWordsToday());
  print('new words left today: $newWordsLeft');

  final dueCards = allCards.where((card) => card.progress != null && card.progress!.due.isBefore(DateTime.now()));
  final newCards = allCards.where((card) => card.progress == null).take(newWordsLeft).toList();
  return [...dueCards, ...newCards];
}

const totalWordsInQuran = 77429;

// The share of all words in the Quran that the user recognizes, from 0 to 100.
Future<double> getRecognizedPercentage() async {
  final counts = await getWordKeyCounts();
  final progress = await getProgress();

  int recognized = 0;
  for (final entry in progress.entries) {
    if (entry.value.state == fsrs.State.review) {
      recognized += counts[entry.key]!;
    }
  }

  return recognized / totalWordsInQuran * 100;
}

Future<Stats> getStats() async {
  final progress = await getProgress();

  int learned = 0;
  int learning = 0;
  for (final card in progress.values) {
    if (card.state == fsrs.State.review) {
      learned++;
    } else {
      learning++;
    }
  }

  return Stats(
    learned: learned,
    learning: learning,
    streak: await getStreak(),
  );
}

// How many days in a row the user has practiced.
Future<int> getStreak() async {
  final userDb = await openUserDb();
  final rows = await userDb.query('review_log', columns: ['reviewed_at']);

  // Every day with at least one card. A Set keeps each day only once.
  final days = <DateTime>{};
  for (final row in rows) {
    final time = DateTime.parse(row['reviewed_at'] as String).toLocal();
    days.add(DateTime(time.year, time.month, time.day));
  }

  final now = DateTime.now();
  var day = DateTime(now.year, now.month, now.day);

  // Not practiced yet today? Then the streak of yesterday still counts.
  if (!days.contains(day)) {
    day = DateTime(day.year, day.month, day.day - 1);
  }

  int streak = 0;
  while (days.contains(day)) {
    streak++;
    day = DateTime(day.year, day.month, day.day - 1);
  }

  return streak;
}

// When there is something to learn again. Null if no surah is ticked.
Future<DateTime?> getNextLessonTime() async {
  final now = DateTime.now();
  final tomorrow = DateTime(now.year, now.month, now.day + 1);

  DateTime? next;
  for (final card in await getKnownWords()) {
    // New words come tomorrow, the others when FSRS says so.
    final time = card.progress == null ? tomorrow : card.progress!.due.toLocal();
    if (next == null || time.isBefore(next)) {
      next = time;
    }
  }

  return next;
}
