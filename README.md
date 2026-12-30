# Quran App

A free Flutter app that teaches you the words of the Quran surahs you already know.

Many Muslims know surahs by heart without knowing what the words mean. In this app you tick the surahs you know. It then teaches you exactly those words, starting with the ones that occur most often in the whole Quran.

> In development. iPhone first, Android later.

| Home | Front | Back |
|---|---|---|
| ![Home](screenshots/home.png) | ![Front of a card](screenshots/front.png) | ![Back of a card](screenshots/back.png) |

## What it does

- **Your own surahs:** you only learn words from surahs you have ticked.
- **Most frequent first:** the 100 most common words make up about half of all words in the Quran.
- **Words in context:** every card shows the word in a verse, with the word itself in green.
- **Spaced repetition:** the [FSRS](https://github.com/open-spaced-repetition) algorithm decides when a word comes back.
- **A daily limit:** at most 10 new words a day.
- **Progress:** the share of the Quran's words you recognize, and how many days in a row you practiced.
- **On your phone:** no account, and your progress stays on your device. After the first start it works offline.

## Built with

| Part | Technology |
|---|---|
| App | Flutter, Dart |
| Storage | SQLite (`sqflite`) |
| Repetition | `fsrs` |
| Data preparation | Python, SQLite |
| Serving the translations | GitHub Actions, Cloudflare Workers |

The app uses three databases:

- `quran.db`: the Quran text, words, roots and grammar. Read-only.
- `translations.db`: the translation and pronunciation of every word. Downloaded by the app and refreshed in the background.
- `user.db`: your surahs, your progress and a log of every review. Made on the phone.

## How the data is put together

The data comes from three sources that were not made for each other. Python scripts in [`data`](data) combine them into one database.

- The Tanzil text and the Quranic Arabic Corpus divide 4 of the 6,236 verses into words differently. After solving those, both have exactly **77,429 words**.
- Words that are the same apart from their case ending or attached parts share one card. That turns 77,429 words into **8,693 cards**.
- The translations come from another source with its own Arabic text. A script compares that text with ours for **every word**, so that each translation sits next to the right word. It compares the main letters, because editions write vowels and some letters differently. It found no differences.

Translations are always shown exactly as the source wrote them. The app never makes or changes a translation.

## How the translations stay up to date

The translations may not be shipped inside the app and have to be refreshed every week.

1. Every three days, a GitHub Action downloads them and builds `translations.db`.
2. It compares every word with the Quran text again. If one word does not match, it stops and nothing is published.
3. The file goes to a Cloudflare Worker, which only gives it to the app.
4. The app checks for a new version every five days. It only uses a file that is complete.

## Run it yourself

The translations are not in this repository, because they may not be shared here. You need your own keys from [Quran Foundation](https://quran.foundation) to download them.

```bash
# 1. Download the translations and build translations.db
cd data
python3 -m venv .venv
.venv/bin/pip install requests python-dotenv beautifulsoup4 lxml
cp .env-example .env                      # fill in your own keys
.venv/bin/python scrape_translations.py
.venv/bin/python build_translations.py

# 2. Put them on your own Cloudflare Worker
cd ../server
mkdir -p public && cp ../data/translations.db public/
npx wrangler@4 deploy
npx wrangler@4 secret put APP_KEY         # a password you choose

# 3. Start the app
cd ../quran_app
cp env-example.json env.json              # fill in the same password
flutter pub get
flutter run --dart-define-from-file=env.json
```

Change the address in `quran_app/lib/translations.dart` to that of your own Worker.

`quran.db` is already included. To build it again, run `build_db.py` and then `ETL.py` in `data`, and copy the result to `quran_app/assets`.

## Sources

- **Quran text:** [Tanzil Project](https://tanzil.net), Uthmani text
- **Words, roots and grammar:** [Quranic Arabic Corpus](https://corpus.quran.com), by Kais Dukes
- **Translation and pronunciation:** [Quran Foundation](https://quran.foundation)
- **Arabic font:** [Amiri Quran](https://github.com/aliftype/amiri)
- **Spaced repetition:** [FSRS](https://github.com/open-spaced-repetition), by Open Spaced Repetition

No translation can fully carry the meaning of the Quran. This app helps you recognize its words. It does not replace a teacher or a tafsir.

## License

The code in this repository is not licensed for reuse. The Quran text, the corpus and the font have their own licenses, see [`quran_app/assets/licenses`](quran_app/assets/licenses).
