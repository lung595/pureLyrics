#!/usr/bin/env python3
"""Romanizes lyric lines for pureLyrics.

argv[1] is a JSON list of lines, each a list of segments: the line's word cues, or the whole line.
Prints {"lines": [[segments, romanized], ...], "missing": [...]}: each line given back with the same
number of romanized segments, or null when it could not be romanized, and the Python packages that
were missing for it.

Japanese goes through Sudachi (sudachipy with sudachidict_core), the morphological analyser that
read lyrics best in our tests; Chinese through pypinyin; Korean needs nothing.
"""

import json
import re
import sys
import unicodedata

KANA = re.compile(r"[぀-ヿㇰ-ㇿｦ-ﾟ]")
HAN = re.compile(r"[㐀-鿿豈-﫿々]")
HANGUL = re.compile(r"[가-힣]")
JAPANESE = re.compile(r"[぀-ヿㇰ-ㇿｦ-ﾟ㐀-鿿豈-﫿々〆]")
PUNCTUATION = {"、": ", ", "。": ". ", "・": " ", "「": "\"", "」": "\"", "『": "\"", "』": "\"", "〜": "~", "ー": "-"}

# Katakana to modified Hepburn, one mora each.
ROWS = {
    "": "アイウエオ", "k": "カキクケコ", "s": "サシスセソ", "t": "タチツテト", "n": "ナニヌネノ",
    "h": "ハヒフヘホ", "m": "マミムメモ", "r": "ラリルレロ", "g": "ガギグゲゴ", "z": "ザジズゼゾ",
    "d": "ダヂヅデド", "b": "バビブベボ", "p": "パピプペポ",
}
MORA = {kana: consonant + vowel for consonant, row in ROWS.items() for kana, vowel in zip(row, "aiueo")}
MORA.update({
    "シ": "shi", "チ": "chi", "ツ": "tsu", "フ": "fu", "ジ": "ji", "ヂ": "ji", "ヅ": "zu",
    "ヤ": "ya", "ユ": "yu", "ヨ": "yo", "ワ": "wa", "ヰ": "i", "ヱ": "e", "ヲ": "o", "ン": "n", "ヴ": "vu",
    "ァ": "a", "ィ": "i", "ゥ": "u", "ェ": "e", "ォ": "o", "ャ": "ya", "ュ": "yu", "ョ": "yo", "ヮ": "wa",
    "ヵ": "ka", "ヶ": "ke",
})
COMBO = {
    "ファ": "fa", "フィ": "fi", "フェ": "fe", "フォ": "fo", "ティ": "ti", "ディ": "di", "トゥ": "tu",
    "ドゥ": "du", "ウィ": "wi", "ウェ": "we", "ウォ": "wo", "ヴァ": "va", "ヴィ": "vi", "ヴェ": "ve",
    "ヴォ": "vo", "シェ": "she", "ジェ": "je", "チェ": "che", "ツァ": "tsa", "ツォ": "tso",
    "テュ": "tyu", "デュ": "dyu", "フュ": "fyu",
}
for kana, roman in list(MORA.items()):
    if roman.endswith("i") and len(roman) > 1 and kana not in "ィヰ":
        stem = roman[:-1] if roman in ("shi", "chi", "ji") else roman[:-1] + "y"
        for small, vowel in zip("ャュョ", "auo"):
            COMBO[kana + small] = stem + vowel

# Readings lyrics almost always use where the dictionary prefers another one.
LYRIC_READINGS = {"明日": "アシタ", "私": "ワタシ"}
PARTICLES = {"は": "wa", "へ": "e", "を": "wo"}
# The copula stays a word of its own (kirei na, kodomo da) where other auxiliaries, and the past
# tense da after a verb (yonda), join their word.
COPULA = {"な", "だ", "で", "です", "だっ", "でし", "でしょ", "だろ", "なら"}


def katakana(text):
    return "".join(chr(ord(c) + 0x60) if "ぁ" <= c <= "ゖ" else c for c in text)


def morae(reading, after=""):
    """Romaji of each mora; characters that are not kana are kept as they are. after is the next
    word's reading, which a final sokuon doubles."""
    if after:
        return morae(reading + after[:2])[:len(morae(reading))]
    reading = katakana(reading)
    out = []
    i = 0
    while i < len(reading):
        pair = reading[i:i + 2]
        if pair in COMBO:
            out.append(COMBO[pair])
            i += 2
            continue
        c = reading[i]
        if c == "ー" and out and out[-1][-1:] in "aiueo":
            out.append(out[-1][-1])
        else:
            out.append(MORA.get(c, PUNCTUATION.get(c, c)))
        i += 1
    # Sokuon doubles the next consonant (ッチ is tchi); ン before a vowel or y is n'.
    for j, mora in enumerate(out):
        after = out[j + 1] if j + 1 < len(out) else ""
        if mora == "ッ" or mora == "っ":
            out[j] = "t" if after.startswith("ch") else (after[:1] if after[:1].isalpha() and after[:1] not in "aiueon" else "")
        elif mora == "n" and after[:1] in ("a", "i", "u", "e", "o", "y"):
            out[j] = "n'"
    return out


def tokenizer():
    from sudachipy import Dictionary, SplitMode

    for name in ("core", "full", "small"):
        try:
            return Dictionary(dict=name).tokenizer(SplitMode.C)
        except Exception:
            continue
    raise ImportError("no Sudachi dictionary")


def japanese(text, tokens):
    """(start, end, romaji morae, glued to the token before) for each token of the line."""
    out = []
    tokens = list(tokens)
    for i, token in enumerate(tokens):
        surface = token.surface()
        pos = token.part_of_speech()
        if surface.isspace():
            out.append((token.begin(), token.end(), [" "], True))
            continue
        if not JAPANESE.search(surface):
            kept = [PUNCTUATION.get(c, unicodedata.normalize("NFKC", c)) for c in surface]
            out.append((token.begin(), token.end(), kept, pos[0] == "補助記号" or surface[:1] in ",.!?)」』"))
            continue
        if pos[0] == "助詞" and surface in PARTICLES:
            roman = [PARTICLES[surface]]
        else:
            reading = token.reading_form() or surface
            if surface in LYRIC_READINGS:
                reading = LYRIC_READINGS[surface]
            elif surface == "何":
                after = tokens[i + 1].reading_form() if i + 1 < len(tokens) else ""
                reading = "ナン" if after[:1] in ("ダ", "デ", "ド", "ノ", "ト", "ナ") else "ナニ"
            following = tokens[i + 1].reading_form() if i + 1 < len(tokens) else ""
            roman = morae(reading, following)
        copula = surface in COPULA and not (i > 0 and tokens[i - 1].part_of_speech()[0] == "動詞")
        glued = (pos[0] == "助動詞" and not copula) or pos[0] == "接尾辞" or (pos[0] == "助詞" and pos[1] == "接続助詞") \
            or (i > 0 and tokens[i - 1].part_of_speech()[1] == "数詞" and pos[0] == "名詞")
        out.append((token.begin(), token.end(), roman, glued))
    return out


# Revised Romanization of Korean, with the final consonant carried over a silent next initial.
INITIALS = ["g", "kk", "n", "d", "tt", "r", "m", "b", "pp", "s", "ss", "", "j", "jj", "ch", "k", "t", "p", "h"]
VOWELS = ["a", "ae", "ya", "yae", "eo", "e", "yeo", "ye", "o", "wa", "wae", "oe", "yo", "u", "wo", "we", "wi", "yu", "eu", "ui", "i"]
FINALS = ["", "k", "k", "k", "n", "n", "n", "t", "l", "k", "m", "l", "l", "l", "p", "l", "m", "p", "p", "t", "t", "ng", "t", "t", "k", "t", "p", "t"]
CARRIED = ["", "g", "kk", "ks", "n", "nj", "n", "d", "r", "lg", "lm", "lb", "ls", "lt", "lp", "l", "m", "b", "ps", "s", "ss", "ng", "j", "ch", "k", "t", "p", ""]


def korean(text):
    """(start, end, [romaji], glued) for each character."""
    out = []
    for i, c in enumerate(text):
        code = ord(c) - 0xAC00
        if not 0 <= code < 11172:
            out.append((i, i + 1, [unicodedata.normalize("NFKC", c)], True))
            continue
        initial, vowel, final = code // 588, code % 588 // 28, code % 28
        after = ord(text[i + 1]) - 0xAC00 if i + 1 < len(text) else -1
        silent_next = 0 <= after < 11172 and after // 588 == 11
        before = ord(text[i - 1]) - 0xAC00 if i else -1
        carried = 0 <= before < 11172 and before % 28 and initial == 11
        head = "" if carried else INITIALS[initial]
        if 0 <= before < 11172 and before % 28 == 8 and initial == 5:
            head = "l"
        tail = CARRIED[final] if silent_next else FINALS[final]
        out.append((i, i + 1, [head + VOWELS[vowel] + tail], True))
    return out


def chinese(text):
    from pypinyin import Style, lazy_pinyin

    syllables = lazy_pinyin(text, style=Style.TONE, errors=lambda run: list(run))
    out = []
    for i, (c, roman) in enumerate(zip(text, syllables)):
        out.append((i, i + 1, [PUNCTUATION.get(c, unicodedata.normalize("NFKC", roman))], not HAN.search(c)))
    return out


def split(segments, tokens):
    """Spreads the tokens' romaji over the segments, a token across several by its share of characters."""
    bounds = []
    at = 0
    for segment in segments:
        bounds.append((at, at + len(segment)))
        at += len(segment)
    out = [""] * len(segments)
    last = 0
    for start, end, roman, glued in tokens:
        text_so_far = "".join(out)
        if not glued and text_so_far and not text_so_far.endswith(" "):
            out[last] += " "
        if roman == [" "]:
            if text_so_far and not text_so_far.endswith(" "):
                out[last] += " "
            continue
        covered = [(j, min(end, b) - max(start, a)) for j, (a, b) in enumerate(bounds) if min(end, b) > max(start, a)]
        total = sum(width for _, width in covered) or 1
        done = 0
        taken = 0
        for j, width in covered:
            done += width
            upto = round(len(roman) * done / total)
            out[j] += "".join(roman[taken:upto])
            taken = upto
            last = j
    if out:
        out[-1] = out[-1].rstrip()
    return out


def main():
    lines = json.loads(sys.argv[1])
    japanese_song = any(KANA.search("".join(line)) for line in lines)
    missing = set()
    sudachi = None
    result = []
    for segments in lines:
        text = "".join(segments)
        tokens = None
        try:
            if HANGUL.search(text):
                tokens = korean(text)
            elif KANA.search(text) or (japanese_song and HAN.search(text)):
                if sudachi is None:
                    sudachi = tokenizer()
                tokens = japanese(text, sudachi.tokenize(text))
            elif HAN.search(text):
                tokens = chinese(text)
        except ImportError:
            missing.add("pypinyin" if not japanese_song and not KANA.search(text) else "sudachipy sudachidict_core")
        result.append([segments, split(segments, tokens) if tokens else None])
    print(json.dumps({"lines": result, "missing": sorted(missing)}, ensure_ascii=False))


if __name__ == "__main__":
    main()
