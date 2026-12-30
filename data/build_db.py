import os
import sqlite3

# quran.db komt altijd naast dit script, ongeacht vanuit welke map je het draait
DB_PATH = os.path.join(os.path.dirname(os.path.abspath(__file__)), "quran.db")

sql_statements = [
    """CREATE TABLE IF NOT EXISTS Surah(
        chapter_number      INTEGER PRIMARY KEY,
        name_arabic         TEXT NOT NULL,
        name_transliterated TEXT NOT NULL,
        name_english        TEXT NOT NULL,
        revelation_type     TEXT,
        revelation_order    INTEGER,
        ayah_count          INTEGER NOT NULL
    );""",

    """CREATE TABLE IF NOT EXISTS Arabic_Texts(
        chapter    INTEGER NOT NULL,
        verse      INTEGER NOT NULL,
        verse_text TEXT    NOT NULL,
        PRIMARY KEY (chapter, verse),
        FOREIGN KEY (chapter) REFERENCES Surah(chapter_number)
    );""",

    """CREATE TABLE IF NOT EXISTS Roots(
        root        TEXT PRIMARY KEY,
        arabic      TEXT NOT NULL,
        description TEXT
    );""",

    """CREATE TABLE IF NOT EXISTS Unique_Words(
        id       INTEGER PRIMARY KEY,
        word_key TEXT    NOT NULL UNIQUE,
        lemma    TEXT    NOT NULL,
        root     TEXT,
        arabic   TEXT    NOT NULL,
        english  TEXT,
        FOREIGN KEY (root) REFERENCES Roots(root)
    );""",

    """CREATE TABLE IF NOT EXISTS Arabic_Words(
        chapter        INTEGER NOT NULL,
        verse          INTEGER NOT NULL,
        word           INTEGER NOT NULL,
        word_arabic    TEXT    NOT NULL,
        unique_word_id INTEGER,
        PRIMARY KEY (chapter, verse, word),
        FOREIGN KEY (chapter, verse) REFERENCES Arabic_Texts(chapter, verse),
        FOREIGN KEY (unique_word_id) REFERENCES Unique_Words(id)
    );""",

    """CREATE TABLE IF NOT EXISTS Arabic_Grammar(
        chapter   INTEGER NOT NULL,
        verse     INTEGER NOT NULL,
        word      INTEGER NOT NULL,
        word_part INTEGER NOT NULL,
        form     TEXT NOT NULL,
        tag      TEXT NOT NULL,
        features TEXT NOT NULL,
        root      TEXT,
        PRIMARY KEY (chapter, verse, word, word_part),
        FOREIGN KEY (chapter, verse, word) REFERENCES Arabic_Words(chapter, verse, word),
        FOREIGN KEY (root) REFERENCES Roots(root)
    );""",

    """CREATE TABLE IF NOT EXISTS English_Word(
        chapter      INTEGER NOT NULL,
        verse        INTEGER NOT NULL,
        word         INTEGER NOT NULL,
        word_english TEXT    NOT NULL,
        PRIMARY KEY (chapter, verse, word),
        FOREIGN KEY (chapter, verse, word) REFERENCES Arabic_Words(chapter, verse, word)
    );""",
]




# Bouw de database elke run opnieuw op
if os.path.exists(DB_PATH):
    os.remove(DB_PATH)

try:
    with sqlite3.connect(DB_PATH) as conn:
        print("database connected with version:", sqlite3.sqlite_version)
        conn.execute("PRAGMA foreign_keys = ON")
        cursor = conn.cursor()

        for statement in sql_statements:
            cursor.execute(statement)

        conn.commit()
        print("tables successfully created")




except sqlite3.Error as e:
    print("Error while connecting to database:", e)   
finally:
    conn.close()