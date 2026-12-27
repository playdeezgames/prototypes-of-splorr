# SoftSide Vol. 3 No. 4 (January 1981): program listings

Source: https://www.atarimania.com/mags/pdf/SoftSide_Vol_3_No_04.pdf (downloaded December 26, 2026). The twenty-eighth issue in this repo, after Vol. 3 No. 3 (December 1980).
`softside.txt` is the PDF's own OCR text layer (`pdftotext -layout`); the articles read well, the listings' OCR is garbled, so read them from the page scans (`pdftoppm -r 130`) when building. The scans of this issue are clear.

The PDF has 100 pages. Page numbers below are the printed ones; the PDF's run 2 ahead.

| Program | Author | Machine | Pages | Kind | Verdict |
|---|---|---|---|---|---|
| Convoy | William Morris and John Cope | S-80, Apple | pp. 48-58 | Take convoys from Britain to Murmansk or Archangel, 1941-42: choose cargoes and formation, sail the map, fight submarines by radar and sonar and shoot at aircraft, over up to eighteen voyages | **Built** as `convoy` |
| Pressups | Carl and Ellen Weaver | S-80 | pp. 31-32 | A 7 by 7 board: take turns stepping to a neighboring square, which vanishes; two edges score for you, two for the computer | **Built** as `pressups` |
| Computer Space | William Edmunds | Apple | pp. 40-41 | A duel in space: turn, thrust and fire, against an alien ship and the clock | **Built** as `belcrest`, the name of the player's ship in the article, because the title is also that of the 1971 arcade game |
| Angle Cannon | David Bohlke | Atari | pp. 62-63 | A slanted gun slides to and fro; bounce shots off the ceiling into targets on the far wall | **Built** as `angle-cannon` |
| Ship Destroyer | Chris Freund | S-80 | pp. 60-61 | Torpedo ships from below, with a few stronger weapons, before time runs out | Candidate: good, but close to Super Sub (May 1979) and Sonic Torpedoes (March 1980) |
| Pinball II | Thomas Deaux | Apple | pp. 43-46 | One table with three flippers, twelve drop targets, a bonus multiplier, a spinner and kickout holes | Candidate: the hub has Micro-80 Pinball (July 1980), but this table has more on it |
| Animation | Thomas G. Marshall | Atari | pp. 65, 72 | Colored lines drift and bounce about the screen | Skip: nothing to play |
| Fugue | William Morris and John Cope | Atari | pp. 74-76 | Plays a Bach fugue and shows its four voices | Skip: nothing to play |

Not programs to port: the data base part five (pp. 16-18), Take A-Part (p. 39), Using Those Hidden Commands (p. 68), Editing Super Graphics (p. 71), Computer Graphics (pp. 83-84), all articles or utilities; the One Line Adventure (p. 26, a cave in one line of BASIC); a character size demonstration (p. 72).

The bugs column (p. 26) corrects two listings we have ported, Imhotep and Moonlanding (October 1980): a line break and a missing RETURN. Nothing changes in our ports.

The next issue (p. 94) announces Miner, Mini-Golf, Long-Distance, Tanks-a-Lot and Changing Hearts.

## Notes for building

- **Convoy (built):** from the listing: the eight cargoes, needs of 800 to 998 growing up to 50 a voyage, 40 a ship; 15 ships, one escort and another for each rank; three moves a day, two when nursing a damaged ship; the map (47 by 11 squares, by its PRINT positions) and its ice by season; what a hit does; the choice to stay with a damaged ship; the drills; the points (submarine 500, aircraft 100, a day late 250, each cargo by how much it is needed); five ranks at 10,000 points each; Murmansk falling when more than two needs are over a mark that comes down 50 a voyage. Changed: loading and formation are one step, the first ships loaded being the safest; submarines are on the map and move at night, so that they can be avoided, and airfields make some waters more dangerous than others (the listing threw dice at the whole map); shells take half a second, so the plane must be led; the sonar bar is as listed, depth and distance together. A lost ship costs 100 points, not 30. Added: careers of one and six voyages, Archangel worth 300 by choice. In simulated careers of eighteen, a good player reaches Commodore with 47,000 points and Murmansk holds; a careless one gets 40,000, loses 2.7 ships a voyage, and Murmansk falls every time.
- **Pressups (built):** the top and bottom edges but for the corners (10 squares) score for the player, the left and right edges (10) for the computer; the other 29 are neutral. A move is one step in any of eight directions from the square last played, by either side. Whoever is ahead when there is no move wins, or whoever has 10, which means the whole of one's edges. The instructions have the player begin on a neutral square, which the listing does not check; ours does. Added: SHARP (three moves ahead), MASTER (as far as it gets), a friend, and who begins. SHARP beat the listing's player 129 of 200 times and lost 40; MASTER beat SHARP 31 of 40 and lost 2. The article says the first player can always win; MASTER against itself did not show it.
- **Computer Space (built as Belcrest):** the listing's 280 by 155 pixels with joined edges, thrust without drag, one shot at a time each, torpedoes of a short range, a hit that stops you dead and turns you round, a pirate that holds its fire when far off or when ahead. It aims where you will be in five turns; EASY aims where you are, HARD where you will be. Changed: ninety seconds, thrust half as strong, and torpedoes take the ship's speed along. Four buttons to hold on a touch screen, two at a time.
- **Angle Cannon (built):** a shot always goes up at 45 degrees, off the ceiling and down to the wall, so the gun's place decides the height; within one square of a target is a hit. As listed: 19 passes, 62 misses, the gun waits while a shot flies, and holding the button repeats after half a second. Added: a slower LEARNER gun that shows where it points, and a QUICK one. Holding the button down is no way to win: 1 to 3 hits, against 50 for perfect aim.
- **Ship Destroyer:** ships of 100 to 400 points, faster as they are worth more, and a bar of 700 once in fifteen; two torpedoes at a time, 8 zaps (instant) and 3 proton beams (clear the screen); 300 ticks, and a bonus of 100 at 5,000 points.
- **Pinball II:** targets in three banks of four; each bank cleared raises the multiplier, up to 9; five balls. The table's drawing is in lines 20000-22020 (p. 45).

## Evaluated: December 26, 2026

Downloaded and catalogued at the user's "Next issue". Built the same day at the user's "Build the top four": Convoy, Pressups, Computer Space (as Belcrest) and Angle Cannon. Screenshots 99 to 102.
