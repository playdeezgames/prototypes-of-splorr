# SoftSide Vol. 3 No. 1 (October 1980): program listings

Source: https://www.atarimania.com/mags/pdf/SoftSide_Vol_3_No_01.pdf (downloaded December 25, 2026). The twenty-fifth issue in this repo, after Vol. 2 No. 12 (September 1980), and the first of volume three.
`softside.txt` is the PDF's own OCR text layer (`pdftotext -layout`); the articles read well, the listings' OCR is garbled, so read them from the page scans (`pdftoppm -r 135`) when building.

The PDF has 108 pages. Page numbers below are the printed ones; the PDF's run 2 ahead at the front of the magazine and 10 ahead at the back, because of unnumbered inserts.

| Program | Author | Machine | Pages | Kind | Verdict |
|---|---|---|---|---|---|
| Imhotep | Terry Clark (Apple version by Michael Antonovich) | S-80, Apple | pp. 18-21, 82-84 | Build a pyramid of 23 courses for Pharaoh Zoser in twelve years: divide people and grain between the work force, the population and the fields | **Built** as `imhotep` |
| Escape | Joel Mick | S-80 | pp. 34-35, 86 | Watch a maze being made, then walk out of it seen from inside | **Built** as `escape`, with the next one |
| Interna-Maze | Dennis Ward | Apple | pp. 43, 64-65 | Another maze from the inside, with ten levels, footsteps, a compass and a map as options | **Built** into `escape`: levels, compass, footprints |
| Moonlanding | Herb Sandy | Apple | pp. 44-45 | Land on a random moon surface, on a spot whose size you choose | **Built** as `moonlanding` |
| Earth-Port II | Phillip Case | S-80 | pp. 46-47, 85 | Fly a ship to a landing bay in two views before the oxygen is gone; six ranks | **Built** into `moonlanding` as its second mission |
| Checker Challenge | James Garon | Atari | pp. 69, 74 | Solitaire: swap twelve black and twelve white checkers, without jumps or kings | Candidate: a small, clear puzzle |
| Monster Maze | Joel Mick | S-80 | pp. 36-37 | Learn a maze, then cross it with its walls unseen and a dragon after you | Candidate: small, and another thing from Moving Maze and Escape |
| Octadraw | James Garon | Atari | pp. 41, 68 | Draw with eightfold symmetry, or let the computer draw | Candidate as a toy, or a mirror mode for Comput-A-Sketch |
| Double Cannon | David Bohlke | Atari | p. 50 | Two fixed guns, a bouncing target, twenty shots each and a clock | Tiny |
| World Series | David Bohlke | Atari | pp. 26-28 | Baseball for two joysticks | Skip: the Atari version of All Star Baseball (July 1979), which its first line still calls it, and which the hub has |
| One Liners | Joe Hilman, Shane Causer, Matthew Laurence, James Garon | S-80, Apple, Atari | pp. 37 and elsewhere | Changing patterns | Tiny moving pictures |

Not programs to port: part two of the data base (pp. 22-24), space compression codes (p. 25), light saber sounds (p. 32), Prepack, Datapoke and Chainer (utilities; pp. 48-49, 62), strings (p. 60), three-dimensional drawing (p. 66), the hidden colors of the Atari (p. 69), and a review of muMath (p. 81).

"Dr. Livingston Explained" (pp. 76-78) is by the authors of last month's adventure. Its map and rules agree with our port, which was read from the listing. The bugs column (p. 80) corrects Encounter in the Near Tholian Sector (May 1980), Concentration (August 1980) and a line of Dr. Livingston that did not print; nothing changes in our ports. The next issue (p. 94) announces Mad Scientist, Kriegspiel, Meteor Storm, Bowling and Trench.

## Notes for building

- **Imhotep (built):** as listed: 300,000 people, 330 storehouses, 2,500 tels; 90,000 fed workers a course; a storehouse feeds 1,000 or sows 100 tels. The listing's bugs, mended: the starved commoners lived on, a collapse set the fed workers to workers plus population and so doubled it, workers killed in a rebellion still counted as fed, and the priests' claims were announced but not taken unless below two storehouses. Its limit of ten tels a person never mattered, so a tel now needs 40 people off the work force. Plagues could kill up to three quarters of a million; plagues, raids and collapses are milder. Following the overseer's plan every year finishes in time in 26 games of 100, and in 43 with fifteen years. Its plan leaves spare grain in store: feeding a quarter of it to newcomers as well raises that to 54 and 72, and feeding much more brings famine, so the spare grain is the player's real decision.
- **Escape and Interna-Maze (built as Escape):** ten sizes from 7 by 4 to 25 by 13. The score loses a point for each step beyond the shortest way, and ten for each look at the map.
- **Moonlanding (built):** gravity 3/7 a move, 1/7 for each step of thrust, side thrust 0.8/3.5 a step; start at 10 across and 4 down; 2.6 moves a second. The fuel burns five times as fast as listed. A test pilot lands on 300 of 300 moons at every spot size.
- **Earth-Port II (built, the second mission):** both views are the listing's own, block for block from its PRINT statements. Speed at the start twice the rank across and the rank down; oxygen 90 less 10 for each rank; three moves a second. Only the bay counts as a landing. A test pilot lands at all six ranks, a general with 2 of 30 oxygen left.
- **Checker Challenge:** colors alternate, moves are ordinary checker moves forward, and each man that reaches one of the three far rows scores one; 24 is perfect.
- **Monster Maze:** the same maze as Escape, drawn and then erased. 1,000 points, one lost for each wall hit, which then shows. The dragon enters from the far side at your first move, and hunts by the way it has gone least often.
- **Double Cannon:** the target bounces round a small field; the guns shoot along fixed diagonals, so it is all timing.

## Evaluated: December 25, 2026

Downloaded and catalogued at the user's "Next issue". Built the same day at the user's "Build the top three": Imhotep, Escape (with Interna-Maze) and Moonlanding (with Earth-Port II).
