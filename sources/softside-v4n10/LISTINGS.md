# SoftSide Vol. 4 No. 10 (July 1981): program listings

Source: https://www.atarimania.com/mags/pdf/SoftSide_Vol_4_No_10.pdf (downloaded January 1, 2027). The thirty-fourth issue in this repo, after Vol. 4 No. 9 (June 1981).
`softside.txt` is the PDF's own OCR text layer (`pdftotext -layout`; the articles read better without `-layout`). The listings' OCR is garbled, so read them from the page scans (`pdftoppm -r 130`) when building.

The PDF has 100 pages. Page numbers below are the printed ones; the PDF's run 2 ahead.

| Program | Author | Machine | Pages | Kind | Verdict |
|---|---|---|---|---|---|
| Volleyball | Jim Hilger | Apple | pp. 59-63 | Two against two, seen from the side: back players serve, front players drift at the net | Built (`volleyball`). Nothing like it on the hub |
| Word Wars | Rowland Archer | S-80 | pp. 55-57 | Make words from thirteen random letters in three minutes, at most five of each length; one to six players | Built (`word-wars`), with a word list |
| Spacelander | Jack and Bob Wiener | Atari | pp. 75-77 | Land on pads worth points, or on the one with fuel; the view closes in near a pad | Built (`spacelander`). The hub has Moonlanding, but this one is a score chase on one tank |
| Microdrafter | Jon Voskuil | Apple | pp. 66-70 | Drawing with a compass, a straightedge and freehand | Built (`microdrafter`), as a Tool. Comput-A-Sketch is nearest, and has only the stylus |
| Code Master | Andrew Braunstein (Atari version by Rich Bouchard); page 15 credits Victor Meyer | S-80, Atari | pp. 28-30 | Find a code of five letters, A to H, in ten guesses | Candidate: fair, small. Numbagels is the same kind of puzzle |
| Chemistry Drill | Brent Packer (Apple and Atari versions by Jon Voskuil) | S-80, Apple, Atari | pp. 22-27 | Type the names and symbols of elements and radicals, and oxidation states | Candidate: fair. Elements Quiz has the elements; the radicals and oxidation states would be new |
| Magic Paper Calculator | Russell Starkey | S-80 | pp. 50-54 | A calculator with a paper tape that scrolls | Skip: Calculator has a paper tape. Its notes, six memories and tax could go there |
| Kidnapped | Peter Kirsch (Apple version by Carl Mueller, Atari by Rich Bouchard and Alan Zett) | Apple, Atari | pp. 34-45 | Nine floors to freedom | Skip: built (`kidnapped`) from the December 1980 issue |

Not programs to port: Computer Graphics (p. 72, patterns, part two), VARPTR Unmasked (p. 84) and the one-liners (p. 15).

The bugs column (p. 33) mends Divide and Conquer's machine-language loader, the lowest common denominator in Math Decathlon part 3, Battle at Sea and Data Base. None of it touches ours: our Math Decathlon works out its own denominators and has tests, and the others share no code with the listings.

## Notes for building

Read from the articles and the OCR, not yet checked against the page scans.

- **Volleyball:** the back players are on paddles and serve with the button; the front players are on keys that push them one way, twice as fast on a second press, and stop them. Each has a zone and cannot leave it. To 21, two clear; only the serving side scores; three hits a side, and one player may hit twice running. The bounce depends on where the ball lands on the player: near the middle is a clean hit, further out is slower, with luck in it. It wants a computer team, and one person running both players of a side.
- **Word Wars:** thirteen letters, twenty in the fifth and last game. Three letters at least. A word pays 10 a letter and a bonus by length (nothing for 3, then 5, 10, 20, 40, 80, 160 for 9 and up) times how many of that length you now have. Past 1,750 points the bonuses double and the clock gets 60 seconds more, once. Each keystroke moves the clock on a little (`AD`), to make up for the time the program spends on the key; ours has a real clock and needs none of that. The same letters go to every player in turn, and five games make a tournament. A wrong word costs 10 a letter and ten times its base bonus. The listing leaves the words to the players and a dictionary; ours needs a word list whose licence allows it, with a record of that. The magazine (p. 15) hints that it is a commercial game in disguise: use this name only, and do not name the other on the page.
- **Spacelander:** 1,500 fuel; 1 a tick sideways, 2 up, 300 for a crash. Pads pay 100, 200, 300 and 900, and the fifth refills the tank. Both legs on the pad, and under a set speed. Sides wrap. Near a pad the view changes to a close one. It ends when the fuel does. Make it clearly different from Moonlanding, and from Landy McLanderface (in which you are the pad).
- **Microdrafter:** the compass has a centre, a radius and an angle; the straightedge and freehand are the other two. Each can move without drawing, in colour, and drawings are saved. For us: mouse and touch, undo, and saving a picture. No score, as it is a Tool.
- **Code Master:** reports right letters and right places. The letters may repeat, so check how the listing counts repeats.
- **Chemistry Drill:** three right letters earn two more tries at the spelling.

## Evaluated: January 1, 2027

Downloaded and catalogued at the user's request for the next issue. The user picked the top four the same day, and they were built from the page scans: Volleyball, Word Wars, Spacelander and Microdrafter.
