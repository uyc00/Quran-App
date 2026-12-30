import 'package:material_ui/material_ui.dart';
import 'package:quran_app/colors.dart';
import 'package:quran_app/database.dart';
import 'package:quran_app/flash_card.dart';
import 'package:quran_app/rating_help.dart';
import 'package:fsrs/fsrs.dart' as fsrs;

import 'dart:math';

class FlashCardScreen extends StatefulWidget {
  const new({super.key});

  @override
  State<FlashCardScreen> createState() => _FlashCardScreenState();
}

class _FlashCardScreenState extends State<FlashCardScreen> {
  bool _isFlipped = false;
  int _cardIndex = 0;
  final _scheduler = fsrs.Scheduler();
  final _finished = <FlashCard>{}; // words that are done for this lesson
  late final Future<List<FlashCard>> _flashcard;

  @override
  void initState() {
    super.initState();
    _flashcard = getTodaysCards();
  }

  void _rateCard(fsrs.Rating rating, FlashCard card, List<FlashCard> cards) {
    final fsrsCard = card.progress ?? fsrs.Card(cardId: card.uniqueWordId);
    final result = _scheduler.reviewCard(fsrsCard, rating);
    saveProgress(card.wordkey, result.card, rating);

    card.progress = result.card;
    if (result.card.state == fsrs.State.review) {
      _finished.add(card);
    } else {
      // Not learned yet: back of the pile, so it returns in this lesson.
      cards.add(card);
    }

    setState(() {
      _cardIndex++;
      _isFlipped = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text("Today's lesson"),
        actions: [
          IconButton(
            onPressed: () {
              showRatingHelp(context);
            },
            icon: Icon(Icons.help_outline, color: softText),
          ),
        ],
      ),
      body: FutureBuilder(
        future: _flashcard,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(child: Text('Error: ${snapshot.error}'));
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final cards = snapshot.data!;
          if (cards.isEmpty) {
            return const Center(child: Text('Nothing to learn right now'));
          }
          if (_cardIndex == cards.length) {
            return _buildDone(cards);
          }

          final card = cards[_cardIndex];
          return SafeArea(
            child: Padding(
              padding: EdgeInsets.fromLTRB(24, 8, 24, 16),
              child: Column(
                children: [
                  _buildProgress(cards),
                  SizedBox(height: 20),
                  Expanded(child: Center(child: _buildCard(card))),
                  SizedBox(height: 20),
                  Visibility(
                    visible: _isFlipped,
                    maintainSize: true,
                    maintainAnimation: true,
                    maintainState: true,
                    child: _buildRatingButtons(card, cards),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  // After the last card.
  Widget _buildDone(List<FlashCard> cards) {
    // A Set has no duplicates, so an "Again" word counts only once.
    final numberOfWords = cards.toSet().length;

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.all(24),
        child: Column(
          children: [
            Spacer(),
            Icon(Icons.check_circle, size: 88, color: deepGreen),
            SizedBox(height: 24),
            Text(
              'Well done',
              style: TextStyle(fontSize: 34, fontWeight: FontWeight.w600),
            ),
            SizedBox(height: 8),
            Text(
              'You practiced $numberOfWords ${numberOfWords == 1 ? 'word' : 'words'} in this lesson',
              style: TextStyle(fontSize: 16, color: softText),
            ),
            Spacer(),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () {
                  Navigator.pop(context);
                },
                style: FilledButton.styleFrom(
                  backgroundColor: deepGreen,
                  padding: EdgeInsets.symmetric(vertical: 18),
                ),
                child: Text('Back to home', style: TextStyle(fontSize: 17)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildProgress(List<FlashCard> cards) {
    // A Set has no duplicates, so a word that comes back counts only once.
    final total = cards.toSet().length;

    return Column(
      children: [
        LinearProgressIndicator(
          value: _finished.length / total,
          minHeight: 6,
          borderRadius: BorderRadius.circular(3),
        ),
        SizedBox(height: 8),
        Text(
          '${_finished.length} of $total words done',
          style: TextStyle(fontSize: 14, color: softText),
        ),
      ],
    );
  }

  Widget _buildCard(FlashCard card) {
    return GestureDetector(
      onTap: () {
        setState(() {
          _isFlipped = !_isFlipped;
        });
      },
      child: TweenAnimationBuilder<double>(
        key: ValueKey(_cardIndex),
        tween: Tween(begin: 0, end: _isFlipped ? pi : 0),
        duration: Duration(milliseconds: 400),
        builder: (context, angle, child) {
          return Transform(
            alignment: Alignment.center,
            transform: Matrix4.identity()
              ..setEntry(3, 2, 0.001)
              ..rotateY(angle),
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: 360, maxHeight: 560),
              child: SizedBox.expand(
                child: Card(
                  child: angle > pi / 2 ? _buildBack(card) : _buildFront(card),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildRatingButtons(FlashCard card, List<FlashCard> cards) {
    return Row(
      children: [
        _ratingButton('Again', againColor, againText, () {
          _rateCard(fsrs.Rating.again, card, cards);
        }),
        SizedBox(width: 8),
        _ratingButton('Hard', hardColor, hardText, () {
          _rateCard(fsrs.Rating.hard, card, cards);
        }),
        SizedBox(width: 8),
        _ratingButton('Good', goodColor, deepGreen, () {
          _rateCard(fsrs.Rating.good, card, cards);
        }),
        SizedBox(width: 8),
        _ratingButton('Easy', deepGreen, Colors.white, () {
          _rateCard(fsrs.Rating.easy, card, cards);
        }),
      ],
    );
  }

  Widget _ratingButton(
    String label,
    Color background,
    Color textColor,
    VoidCallback onPressed,
  ) {
    return Expanded(
      child: ElevatedButton(
        onPressed: onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: background,
          foregroundColor: textColor,
          elevation: 0,
          padding: EdgeInsets.symmetric(vertical: 14),
        ),
        child: Text(label),
      ),
    );
  }

  Widget _buildFront(FlashCard card) {
    return Column(
      children: [
        SizedBox(height: 100),
        Text(
          card.arabic,
          style: TextStyle(fontSize: 48, fontFamily: 'AmiriQuran'),
        ),
        SizedBox(height: 30),
        if (card.transliteration != null) ...[
          Text(
            card.transliteration!,
            style: TextStyle(fontSize: 20, color: softText),
          ),
          SizedBox(height: 25),
        ],
        Text(
          'Example from: ${card.surahName}',
          style: TextStyle(fontSize: 16, color: softText),
        ),
        SizedBox(height: 4),
        Text(
          'Occurs ${card.occurrences} times',
          style: TextStyle(fontSize: 14, color: softText),
        ),
        Spacer(),
        Text('Tap to flip', style: TextStyle(fontSize: 12, color: softText)),
        SizedBox(height: 24),
      ],
    );
  }

  List<TextSpan> _colorVerse(FlashCard card) {
    final green = Theme.of(context).colorScheme.primary;
    final pieces = <TextSpan>[];

    for (int i = 0; i < card.verseWords.length; i++) {
      final word = card.verseWords[i];

      if (i > 0) {
        pieces.add(TextSpan(text: ' '));
      }

      if (i == card.wordNumber - 1) {
        pieces.add(TextSpan(text: word, style: TextStyle(color: green)));
      } else {
        pieces.add(TextSpan(text: word));
      }
    }

    return pieces;
  }

  Widget _buildBack(FlashCard card) {
    return Transform(
      alignment: Alignment.center,
      transform: Matrix4.rotationY(pi),
      child: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(24, 60, 24, 20),
              child: SizedBox(
                width: double.infinity,
                child: _buildAnswer(card),
              ),
            ),
          ),
          SizedBox(height: 12),
          Text('Tap to flip', style: TextStyle(fontSize: 12, color: softText)),
          SizedBox(height: 24),
        ],
      ),
    );
  }

  Widget _buildAnswer(FlashCard card) {
    return Column(
      children: [
        Text(
          card.english,
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 36),
        ),
        SizedBox(height: 4),
        Text(
          card.arabic,
          style: TextStyle(fontSize: 28, fontFamily: 'AmiriQuran'),
        ),
        SizedBox(height: 20),
        if (card.root != null)
          Text(
            'Root: ${card.root}',
            style: TextStyle(fontSize: 18, color: softText),
          ),
        SizedBox(height: 25),
        Text.rich(
          TextSpan(children: _colorVerse(card)),
          textAlign: TextAlign.center,
          textDirection: TextDirection.rtl,
          style: TextStyle(
            fontSize: 24,
            color: softText,
            fontFamily: 'AmiriQuran',
            height: 1.9,
          ),
        ),
        SizedBox(height: 8),
        Text(
          '${card.surahName}, verse ${card.verseNumber}',
          style: TextStyle(fontSize: 14, color: softText),
        ),
        if (card.otherMeanings.isNotEmpty) ...[
          SizedBox(height: 20),
          Text(
            'Elsewhere also translated as: ${card.otherMeanings.join(' · ')}',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 14, color: softText),
          ),
        ],
      ],
    );
  }
}
