import 'package:material_ui/material_ui.dart';
import 'package:quran_app/colors.dart';
import 'package:quran_app/database.dart';
import 'package:quran_app/surah.dart';

class SurahListScreen extends StatefulWidget {
  const SurahListScreen({super.key});

  @override
  State<SurahListScreen> createState() => _SurahListScreenState();
}

class _SurahListScreenState extends State<SurahListScreen> {
  late final Future<List<Surah>> _surahs;
  Set<int> _knownSurah = {};

  Future<void> retrieveKnownSurahsList() async{
    Set<int> knownSurahsFromDb = await getKnownSurah();
    setState(() {
      _knownSurah = knownSurahsFromDb;
    });
  }


  @override
  void initState() {
    super.initState();
    _surahs = getSurah();
    retrieveKnownSurahsList();
    
  }

  void _toggleSurah(Surah surah) {
    setState(() {
      if (_knownSurah.contains(surah.number)) {
        _knownSurah.remove(surah.number);
        removeKnownSurah(surah.number);
      } else {
        _knownSurah.add(surah.number);
        addKnownSurah(surah.number);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('My surahs')),
      body: FutureBuilder<List<Surah>>(
        future: _surahs,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(child: Text('Error: ${snapshot.error}'));
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          final surahs = snapshot.data!;
          return ListView.separated(
            itemCount: surahs.length,
            separatorBuilder: (context, index) => Divider(
              height: 1,
              color: sand,
              indent: 24,
              endIndent: 24,
            ),
            itemBuilder: (context, index) => _buildSurah(surahs[index]),
          );
        },
      ),
    );
  }

  Widget _buildSurah(Surah surah) {
    final isKnown = _knownSurah.contains(surah.number);

    return ListTile(
      onTap: () {
        _toggleSurah(surah);
      },
      contentPadding: EdgeInsets.symmetric(horizontal: 24, vertical: 4),
      leading: CircleAvatar(
        radius: 20,
        backgroundColor: isKnown ? deepGreen : sand,
        foregroundColor: isKnown ? Colors.white : hardText,
        child: Text('${surah.number}', style: TextStyle(fontSize: 14)),
      ),
      title: Text(surah.nameTransliterated),
      subtitle: Text(
        '${surah.nameEnglish} · ${surah.ayahCount} verses',
        style: TextStyle(color: softText),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            surah.nameArabic,
            style: TextStyle(
              fontSize: 20,
              fontFamily: 'AmiriQuran',
              height: 1.6,
            ),
          ),
          SizedBox(width: 12),
          Icon(
            isKnown ? Icons.check_circle : Icons.circle_outlined,
            color: isKnown ? deepGreen : softText,
          ),
        ],
      ),
    );
  }
}
