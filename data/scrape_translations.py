
import json
import os
import sqlite3 
import unicodedata

import requests
from dotenv import load_dotenv

BASE = os.path.dirname(os.path.abspath(__file__))
DB_PATH = os.path.join(BASE, "quran.db")
OUTPUT_PATH = os.path.join(BASE, "translations_en.json")
REPORT_PATH = os.path.join(BASE, "check_report.txt")

TOKEN_URL = "https://oauth2.quran.foundation/oauth2/token"
API_URL = "https://apis.quran.foundation/content/api/v4"
ENGLISH_ID = 59
TRANSLITERATION_ID = 60  # how you pronounce each word
QURAN_CORE_ID = 1  # their own Arabic text, word by word


def get_token(client_id, client_secret):
    response = requests.post(
        TOKEN_URL,
        auth=(client_id, client_secret),
        data={"grant_type": "client_credentials", "scope": "content.sync.read"},
        timeout=30,
    )
    print("token:", response.status_code)
    response.raise_for_status()
    return response.json()["access_token"]


def get_snapshot(client_id, token, group, resource_id):
    """The room: show the key card, get a whole list in one go."""
    response = requests.get(
        f"{API_URL}/resources/snapshots/{group}/{resource_id}",
        headers={"x-auth-token": token, "x-client-id": client_id},
        timeout=300,
    )
    print(f"{group}:", response.status_code)
    response.raise_for_status()
    return response.json()["records"]


def read_translations(records):
    words = []
    for record in records:
        if record["char_type_name"] != "word":
            continue
        chapter, verse = record["verse_key"].split(":")
        words.append(
            {
                "chapter": int(chapter),
                "verse": int(verse),
                "word": record["position"],
                "english": record["text"],
                "word_id": record["word_id"],
            }
        )
    words.sort(key=lambda w: (w["chapter"], w["verse"], w["word"]))
    return words


def add_transliterations(words, records):
    """Give every word its pronunciation, looked up with the same word_id."""
    by_id = {
        r["word_id"]: (r["verse_key"], r["position"], r["text"])
        for r in records
        if r["char_type_name"] == "word"
    }
    missing = 0
    wrong_place = 0
    for w in words:
        verse_key, position, text = by_id.get(w["word_id"], (None, None, None))
        if verse_key and (verse_key, position) != (
            f"{w['chapter']}:{w['verse']}",
            w["word"],
        ):
            wrong_place += 1
            text = None
        w["transliteration"] = (text or "").strip() or None
        if w["transliteration"] is None:
            missing += 1
    print("transliterations:", len(words) - missing)
    print("without transliteration:", missing)
    print("transliteration in the wrong place:", wrong_place)


def compare_with_database(words):
    conn = sqlite3.connect(DB_PATH)
    in_db = set(conn.execute("SELECT chapter, verse, word FROM Arabic_Words"))
    conn.close()

    in_api = {(w["chapter"], w["verse"], w["word"]) for w in words}
    print("words from the API:", len(in_api))
    print("words in quran.db:", len(in_db))
    print("only in quran.db:", sorted(in_db - in_api)[:10])
    print("only in the API:", sorted(in_api - in_db)[:10])


def skeleton(text):
    """Only the letters every spelling agrees on.

    Fonts and editions write vowels, hamza, alif and ya differently, so those
    are left out. What remains must be the same for the same word.
    """
    skip = "ءأإؤئاٱآىيی"
    return "".join(
        char
        for char in unicodedata.normalize("NFD", text)
        if unicodedata.category(char) == "Lo" and char not in skip
    )


def check_arabic(words, core_records):
    """Is the Arabic word their translation belongs to the same as ours?"""
    their_words = {
        r["id"]: r for r in core_records
        if r["record_type"] == "word" and r["char_type_name"] == "word"
    }
    conn = sqlite3.connect(DB_PATH)
    our_words = {
        (chapter, verse, word): arabic
        for chapter, verse, word, arabic in conn.execute(
            "SELECT chapter, verse, word, word_arabic FROM Arabic_Words"
        )
    }
    conn.close()

    same = 0
    only_vowels = []  # nothing left to compare after removing the differences
    different = []
    for w in words:
        location = (w["chapter"], w["verse"], w["word"])
        ours = our_words.get(location, "")
        record = their_words.get(w["word_id"])
        theirs = record["text_qpc_hafs"] or "" if record else ""
        place_ok = bool(record) and (
            record["verse_key"] == f"{location[0]}:{location[1]}"
            and record["position"] == location[2]
        )
        if not place_ok or skeleton(ours) != skeleton(theirs):
            different.append((*location, ours, theirs, w["english"]))
        elif not skeleton(ours):
            only_vowels.append((*location, ours, theirs, w["english"]))
        else:
            same += 1

    print("--- Arabic check ---")
    print("same word:", same)
    print("too short to compare:", len(only_vowels))
    print("DIFFERENT:", len(different))
    with open(REPORT_PATH, "w", encoding="utf-8") as f:
        for title, rows in (("DIFFERENT", different), ("TOO SHORT", only_vowels)):
            f.write(f"{title} ({len(rows)})\n")
            for row in rows:
                f.write(" | ".join(str(value) for value in row) + "\n")
            f.write("\n")
    print("details in check_report.txt")


load_dotenv(os.path.join(BASE, ".env"))
client_id = os.getenv("QF_CLIENT_ID")
client_secret = os.getenv("QF_CLIENT_SECRET")
if not client_id or not client_secret:
    raise SystemExit("QF_CLIENT_ID or QF_CLIENT_SECRET is missing in .env")

token = get_token(client_id, client_secret)
words = read_translations(
    get_snapshot(client_id, token, "word_by_word_translations", ENGLISH_ID)
)
add_transliterations(
    words,
    get_snapshot(
        client_id, token, "word_by_word_transliterations", TRANSLITERATION_ID
    ),
)

with open(OUTPUT_PATH, "w", encoding="utf-8") as f:
    json.dump(words, f, ensure_ascii=False, indent=1)

compare_with_database(words)
example = [w for w in words if (w["chapter"], w["verse"]) == (112, 1)]
print("example:", [w["english"] for w in example])
print("example:", [w["transliteration"] for w in example])

check_arabic(words, get_snapshot(client_id, token, "quran_core", QURAN_CORE_ID))
