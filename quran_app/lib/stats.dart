class Stats {
  Stats({required this.learned, required this.learning, required this.streak});

  final int learned; // words FSRS only brings back after days
  final int learning; // words you have seen, but don't know well yet
  final int streak; // days in a row with at least one card
}
