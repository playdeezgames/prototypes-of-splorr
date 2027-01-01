# SoftSide Vol. 4 No. 9 (June 1981): program listings

Source: https://www.atarimania.com/mags/pdf/SoftSide_Vol_4_No_09.pdf (downloaded January 1, 2027). The thirty-third issue in this repo, after Vol. 4 No. 8 (May 1981).
`softside.txt` is the PDF's own OCR text layer (`pdftotext -layout`; the articles read better without `-layout`). The listings' OCR is garbled, so read them from the page scans (`pdftoppm -r 130`) when building.

The PDF has 100 pages. Page numbers below are the printed ones; the PDF's run 2 ahead.

| Program | Author | Machine | Pages | Kind | Verdict |
|---|---|---|---|---|---|
| Catacombs of the Phantoms | Tom Plassman (page 37 has "Plessman") | Atari | pp. 38-41 | Sixty rooms on four levels: fight monsters, open chests, drink from fountains, and find the Golden Goddess or the way out | Built (`catacombs`). Nearest on the hub is Treasure Dungeon, which is seen from above; this one is a network of rooms |
| Bats | John Baker, D.V.M. | S-80 | pp. 62-63 | Lure the bats that chase you into electric fences before one bites | Built (`bats`). A small classic, and nothing like it on the hub |
| Math Decathlon | Jon Voskuil | Apple | pp. 20-24 | Ten events of mental arithmetic for up to four players; this part has mental math, a penny battle and binary numbers | Built (`math-decathlon`), from all four parts (March to June 1981) |
| Divide and Conquer | Phillip C. Soine | S-80 | pp. 66-71 | Shoot aliens that split into smaller ones, down to the last | Built (`divide-and-conquer`). The third shooter in two issues |
| Word-Search Puzzle Generator | David Durkee (S-80 and Atari versions by Jon Voskuil) | Apple, Atari, S-80 | pp. 92-94 | Type in words, get a word search to print | Candidate: good, if the puzzle can also be solved on the screen |
| Krazy Talk | David Gash | S-80 | pp. 74-77 | Two players build silly crossing sentences from twenty words against the clock | Candidate: good, but the players judge the grammar themselves |
| Hexadecimal Puzzle | George W. Ziegler, Jr. | Apple | pp. 26-27 | The sliding fifteen puzzle with the digits 0 to F | Candidate: small |
| Maze Search | Carl Mueller, after David Bohlke | Apple | pp. 28-29 | Run down 48 blocks in a random maze before the time is up | Candidate: small; a version of the August 1980 program, not built then either |
| Old Glory | William Morris and John Cope | Apple, Atari, S-80 | pp. 48-51 | Four United States flags, and the anthem | Candidate: weak. Nothing to do but watch; a Toy if built |
| Volcano | Victor T. Albino (Atari version by Art Cestaro) | Atari | pp. 34-37 | A story with choices on Mount St. Helens | Skip: built from the March 1981 issue |
| Musi-Keys | Jon Voskuil | Apple | pp. 32-33 | Makes the keys sound as you type | Skip: a routine for other programs |
| Anallist | Rod Fitzgerald | S-80 | pp. 90-91 | Lists a BASIC program one statement a line | Skip: a utility for that machine only |

Not programs to port: The Race of the Sorts (p. 11, a timing of three sorts), Computer Graphics (p. 30, patterns, part one) and the one-liners.

The bugs column (p. 77) mends the S-80 Dominoes and Kidnapped! and the Apple Miner. None of it touches ours: each has rules of its own with tests, and the key and the balloon that the Kidnapped! lines mend work in its walkthrough.

## Notes for building

Read from the articles and the OCR, not yet checked against the page scans.

- **Catacombs of the Phantoms:** rooms 0 to 59, fifteen to a level, each joined by tunnels to others and some by stairs. Orders are numbers: a room to go to, a negative number for stairs, 77 to fight, 88 to open a chest, 99 to drink, 102 to use one of three worms (they dig down to the room fifteen further on), 200 to leave from room 0. Nine monsters (goblin, wolf, orc, bear, ogre, troll, gargoyle, demon, giant), stronger with depth; gargoyles can be turned by an item, and a mirror has a use. Chests are trapped (blade, fire, boulder from the ceiling and another). Phantoms help or harm. Three ways out: the way out in room 0, the guardians of the Goddess (giants), or death. It wants buttons and words in place of the numbers, a map that fills in as you go, and a check that the rooms all join up, as the listing deals them at random.
- **Bats:** a field 21 by 13 with fence all round and up to 38 pieces inside. You pick the number of bats. Move in eight directions, wait, or jump through hyperspace to a random spot, which may be a fence. Bats step straight at you; fences and other bats destroy them. Each move has a time limit, and doing nothing is a wait. Of a known family (Robots, Chase, Daleks): never take the name Daleks. It wants a level that rises, and a field where the start is not already lost.
- **Math Decathlon:** the earlier parts are in March (pp. 21-23), April (pp. 66-68) and May 1981 (pp. 56-59). The events in order: missing 1, guess a number, speed math, stars, lowest common denominator, magic squares, clock math, mental math, penny battle, binary numbers. Three skill levels, a tune for each player and the whole song for the winner. Take the first event names from the March pages, as the OCR here is poor.
- **Divide and Conquer:** the ship is at the top and the aliens come up. Four kinds (10, 25, 50 and 100 points), each splitting when hit; waves of 4, 8, 12 and then 16 large ones; faster as they get smaller; a ship more every 10,000 points. Aliens that get past come round again, and after so many passes they invade, which costs points. 100,000 points win the war; less than none loses it. Twenty skill levels, and versions with an invisible ship. The story has Krypton, kryptonite and Superman in it: use none of them.
- **Word-Search Puzzle Generator:** words in eight directions in a 32 by 14 (S-80) to 40 by 20 (Apple) grid, with the answers. For us: solve it by dragging, type in your own words, and print. Word lists must be our own.
- **Krazy Talk:** twenty words on a 12 by 7 grid; 5 points a word, 10 for one used both ways, 3 off for one left over; three, four or five minutes by level. The listing trusts the players on grammar; a computer player or a check is not practical.

## Evaluated: January 1, 2027

Downloaded and catalogued at the user's request for the next issue. The user picked the top four the same day, and they were built from the page scans: Catacombs of the Phantoms, Bats, Math Decathlon and Divide and Conquer. Not in our Math Decathlon: the whole French and United States songs as the magazine printed them; the tunes are our own settings of melodies in the public domain, and Scotland has Auld Lang Syne.
