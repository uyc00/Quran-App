

import 'package:fsrs/fsrs.dart' as fsrs;

class FlashCard {

  FlashCard({required this.uniqueWordId, required this.arabic, required this.transliteration, required this.english, required this.otherMeanings, required this.root, required this.verseText, required this.verseWords, required this.wordNumber, required this.surahName, required this.verseNumber, required this.occurrences, required this.wordkey, required this.progress});

  final int uniqueWordId;
  final String arabic;
  final String? transliteration;
  final String english;
  final List<String> otherMeanings;
  final String? root;
  final String verseText;
  final List<String> verseWords;
  final int wordNumber;
  final String surahName;
  final int verseNumber;
  final int occurrences;
  final String wordkey;
  fsrs.Card? progress;

}