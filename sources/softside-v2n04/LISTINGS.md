# SoftSide Vol. 2 No. 4 (January 1980): program listings

Source: https://www.atarimania.com/mags/pdf/SoftSide_Vol_2_No_04.pdf (downloaded December 22, 2026). The sixteenth issue in this repo, after Vol. 2 No. 3 (December 1979); the cover prints "January 1980".
TRS-80 BASIC. `softside.txt` is the PDF's own OCR text layer (`pdftotext -layout`); the articles read well, the listings' OCR is garbled, so read them from the page scans (`pdftoppm`) when building.

The PDF has 72 pages; PDF page numbers match the printed ones, and every listing's pages are present.

| Program | Author | Pages | Kind | Verdict |
|---|---|---|---|---|
| Reflection | Ted Lindstrom | pp. 23-31 | Find 3, 4 or 5 balls hidden in an 8 by 8 box by sending in light rays from 32 ports and seeing where they come out: hit, reflected or bent; lowest score wins; a long illustrated lesson | Strong candidate (a lasting deduction puzzle, small, fits touch). The rules are those of Eric Solomon's board game Black Box: credit it, and do not use that name |
| Moving Maze | Paul Klinger | pp. 10-13 | Steer a blinking dot down through three bands of maze whose rows slide in alternate directions; bump a wall and the band starts again; three levels, a clock and points | Strong candidate (the cover game; real time, original, quick) |
| Bomber | Chris Freund | pp. 18-20 | A plane crosses a canyon filled with debris at random heights and speeds; one bomb at a time ploughs through the blocks, and those above fall; three misses end it; four canyons | Candidate (quick and one-button; wants an ending for a cleared canyon. Same author as Drag Race; not the same game as Dive Bomb, March 1979) |
| Duck Hunter | Dan Lubarsky ("Don" in the contents), September 18, 1979 | pp. 58-63 | Ducks cross at one of ten heights; the gun is put at one of five places with a fixed angle; press F at the right moment; 25 shots, one or two players | Candidate (tiny; wants more variety than one timing skill) |
| Dante's Inferno | Gerard Bernor ("Gerald" in the contents) | pp. 37-49 | About 45 rooms of hell joined by tunnels: enter the gates, find your contract with the Devil in the records section, and get out with it; moves only (back, forward, left, right, up, down) | Candidate (the longest listing; the room text is the author's and must be written anew, and the map read from the scans) |

Also in the issue: Programming Hints (pp. 14-15), a bug report (p. 15), BASIC Pitfalls by William Mason (a quiz on Level II slips, pp. 52-55, not a program), letters (p. 33), used-computer prices (p. 57), ads and the TSE catalogue. The programs in the ads (Star Trek III, Sargon II and others) have no listing here.

## Notes for building

- **Reflection:** a hit or a reflection costs 1, a ray that comes out elsewhere 2, a missed ball 5 (lines 1350, 1810, 2300). As printed, only missed balls are counted at the end and nothing limits how many you mark, so marking all 64 squares costs nothing: limit the marks to the number of balls. A ball either side of the path sends the ray back; the listing gets that from two turns in a row.
- **Moving Maze:** each band is four screen rows built from nine 16-character pieces (lines 290 to 370), chosen by level; the machine code at lines 50 to 180 slides rows alternately right and left, wrapping round. Points are (34000 - 10 for each second - 5 for each bump) times the level, so a bump costs next to nothing beyond the time. The clock counts loops, a third of a second each.
- **Bomber:** the bomb leaves at twice the plane's step, falls faster by .2 a step, and each block hit halves its sideways speed and slows its fall by 1; the columns it touched then drop (lines 280 to 450). A run without a bomb, or a bomb that hits nothing, is a miss. Nothing notices an empty canyon: the game then goes on to three misses.
- **Duck Hunter:** a shot is judged the moment it is fired, before the bullet is drawn. Letting a duck pass costs nothing. With one player the listing still announces a nameless second player at 25 shots and plays to 50. D0 at line 9170 is never set (C0 meant).
- **Dante's Inferno:** the exits are DATA lines, one a room, with chances and one-way passages coded as in lines 2290 to 2560. The contract starts in room 44; after enough moves with it the demons snatch it and move it to room 45 (lines 1890 to 2120), and playing again makes things harder. No objects, no other verbs.

## The bug report (p. 15, and p. 7) and our ports

- **Everest (November):** line 2940 lacks a PRINT, so running out of oxygen stops the BASIC program. Our port has its own ending for that and is not affected.
- **Isolate (November):** missing characters in some printed copies, lines 100 and 110; not in our port.
- **Energy Cost (November):** not ported. **Westward 1847 (October):** a printer lost the spacing of its instructions; ours are written anew.
- A letter (p. 33) from a ten-year-old says the "nearly impossible" Abstract picture puzzle took them 25 moves.

## Evaluated: December 22, 2026

Downloaded and catalogued at the user's "find the next issue of softside magazine to port". Which to build is the user's pick.

## Built: December 22, 2026

At the user's "Build all five", all five were built (19 native tests) and played to an ending in a browser; on the hub under January 1980.

- **Reflection** (`reflection/`): the listing's ports, scoring and ray rules, with 3 to 5 balls. Readings: marks are limited to the number of balls; a door already used cannot be paid for twice. Added: a lesson in eight steps, a friend may hide the balls, each ray is shown when the box is open, a wrong guess that fits every ray is called bad luck, a lowest score for each number of balls.
- **Moving Maze** (`moving-maze/`): the nine pieces, three bands, sliding rows, three levels and points of the listing. Readings: a row that comes out as nothing but closed pieces is drawn again; the clock starts at the first move. Added: held arrows and touch pads, a quickest time for each level.
- **Bomber** (`bomber/`): the four canyons, plane, bomb and three misses of the listing. Added: a cleared canyon leads to the next, with a miss forgiven and planes 15% faster; most hits for each canyon.
- **Duck Hunter** (`duck-hunter/`): the five guns, ten heights and 25 shots of the listing are The Pond, for one player or two. Added: The Marsh (five speeds of duck) and Open Sky (the shot takes time to arrive, so lead the duck). A second player is only announced when there is one.
- **Dante's Inferno** (`dantes-inferno/`): the map of forty-five rooms, chances, one-way passages and ambush of the listing; every description is new. Readings: line 1940 sets P where P1 is meant; room 9's one chance in a hundred of a room 0 sends you back. The harder replay is chosen on the title (The Return) instead of coming third. Added: a note on each way of where it led last time (can be turned off), fewest moves for each descent. Knowing the way, a simulated player gets out in 41 moves on average (first descent) or 22 (The Return).
