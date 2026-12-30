import 'package:material_ui/material_ui.dart';
import 'package:quran_app/colors.dart';

// The panel that explains the four buttons.
void showRatingHelp(BuildContext context) {
  showModalBottomSheet(
    context: context,
    backgroundColor: paper,
    isScrollControlled: true, // as tall as the text needs
    showDragHandle: true,
    useSafeArea: true,
    builder: (context) => const RatingHelp(),
  );
}

class RatingHelp extends StatelessWidget {
  const RatingHelp({super.key});

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(24, 0, 24, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'How well did you know it?',
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.w600),
            ),
            SizedBox(height: 8),
            Text(
              'Think of the meaning first, then flip the card and choose. '
              'Be honest: it only decides when you see the word again.',
              style: TextStyle(fontSize: 15, height: 1.4, color: softText),
            ),
            SizedBox(height: 24),
            _buildRating(
              'Again',
              againColor,
              againText,
              "I didn't know it",
              'The word starts over and returns in this lesson.',
            ),
            _buildRating(
              'Hard',
              hardColor,
              hardText,
              'I knew it, but only just',
              'A new word returns in this lesson. A word you learned before '
                  'comes back sooner than with Good.',
            ),
            _buildRating(
              'Good',
              goodColor,
              deepGreen,
              'I knew it',
              'A new word returns once more to be sure. After that you '
                  "won't see it for days.",
            ),
            _buildRating(
              'Easy',
              deepGreen,
              Colors.white,
              'I knew it right away',
              "You won't see it for a longer time.",
            ),
            SizedBox(height: 4),
            Text(
              "Not sure between Again and Hard? If you didn't know the "
              'meaning, choose Again.',
              style: TextStyle(fontSize: 15, height: 1.4, color: softText),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRating(
    String label,
    Color background,
    Color textColor,
    String title,
    String text,
  ) {
    return Padding(
      padding: EdgeInsets.only(bottom: 20),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 72,
            padding: EdgeInsets.symmetric(vertical: 8),
            decoration: BoxDecoration(
              color: background,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: TextStyle(color: textColor, fontWeight: FontWeight.w500),
            ),
          ),
          SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                ),
                SizedBox(height: 2),
                Text(
                  text,
                  style: TextStyle(fontSize: 15, height: 1.4, color: softText),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
