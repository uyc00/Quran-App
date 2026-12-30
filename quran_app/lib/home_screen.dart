import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:quran_app/about_screen.dart';
import 'package:quran_app/colors.dart';
import 'package:quran_app/database.dart';
import 'package:quran_app/flash_card.dart';
import 'package:quran_app/flash_card_screen.dart';
import 'package:quran_app/stats.dart';
import 'package:quran_app/surah_list_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {

  late Future<List<FlashCard>> _todaysCards;
  late Future<double> _percentage;
  late Future<Stats> _stats;
  late Future<DateTime?> _nextLesson;
  late final Timer _timer;
  late final AppLifecycleListener _listener;

  @override
  void initState() {
    super.initState();
    _loadData();

    // Words can become due while Home is open, or while the app is in the
    // background. So look again every minute, and when the user comes back.
    _timer = Timer.periodic(Duration(minutes: 1), (_) => _refresh());
    _listener = AppLifecycleListener(onResume: _refresh);
  }

  @override
  void dispose() {
    _timer.cancel();
    _listener.dispose();
    super.dispose();
  }

  void _loadData() {
    _todaysCards = getTodaysCards();
    _percentage = getRecognizedPercentage();
    _stats = getStats();
    _nextLesson = getNextLessonTime();
  }

  void _refresh() {
    setState(() {
      _loadData();
    });
  }

  Future<void> _openScreen(Widget screen) async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => screen),
    );

    // The user is back: the numbers may have changed.
    if (mounted) {
      _refresh();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: FutureBuilder(
        future: _todaysCards,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(child: Text('Error: ${snapshot.error}'));
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          final numberOfCards = snapshot.data!.length;
          return SafeArea(
            child: Padding(
              padding: EdgeInsets.fromLTRB(24, 24, 24, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // On a small phone this part can scroll.
                  Expanded(child: SingleChildScrollView(child: _buildTop())),
                  SizedBox(height: 16),
                  if (numberOfCards == 0) _buildNextLesson(),
                  _buildStartButton(numberOfCards),
                  SizedBox(height: 12),
                  _buildSurahsButton(),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  // Shown when there is nothing to learn: tells you when there is.
  Widget _buildNextLesson() {
    return FutureBuilder(
      future: _nextLesson,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done &&
            !snapshot.hasData) {
          return const SizedBox();
        }

        return Padding(
          padding: EdgeInsets.only(bottom: 16),
          child: SizedBox(
            width: double.infinity,
            child: Text(
              _nextLessonText(snapshot.data),
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 15, color: softText),
            ),
          ),
        );
      },
    );
  }

  String _nextLessonText(DateTime? next) {
    if (next == null) {
      return 'Choose the surahs you know to start learning.';
    }

    final now = DateTime.now();
    final minutes = next.difference(now).inMinutes + 1;
    if (minutes <= 1) {
      return 'All done for now. Your next words are almost ready.';
    }
    if (minutes < 60) {
      return 'All done for now. Your next words are ready in $minutes minutes.';
    }

    // Count whole days in UTC, so a change to summer time doesn't matter.
    final today = DateTime.utc(now.year, now.month, now.day);
    final days = DateTime.utc(next.year, next.month, next.day)
        .difference(today)
        .inDays;
    if (days == 0) {
      return 'All done for now. More words later today.';
    }
    if (days == 1) {
      return 'All done for today. More words tomorrow.';
    }
    return 'All done for now. Your next words are ready in $days days.';
  }

  Widget _buildTop() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Salaam',
              style: TextStyle(fontSize: 34, fontWeight: FontWeight.w600),
            ),
            IconButton(
              onPressed: () {
                _openScreen(AboutScreen());
              },
              icon: Icon(Icons.info_outline, color: softText),
            ),
          ],
        ),
        SizedBox(height: 4),
        Text(
          'Learn the words of the surahs you know',
          style: TextStyle(fontSize: 16, color: softText),
        ),
        SizedBox(height: 28),
        _buildProgressCard(),
        SizedBox(height: 12),
        _buildStats(),
      ],
    );
  }

  Widget _buildStats() {
    return FutureBuilder(
      future: _stats,
      builder: (context, snapshot) {
        final stats = snapshot.data;
        return Row(
          children: [
            _buildTile(stats?.learned ?? 0, 'learned'),
            SizedBox(width: 12),
            _buildTile(stats?.learning ?? 0, 'learning'),
            SizedBox(width: 12),
            _buildTile(stats?.streak ?? 0, 'day streak'),
          ],
        );
      },
    );
  }

  // Expanded gives all three tiles the same width.
  Widget _buildTile(int number, String label) {
    return Expanded(
      child: Card(
        margin: EdgeInsets.zero,
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: 18),
          child: Column(
            children: [
              Text(
                '$number',
                style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w600,
                  color: deepGreen,
                ),
              ),
              SizedBox(height: 2),
              Text(label, style: TextStyle(fontSize: 14, color: softText)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildProgressCard() {
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: EdgeInsets.all(24),
        child: FutureBuilder(
          future: _percentage,
          builder: (context, snapshot) {
            final percentage = snapshot.data ?? 0;
            return Column(
              children: [
                Text(
                  'You recognize',
                  style: TextStyle(fontSize: 16, color: softText),
                ),
                SizedBox(height: 20),
                _buildCircle(percentage.toDouble()),
                SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  child: Text(
                    'of the words in the Quran',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 16, color: softText),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  // A Stack puts things on top of each other: the text on the circle.
  Widget _buildCircle(double percentage) {
    return SizedBox(
      width: 180,
      height: 180,
      child: Stack(
        fit: StackFit.expand,
        children: [
          CircularProgressIndicator(
            value: percentage / 100,
            strokeWidth: 14,
            strokeCap: StrokeCap.round,
            color: deepGreen,
            backgroundColor: sand,
          ),
          Center(
            child: Text(
              '${percentage.toStringAsFixed(1)}%',
              style: TextStyle(
                fontSize: 38,
                fontWeight: FontWeight.w600,
                color: deepGreen,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStartButton(int numberOfCards) {
    return SizedBox(
      width: double.infinity,
      child: FilledButton(
        // Without an onPressed, Flutter makes the button grey.
        onPressed: numberOfCards == 0
            ? null
            : () {
                _openScreen(FlashCardScreen());
              },
        style: FilledButton.styleFrom(
          backgroundColor: deepGreen,
          padding: EdgeInsets.symmetric(vertical: 18),
        ),
        child: Text(
          numberOfCards == 0
              ? 'Start lesson'
              : 'Start lesson · $numberOfCards ${numberOfCards == 1 ? 'word' : 'words'}',
          style: TextStyle(fontSize: 17),
        ),
      ),
    );
  }

  Widget _buildSurahsButton() {
    return SizedBox(
      width: double.infinity,
      child: OutlinedButton(
        onPressed: () {
          _openScreen(SurahListScreen());
        },
        style: OutlinedButton.styleFrom(
          foregroundColor: deepGreen,
          side: BorderSide(color: deepGreen),
          padding: EdgeInsets.symmetric(vertical: 18),
        ),
        child: Text('My surahs', style: TextStyle(fontSize: 17)),
      ),
    );
  }
}
