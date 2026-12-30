"""Build translations.db from translations_en.json and quran.db.

This file is separate from quran.db on purpose: the translations may not be
shipped inside the app. In the released app they are downloaded instead.
"""

import json
import os
import re
import shutil
import sqlite3
from collections import Counter, defaultdict

BASE = os.path.dirname(os.path.abspath(__file__))
QURAN_DB = os.path.join(BASE, "quran.db")
JSON_PATH = os.path.join(BASE, "translations_en.json")
OUTPUT_DB = os.path.join(BASE, "translations.db")
APP_DB = os.path.join(BASE, "..", "quran_app", "assets", "translations.db")

MAX_MEANINGS = 3
MIN_SHARE = 0.10  # a meaning must make up at least 10% to get on the card


def subject_ending(verb_features, suffix_features):
    """Same rule as in ETL.py: is this suffix part of the verb form itself?"""
    verb = verb_features.split("|")
    pron = next((p[5:] for p in suffix_features.split("|") if p.startswith("PRON:")), None)
    if pron is None or "POS:V" not in verb:
        return False
    for person in verb:
        if person in ("3MS", "3FS"):
            return False
        if person == pron:
            return True
        if len(person) == 3 and person[-1] == "D" and pron == person[0] + "D":
            return True
    return False


def stands_alone(parts):
    """True if nothing is attached to the word, except perhaps "the" (al-)."""
    previous = None
    for features in parts:
        if features.startswith("STEM"):
            previous = features
        elif previous and subject_ending(previous, features):
            previous = None
        elif features != "PREFIX|Al+":
            return False
    return True


def group_key(text):
    """"Not" = "not", "(is) better" = "better", "a day" = "day": only for counting."""
    without_brackets = re.sub(r"\([^)]*\)|\[[^\]]*\]", " ", text)
    words = re.findall(r"[\w'’-]+", without_brackets.lower())
    words = words or re.findall(r"[\w'’-]+", text.lower())
    if len(words) > 1 and words[0] in ("a", "an", "the"):
        words = words[1:]
    return " ".join(words)


def best_spelling(variants):
    """Pick one existing translation from a group. The wording is never changed."""
    def score(text):
        plain = "(" not in text and "[" not in text
        clean = text[-1:].isalnum()
        return (plain, clean, text[:1].islower(), variants[text])
    return max(variants, key=score)


def meanings_for(translations):
    """The one to three most common meanings, as (text, share)."""
    groups = defaultdict(Counter)
    for text in translations:
        groups[group_key(text)][text] += 1
    ranked = sorted(groups.values(), key=lambda g: -sum(g.values()))
    result = []
    for group in ranked[:MAX_MEANINGS]:
        share = sum(group.values()) / len(translations)
        if result and share < MIN_SHARE:
            break
        result.append((best_spelling(group), round(share, 3)))
    return result


with open(JSON_PATH, encoding="utf-8") as f:
    source = json.load(f)
english = {(w["chapter"], w["verse"], w["word"]): w["english"].strip() for w in source}
transliteration = {
    (w["chapter"], w["verse"], w["word"]): w.get("transliteration") for w in source
}

quran = sqlite3.connect(QURAN_DB)
parts_by_word = defaultdict(list)
for chapter, verse, word, features in quran.execute(
    """SELECT chapter, verse, word, features FROM Arabic_Grammar
       ORDER BY chapter, verse, word, word_part"""
):
    parts_by_word[(chapter, verse, word)].append(features)

places = defaultdict(list)  # word_key -> translations where the word stands alone
for chapter, verse, word, word_key in quran.execute(
    """SELECT a.chapter, a.verse, a.word, u.word_key
       FROM Arabic_Words a JOIN Unique_Words u ON u.id = a.unique_word_id
       ORDER BY a.chapter, a.verse, a.word"""
):
    location = (chapter, verse, word)
    translations = places[word_key]
    if stands_alone(parts_by_word[location]):
        translations.append(english[location])
quran.close()

meaning_rows = []
without_meaning = 0
for word_key, translations in places.items():
    if not translations:
        # never stands alone: the card shows the whole word from a verse instead
        without_meaning += 1
        continue
    for rank, (text, share) in enumerate(meanings_for(translations), start=1):
        meaning_rows.append((word_key, rank, text, share))

if os.path.exists(OUTPUT_DB):
    os.remove(OUTPUT_DB)
conn = sqlite3.connect(OUTPUT_DB)
conn.executescript(
    """
    CREATE TABLE word_translations(
        chapter INTEGER NOT NULL,
        verse   INTEGER NOT NULL,
        word    INTEGER NOT NULL,
        english TEXT    NOT NULL,
        transliteration TEXT,
        PRIMARY KEY (chapter, verse, word)
    );
    CREATE TABLE meanings(
        word_key TEXT    NOT NULL,   -- same as Unique_Words.word_key in quran.db
        rank     INTEGER NOT NULL,   -- 1 = most common
        english  TEXT    NOT NULL,
        share    REAL    NOT NULL,
        PRIMARY KEY (word_key, rank)
    );
    """
)
conn.executemany(
    "INSERT INTO word_translations VALUES (?, ?, ?, ?, ?)",
    [(*loc, text, transliteration[loc]) for loc, text in english.items()],
)
conn.executemany("INSERT INTO meanings VALUES (?, ?, ?, ?)", meaning_rows)
conn.commit()
conn.close()

print("translated words:", len(english))
print("cards with meanings:", len(places) - without_meaning)
print("cards that show the whole word:", without_meaning)
print("words with pronunciation:", sum(1 for t in transliteration.values() if t))

shutil.copyfile(OUTPUT_DB, APP_DB)
print("copied to the app")
