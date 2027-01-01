import 'package:material_ui/material_ui.dart';
import 'package:quran_app/colors.dart';
import 'package:url_launcher/url_launcher.dart';

const reportEmail = 'kalima.quranapp@gmail.com';
const privacyUrl = 'https://uyc00.github.io/Quran-App/privacy.html';

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('About')),
      body: ListView(
        padding: EdgeInsets.fromLTRB(24, 8, 24, 40),
        children: [
          Text(
            'No translation can fully carry the meaning of the Quran. This app '
            'helps you recognize its words. It does not replace a teacher or a '
            'tafsir.',
            style: TextStyle(fontSize: 16, height: 1.5),
          ),
          SizedBox(height: 28),
          Text(
            'Sources',
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.w600),
          ),
          SizedBox(height: 12),
          _buildSource(
            'Quran text',
            'Uthmani text from the Tanzil Project',
            'https://tanzil.net',
          ),
          _buildSource(
            'Words and roots',
            'Quranic Arabic Corpus, by Kais Dukes',
            'https://corpus.quran.com',
          ),
          _buildSource(
            'Translation and pronunciation',
            'Word by word, from Quran Foundation',
            'https://quran.foundation',
          ),
          _buildSource(
            'Arabic font',
            'Amiri Quran, by the Amiri Project',
            'https://github.com/aliftype/amiri',
          ),
          _buildSource(
            'Learning method',
            'FSRS, by Open Spaced Repetition',
            'https://github.com/open-spaced-repetition',
          ),
          SizedBox(height: 20),
          _buildButton('Report a mistake', () {
            launchUrl(
              Uri.parse('mailto:$reportEmail?subject=Mistake%20in%20Kalima'),
            );
          }),
          SizedBox(height: 12),
          _buildButton('Privacy policy', () {
            launchUrl(
              Uri.parse(privacyUrl),
              mode: LaunchMode.externalApplication,
            );
          }),
          SizedBox(height: 12),
          _buildButton('Licenses', () {
            showLicensePage(context: context);
          }),
        ],
      ),
    );
  }

  Widget _buildSource(String title, String text, String link) {
    return Card(
      margin: EdgeInsets.only(bottom: 12),
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        onTap: () {
          launchUrl(Uri.parse(link), mode: LaunchMode.externalApplication);
        },
        contentPadding: EdgeInsets.symmetric(horizontal: 20, vertical: 6),
        title: Text(title, style: TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text(
          '$text\n${link.replaceFirst('https://', '')}',
          style: TextStyle(color: softText, height: 1.4),
        ),
        trailing: Icon(Icons.open_in_new, size: 18, color: softText),
      ),
    );
  }

  Widget _buildButton(String label, VoidCallback onPressed) {
    return OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        foregroundColor: deepGreen,
        side: BorderSide(color: deepGreen),
        padding: EdgeInsets.symmetric(vertical: 16),
      ),
      child: Text(label, style: TextStyle(fontSize: 16)),
    );
  }
}
