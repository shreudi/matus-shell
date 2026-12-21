#!/usr/bin/env python3
import urllib.request
import json
import os

URL_EMOJI = "https://raw.githubusercontent.com/milesj/emojibase/master/packages/data/en/compact.raw.json"

ASSETS_DIR = os.path.join(os.path.dirname(__file__), "..", "..", "quickshell", "assets")
OUTPUT = os.path.join(ASSETS_DIR, "emojis.js")

result = []

# 1. Fetch Emojis
print(f"Fetching emojis from {URL_EMOJI}...")
req = urllib.request.Request(URL_EMOJI, headers={'User-Agent': 'Mozilla/5.0'})
try:
    with urllib.request.urlopen(req, timeout=10) as response:
        emoji_data = json.loads(response.read().decode())
        for item in emoji_data:
            if 'unicode' in item and 'label' in item:
                tags = item.get('tags', [])
                search_str = (item['label'] + " " + " ".join(tags)).lower()
                result.append({
                    "u": item['unicode'],
                    "n": item['label'],
                    "t": tags,
                    "s": search_str,
                    "type": "emoji"
                })
except Exception as e:
    print(f"Failed to fetch emojis: {e}")
    import sys
    sys.exit(1)

# 3. Add Hardcoded Symbols & Kaomojis
print("Adding custom symbols and kaomojis...")
custom_symbols = [
    {"u": "¯\\_(ツ)_/¯", "n": "shrug", "t": ["shrug", "kaomoji", "face", "idk"]},
    {"u": "(╯°□°)╯︵ ┻━┻", "n": "table flip", "t": ["table", "flip", "kaomoji", "angry"]},
    {"u": "┬─┬ノ( º _ ºノ)", "n": "put table back", "t": ["table", "fix", "kaomoji", "calm"]},
    {"u": "ಠ_ಠ", "n": "look of disapproval", "t": ["disapproval", "kaomoji", "face", "stare"]},
    {"u": "( ͡° ͜ʖ ͡°)", "n": "lenny face", "t": ["lenny", "kaomoji", "face", "creepy", "smirk"]},
    {"u": "ʕ•ᴥ•ʔ", "n": "bear", "t": ["bear", "kaomoji", "animal", "cute"]},
    {"u": "(ง'̀-'́)ง", "n": "fight me", "t": ["fight", "kaomoji", "punch"]},
    {"u": "♥", "n": "heart", "t": ["heart", "love", "symbol"]},
    {"u": "★", "n": "star", "t": ["star", "favorite", "symbol"]},
    {"u": "✓", "n": "check", "t": ["check", "tick", "yes", "symbol"]},
    {"u": "✗", "n": "cross", "t": ["cross", "x", "no", "symbol"]},
    {"u": "°", "n": "degree", "t": ["degree", "temp", "symbol"]},
    {"u": "™", "n": "trademark", "t": ["trademark", "tm", "symbol"]},
    {"u": "©", "n": "copyright", "t": ["copyright", "c", "symbol"]},
    {"u": "®", "n": "registered", "t": ["registered", "r", "symbol"]},
    {"u": "•", "n": "bullet", "t": ["bullet", "dot", "symbol"]},
    {"u": "—", "n": "em dash", "t": ["dash", "em", "line", "symbol"]},
    {"u": "♪", "n": "music note", "t": ["music", "note", "symbol"]},
    {"u": "∞", "n": "infinity", "t": ["infinity", "forever", "symbol"]},
    {"u": "≈", "n": "approximately", "t": ["approx", "almost", "math", "symbol"]},
    {"u": "≠", "n": "not equal", "t": ["not", "equal", "math", "symbol"]},
    {"u": "±", "n": "plus minus", "t": ["plus", "minus", "math", "symbol"]},
]

for sym in custom_symbols:
    sym['s'] = (sym['n'] + " " + " ".join(sym['t'])).lower()
    sym['type'] = "symbol"
    result.append(sym)

os.makedirs(ASSETS_DIR, exist_ok=True)
with open(OUTPUT, 'w', encoding='utf-8') as f:
    f.write(f"// Generated automatically from {URL_EMOJI}\n")
    f.write(".pragma library\n")
    f.write("var data = ")
    json.dump(result, f, separators=(',', ':'), ensure_ascii=False)
    f.write(";\n")

print(f"Successfully saved {len(result)} items to {OUTPUT}")
