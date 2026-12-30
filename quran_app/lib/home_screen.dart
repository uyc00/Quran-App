import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:quran_app/about_screen.dart';
import 'package:quran_app/colors.dart';
import 'package:quran_app/database.dart';
import 'package:quran_app/flash_card.dart';
import 'package:quran_app/flash_card_screen.dart';
import 'package:quran_app/stats.dart';
import 'package:quran_app/translations.dart';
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
    _nextLesson = getNextLessonTime()..ignore();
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
          final isLoading = snapshot.connectionState == ConnectionState.waiting;
          if (!snapshot.hasData && isLoading) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.error is TranslationsUnavailable) {
            return _buildNoInternet();
          }
          if (snapshot.hasError) {
            return Center(child: Text('Error: ${snapshot.error}'));
          }

          final numberOfCards = snapshot.data!.length;
          return SafeArea(
            child: Padding(
              padding: EdgeInsets.fromLTRB(24, 24, 24, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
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

  Widget _buildNoInternet() {
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.all(24),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.wifi_off, size: 56, color: softText),
              SizedBox(height: 20),
              Text(
                'One moment online',
                style: TextStyle(fontSize: 24, fontWeight: FontWeight.w600),
              ),
              SizedBox(height: 8),
              Text(
                'The translations are downloaded once. After that you can '
                'learn without internet.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 16, height: 1.4, color: softText),
              ),
              SizedBox(height: 24),
              FilledButton(
                onPressed: _refresh,
                style: FilledButton.styleFrom(
                  backgroundColor: deepGreen,
                  padding: EdgeInsets.symmetric(vertical: 16, horizontal: 32),
                ),
                child: Text('Try again', style: TextStyle(fontSize: 17)),
              ),
            ],
          ),
        ),
      ),
    );
  }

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
