from bs4 import BeautifulSoup
import os
import sqlite3
from collections import Counter, defaultdict

# Buckwalter (zoals QAC het schrijft) naar Arabisch
BUCKWALTER = {
    "'": "\u0621", ">": "\u0623", "&": "\u0624", "<": "\u0625", "}": "\u0626",
    "A": "\u0627", "b": "\u0628", "p": "\u0629", "t": "\u062a", "v": "\u062b",
    "j": "\u062c", "H": "\u062d", "x": "\u062e", "d": "\u062f", "*": "\u0630",
    "r": "\u0631", "z": "\u0632", "s": "\u0633", "$": "\u0634", "S": "\u0635",
    "D": "\u0636", "T": "\u0637", "Z": "\u0638", "E": "\u0639", "g": "\u063a",
    "_": "\u0640", "f": "\u0641", "q": "\u0642", "k": "\u0643", "l": "\u0644",
    "m": "\u0645", "n": "\u0646", "h": "\u0647", "w": "\u0648", "Y": "\u0649",
    "y": "\u064a", "{": "\u0671",
    # klinkers en andere tekens
    "F": "\u064b", "N": "\u064c", "K": "\u064d", "a": "\u064e", "u": "\u064f",
    "i": "\u0650", "~": "\u0651", "o": "\u0652", "^": "\u0653", "#": "\u0654",
    "`": "\u0670", ":": "\u06dc", "@": "\u06df", '"': "\u06e0", "[": "\u06e2",
    ";": "\u06e3", ",": "\u06e5", ".": "\u06e6", "!": "\u06e8", "-": "\u06ea",
    "+": "\u06eb", "%": "\u06ec", "]": "\u06ed",
}

# Deze kenmerken veranderen de betekenis niet en tellen dus niet mee in de word_key
CASES = {"NOM", "ACC", "GEN"}
IGNORE = CASES | {"STEM", "INDEF"}
IGNORE_PREFIXES = ("ROOT:", "MOOD:", "SP:")


def to_arabic(text):
    return "".join(BUCKWALTER.get(char, char) for char in text)


def get_feature(features, name):
    """get_feature("STEM|POS:N|ROOT:smw", "ROOT") -> "smw", of None"""
    for part in features.split("|"):
        if part.startswith(name + ":"):
            return part[len(name) + 1 :]
    return None


def card_form(form, features):
    """De vorm voor op de kaart: zonder naamvalsuitgang en zonder uitspraaktekens."""
    parts = features.split("|")
    for mark in "[];!-+%:":
        form = form.replace(mark, "")
    # verdubbeling van de eerste letter komt door het woord ervoor (al-rrahman)
    if form[1:2] == "~":
        form = form[0] + form[2:]
    if CASES & set(parts):
        sound_plural = {"MP", "MD", "FD"} & set(parts) and form.endswith(
            ("uwna", "iyna", "aAni", "ayoni")
        )
        if not sound_plural:
            for ending in ("FA", "FY", "F", "N", "K", "a", "u", "i"):
                if form.endswith(ending):
                    form = form[: -len(ending)] + ("Y" if ending == "FY" else "")
                    break
    return form


def subject_ending(verb_features, suffix_features):
    """Hoort dit achtervoegsel bij de vervoeging? (qul + na = "wij zeiden")
    Zo niet, dan is het een lijdend voorwerp, zoals in "hij schiep hem"."""
    pron = get_feature(suffix_features, "PRON")
    if pron is None or get_feature(verb_features, "POS") != "V":
        return False
    for person in verb_features.split("|"):
        if person in ("3MS", "3FS"):  # die hebben geen los achtervoegsel
            return False
        if person == pron:
            return True
        # tweevoud: QAC schrijft bij het achtervoegsel soms geen geslacht (3MD / 3D)
        if len(person) == 3 and person[-1] == "D" and pron == person[0] + "D":
            return True
    return False


def clean_lemma(lemma):
    """Lemma voor weergave: zonder QAC-volgnummer (maE2) en zonder beginverdubbeling."""
    lemma = lemma.rstrip("0123456789")
    return lemma[0] + lemma[2:] if lemma[1:2] == "~" else lemma


def stem_key(form, features):
    """De kenmerken die bepalen of twee woorden dezelfde kaart zijn."""
    parts = [
        p
        for p in features.split("|")
        if p not in IGNORE and not p.startswith(IGNORE_PREFIXES)
    ]
    # QAC noemt hetzelfde woord soms N en soms ADJ, afhankelijk van de zin
    parts = ["POS:N" if p == "POS:ADJ" else p for p in parts]
    # losse letters zoals alif-lam-mim hebben geen lemma: gebruik de vorm zelf
    if "POS:INL" in parts:
        parts.append(form)
    return "|".join(parts)


try:
    with open("quran-data.xml", "r") as f:
        data = f.read()

    Bs_data = BeautifulSoup(data, "xml")
    bs_surahs = Bs_data.find_all("sura")
    # print(bs_surahs)

    surah_list = []
    for surah in bs_surahs:
        surah_list.append(
            (
                int(surah["index"]),
                surah["name"],
                surah["tname"],
                surah["ename"],
                surah["type"],
                int(surah["order"]),
                int(surah["ayas"]),
            )
        )

    for surah in surah_list:
        print(surah)

    db_path = "quran.db"
    conn = sqlite3.connect(db_path)
    print("connected succesfully")
    conn.execute("PRAGMA foreign_keys = ON")
    conn.executemany(
        """INSERT INTO Surah (
           chapter_number,
           name_arabic,
           name_transliterated,
           name_english,
           revelation_type,
           revelation_order,
           ayah_count
       ) VALUES (?, ?, ?, ?, ?, ?, ?)""",
        surah_list,
    )
    conn.commit()

    verse_list = []
    with open("quran-uthmani.txt", "r", encoding="utf-8") as f:
        for line in f:
            line = line.strip()
            if not line or line.startswith("#"):
                continue
            chapter, verse, verse_text = line.split("|")
            chapter, verse = int(chapter), int(verse)

            # Tanzil puts the basmala in front of verse 1. It is only a verse of
            # its own in Al-Faatiha (1:1), and At-Tawba (9) does not have one.
            if verse == 1 and chapter not in (1, 9):
                verse_text = verse_text.split(" ", 4)[4]

            verse_list.append((chapter, verse, verse_text))

    conn.executemany(
        """INSERT INTO Arabic_Texts (
           chapter,
           verse,
           verse_text
       ) VALUES (?, ?, ?)""",
        verse_list,
    )
    conn.commit()
    print("verzen:", conn.execute("SELECT COUNT(*) FROM Arabic_Texts").fetchone()[0])

    word_list = []
    merge = {
        (2, 181): 3,
        (8, 6): 4,
        (13, 37): 8,
        (37, 130): 3,
    }

    for chapter, verse, verse_text in verse_list:
        words = verse_text.split()

        if (chapter, verse) in merge:
            i = merge[(chapter, verse)] - 1
            words[i : i + 2] = [" ".join(words[i : i + 2])]

        for number, word in enumerate(words, start=1):
            word_list.append((chapter, verse, number, word))

    print(len(word_list))
    print([w for w in word_list if w[0] == 37 and w[1] == 130])

    conn.executemany(
        """
                     INSERT INTO Arabic_Words(
                         chapter, 
                         verse, 
                         word, 
                         word_arabic) 
                     VALUES (?, ?, ?, ?)
                     """,
                    word_list,
    )
    conn.commit()

    # ---------- Stap 4: Roots en Arabic_Grammar ----------
    grammar_list = []
    roots = set()
    with open("quranic-corpus-morphology-0.4.txt", "r", encoding="utf-8") as f:
        for line in f:
            if not line.startswith("("):
                continue
            location, form, tag, features = line.rstrip("\n").split("\t")
            chapter, verse, word, word_part = map(int, location.strip("()").split(":"))
            root = get_feature(features, "ROOT")
            if root:
                roots.add(root)
            grammar_list.append(
                (chapter, verse, word, word_part, form, tag, features, root)
            )

    conn.executemany(
        "INSERT INTO Roots (root, arabic) VALUES (?, ?)",
        [(root, " ".join(to_arabic(root).replace("\u0627", "\u0623"))) for root in sorted(roots)],
    )
    conn.executemany(
        """INSERT INTO Arabic_Grammar (
           chapter, verse, word, word_part, form, tag, features, root
       ) VALUES (?, ?, ?, ?, ?, ?, ?, ?)""",
        grammar_list,
    )
    conn.commit()
    print("roots:", len(roots))
    print("grammatica:", len(grammar_list))

    # ---------- Stap 5: Unique_Words ----------
    # Verzamel per woord de kern (STEM). Een paar woorden, zoals mimma (min + ma),
    # hebben er twee; die blijven samen een kaart.
    stems = defaultdict(list)
    previous = None  # features van het vorige stukje
    for chapter, verse, word, word_part, form, tag, features, root in grammar_list:
        parts = stems[(chapter, verse, word)]
        if features.startswith("STEM"):
            parts.append((form, features, root))
        elif parts and previous == parts[-1][1] and subject_ending(previous, features):
            stem, stem_features, stem_root = parts[-1]
            parts[-1] = (stem + form, stem_features, stem_root)
        previous = features

    cards = {}  # word_key -> gegevens van de kaart
    word_links = []  # (kaart-id, chapter, verse, word)
    for location, parts in stems.items():
        word_key = " + ".join(stem_key(form, features) for form, features, _ in parts)
        if word_key not in cards:
            cards[word_key] = {
                "id": len(cards) + 1,
                "root": next((root for _, _, root in parts if root), None),
                "lemma": [get_feature(features, "LEM") for _, features, _ in parts],
                "forms": Counter(),
            }
        card = cards[word_key]
        card["forms"]["".join(card_form(form, features) for form, features, _ in parts)] += 1
        word_links.append((card["id"], *location))

    unique_list = []
    for word_key, card in cards.items():
        form = card["forms"].most_common(1)[0][0]  # de vorm die het vaakst voorkomt
        # voornaamwoorden en losse letters hebben geen lemma in QAC
        if None in card["lemma"]:
            lemma = form
        else:
            lemma = " + ".join(clean_lemma(part) for part in card["lemma"])
            # voorzetsels veranderen voor een achtervoegsel (alay-him): toon het lemma
            if word_key.startswith("POS:P|") and " + " not in word_key:
                form = lemma
        unique_list.append(
            (card["id"], word_key, to_arabic(lemma), card["root"], to_arabic(form))
        )

    conn.executemany(
        "INSERT INTO Unique_Words (id, word_key, lemma, root, arabic) VALUES (?, ?, ?, ?, ?)",
        unique_list,
    )
    conn.executemany(
        """UPDATE Arabic_Words SET unique_word_id = ?
           WHERE chapter = ? AND verse = ? AND word = ?""",
        word_links,
    )
    conn.commit()
    print("kaarten:", len(unique_list))


except Exception as e:
    print("Error while acceesing dataset", type(e).__name__, e)
finally:
    print("Success")
    conn.close()
