


class Surah {
  Surah({required this.number, 
  required this.nameArabic, 
  required this.nameTransliterated, 
  required this.nameEnglish, 
  required this.ayahCount});


  final int number;
  final String nameArabic;
  final String nameTransliterated;
  final String nameEnglish;
  final int ayahCount;

   factory Surah.fromMap(Map<String, Object?> row){
    return Surah(
      number: row['chapter_number'] as int,
      nameArabic: row['name_arabic'] as String,
      nameTransliterated: row['name_transliterated'] as String,
      nameEnglish: row['name_english'] as String,
      ayahCount: row['ayah_count'] as int
    );
   }

}