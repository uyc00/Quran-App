import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:quran_app/colors.dart';
import 'package:quran_app/home_screen.dart';

void main() {
  LicenseRegistry.addLicense(_ownLicenses);
  runApp(const MyApp());
}

// Flutter collects the licenses of all packages by itself.
// These are the ones it doesn't know about.
Stream<LicenseEntry> _ownLicenses() async* {
  const files = {
    'Tanzil Quran Text': 'tanzil.txt',
    'Quranic Arabic Corpus': 'quranic_arabic_corpus.txt',
    'Amiri Quran': 'amiri_quran.txt',
  };

  for (final entry in files.entries) {
    final text = await rootBundle.loadString('assets/licenses/${entry.value}');
    yield LicenseEntryWithLineBreaks([entry.key], text);
  }
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      home: HomeScreen(),
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: deepGreen),
        scaffoldBackgroundColor: cream,
        appBarTheme: AppBarTheme(
          backgroundColor: cream,
          scrolledUnderElevation: 0,
        ),
        cardTheme: CardThemeData(
          color: paper,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
            side: BorderSide(color: sand),
          ),
        ),
      ),
    );
  }
}
