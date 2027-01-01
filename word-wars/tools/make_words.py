#!/usr/bin/env python3
"""Writes ../odin/game/words.txt from Debian's wamerican and wbritish lists (SCOWL; licence in ../web/SCOWL-LICENSE.txt).

Lower-case words of 3 to 15 letters with no marks, both spellings, sorted, one a line. Slurs are left out, because
the game shows words you missed; the stems are in ROT13 so that nobody has to read them here.
"""
import codecs, pathlib, re
STEMS = codecs.decode("avttre|snttbg|^snt(f|tl)?$|^xvxrf?$|^fcvpf?$|^puvaxf?$|^tbbxf?$|^jrgonpx|^qlxrf?$|^pbba(f)?$|^genaal|^genaavrf|ergneq(f|rq)?$|^cnxvf?$|^jbtf?$|^qntbr?f?$|^xnssve|^enturnq|^fuvxfn|^tlc(f|crq|cvat)?$|^phag|^encr|^encvf|^encva", "rot13")
ROMAN = "(xc|xl|l?x{0,3})(ix|iv|v?i{0,3})"
words = set()
for name in ("american-english", "british-english"):
    for w in open("/usr/share/dict/" + name, encoding="utf-8"):
        w = w.strip()
        if re.fullmatch("[a-z]{3,15}", w) and re.search("[aeiouy]", w) and not re.search(STEMS, w) and not re.fullmatch(ROMAN, w):
            words.add(w)
out = pathlib.Path(__file__).resolve().parent.parent / "odin/game/words.txt"
out.write_text("\n".join(sorted(words)) + "\n")
print(len(words), "words,", out.stat().st_size, "bytes")
