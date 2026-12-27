# SoftSide Vol. 3 No. 6 (March 1981): program listings

Source: https://www.atarimania.com/mags/pdf/SoftSide_Vol_3_No_06.pdf (downloaded December 27, 2026). The thirtieth issue in this repo, after Vol. 3 No. 5 (February 1981).
`softside.txt` is the PDF's own OCR text layer (`pdftotext -layout`); the articles read well, the listings' OCR is garbled, so read them from the page scans (`pdftoppm -r 130`) when building. The scans of this issue are clear.

The PDF has 100 pages. Page numbers below are the printed ones; the PDF's run 2 ahead.

| Program | Author | Machine | Pages | Kind | Verdict |
|---|---|---|---|---|---|
| Strategy Strike | David Steenson (Apple version by Jon Voskuil) | S-80, Apple | pp. 52-57 | Two armies of forty hidden pieces on a ten-by-ten board with lakes; find and strike the other flag | **Built** as `strategy-strike` |
| Number Battle | David Bohlke | Atari | pp. 72-73 | Step from number to number on a 9 by 9 board, taking each; first past the target wins, against a computer that looks one to five steps ahead | **Built** as `number-battle` |
| Score 4 | Stephen Milliken | S-80 | pp. 76-77 | Stop a bouncing square on the empty places of a 4 by 4 grid; lines, corners and the middle four score | **Built** as `score-4` |
| Volcano | Victor T. Albino | S-80 | pp. 36-39 | Mount St. Helens, May 18, 1980: eight choices between you and the rescue helicopter | **Built** as `volcano`, in new words |
| Flags | William Morris and John Cope | Atari | pp. 45-46 | Which of four countries flies this flag? 37 striped flags | Candidate: weak. Only three-striped flags, with a square for every crest, and several have changed since 1981 |
| Math Decathlon | Jon Voskuil | Apple | pp. 21-23 | Ten events of mental arithmetic for four players | Wait: part one of four, with only two of the ten events. The next three issues have the rest |
| Mini Golf | Mitch Voth (Apple version by Steve Justus) | Apple | pp. 68-70 | The Apple version | Skip: the hub has Mini Golf (February 1981) |

Not programs to port: the last part of the data base (p. 34 on), Three-D Rotation part four (p. 66), Basic Personified (p. 26), Big Apple Adventure (p. 79, a joke adventure as a story, without a listing), Hiding Your Code part two (p. 77, making programs hard to list), all articles or utilities.

The bugs column (p. 26) mends Squish 3 and the S-80 version of Space Dodge (December 1980), neither of which we ported, and adds John Cope's name to Fugue (January 1981).

The next issue is to have the Atari version of Strategy Strike (p. 52), the Apple version of Flags (p. 11) and events three and four of Math Decathlon (p. 22). Dominoes, announced for this issue in the last, is not in it.

## Notes for building

- **Strategy Strike (built):** as listed: a marshal (1), general, two colonels, three majors, four captains, lieutenants and sergeants, five miners, eight scouts (9), a spy, six bombs and a flag a side; two lakes of four squares; one square a move, no diagonals, and scouts move like the rest. The stronger rank stays, equals both go; the spy takes the marshal only if it strikes first; a bomb takes all but a miner; a striker that wins takes the square. Each player sees only their own pieces, and both see a fight. The rules are those of the board game Stratego, so the magazine's name and our own drawings are used. Changed: the army is set up for you, and you change pieces round. Added: three computer generals that know only what a player would (each beats the one below in at least 44 battles of 60), names on the enemy pieces you have met (they can be turned off), defeat for an army that cannot move, and a draw after 240 turns without a fight.
- **Number Battle (built):** as listed: digits 1 to 9; with two colors three in ten count double, with three some also triple; the goal is 100, 150 or 200 by the number of colors; symmetrical or random boards; the starting squares. A square once taken is worth nothing but may be crossed. The computer adds up the best path of as many steps as its level (one to five), does not think of the other player, and takes a win when it sees one. Changed: it does not count a square twice, and with nothing in sight it walks to the nearest number. Added: a friend to play, and an end when the board is empty. Level 5 beats level 1 in 218 games of 300, but level 4 only in 156.
- **Score 4 (built):** as listed: the ball starts in the top row and goes left, right, down or stays, at random, twenty bounces at most. Stopping on a taken place, or not at all, loses the shot. Each row, column and diagonal scores 1, the four corners 3 and the middle four 3, so 16 for a full grid, and a point for each of the nineteen shots left: 19 at best. Ten speeds, here from 0.18 to 0.63 seconds a bounce.
- **Volcano (built):** as listed: the choices, 5, 2, 4, 4, 3, 3, 4 and 2 of them, with one right answer each. Changed: all the words, and the facts (the listing says 70 dead; the count is 57). Added: pictures, going back to the last choice (the listing begins again), and a count of wrong turns.
- **Flags:** the wrong answers are the next three countries in the list.

## Evaluated: December 27, 2026

Downloaded and catalogued at the user's "Next issue". Built the same day at the user's "Build the top four": Strategy Strike, Number Battle, Score 4 and Volcano. Screenshots 107 to 110.
