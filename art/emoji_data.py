#!/usr/bin/env python3
"""The emoji picker's list (Super+.): every single-codepoint emoji with its
Unicode name, from Python's own Unicode tables, grouped the way the blocks are
(faces, people, nature, food, travel, objects, symbols). Skin tones, flags and
joined sequences are left out to keep it small. Writes
packages/reaper-os-desktop/emoji.json as [[emoji, name], ...].

    python3 art/emoji_data.py
"""
import json
import unicodedata
from pathlib import Path

OUT = Path(__file__).resolve().parent.parent / "packages/reaper-os-desktop/emoji.json"
# Faces first, then the rest in block order.
RANGES = [(0x1F600, 0x1F64F), (0x1F910, 0x1F92F), (0x1F970, 0x1F97F), (0x1FAE0, 0x1FAEF),
          (0x1F440, 0x1F4FF), (0x1F900, 0x1F9FF), (0x1F300, 0x1F3FA), (0x1F400, 0x1F43F),
          (0x1F500, 0x1F5FF), (0x1F680, 0x1F6FF), (0x1FA70, 0x1FAFF)]
# Older symbols that are emoji when followed by the emoji selector.
OLD = "☀☁☂☃☄☎☔☕☘☝☠☢☣☪☮☯" \
      "☸☹☺♀♂♈♉♊♋♌♍♎♏♐♑♒♓" \
      "♟♠♣♥♦♨♻♾♿⚒⚓⚔⚕⚖⚗⚙⚛" \
      "⚜⚠⚡⚪⚫⚰⚱⚽⚾⛄⛅⛈⛎⛏⛑⛓⛔" \
      "⛩⛪⛰⛱⛲⛳⛴⛵⛷⛸⛹⛺⛽✂✅✈✉" \
      "✊✋✌✍✏✒✔✖✝✡✨✳✴❄❇❌❎" \
      "❓❔❕❗❣❤➕➖➗➡➰➿⭐⭕"
SKIP = set(range(0x1F3FB, 0x1F400))   # skin tone modifiers


def main():
    seen, out = set(), []
    for lo, hi in RANGES:
        for cp in range(lo, hi + 1):
            if cp in SKIP or cp in seen:
                continue
            name = unicodedata.name(chr(cp), "")
            if not name:
                continue
            seen.add(cp)
            out.append([chr(cp), name.lower()])
    for ch in OLD:
        name = unicodedata.name(ch, "")
        if name and ord(ch) not in seen:
            seen.add(ord(ch))
            out.append([ch + "️", name.lower()])
    OUT.write_text(json.dumps(out, ensure_ascii=False, separators=(",", ":")) + "\n")
    print(f"emoji: {len(out)}, {OUT.stat().st_size // 1024} KB")


if __name__ == "__main__":
    main()
