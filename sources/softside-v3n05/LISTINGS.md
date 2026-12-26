# SoftSide Vol. 3 No. 5 (February 1981): program listings

Source: https://www.atarimania.com/mags/pdf/SoftSide_Vol_3_No_05.pdf (downloaded December 26, 2026). The twenty-ninth issue in this repo, after Vol. 3 No. 4 (January 1981).
`softside.txt` is the PDF's own OCR text layer (`pdftotext -layout`); the articles read well, the listings' OCR is garbled, so read them from the page scans (`pdftoppm -r 130`) when building. The scans of this issue are clear.

The PDF has 100 pages. Page numbers below are the printed ones; the PDF's run 2 ahead.

| Program | Author | Machine | Pages | Kind | Verdict |
|---|---|---|---|---|---|
| Miner | Phillip Case (Atari and Apple versions by Rich Bouchard and Steve Justus) | S-80, Atari, Apple | pp. 48-52 | California, 1859: take the elevator down, dig to the 35 prospects, and carry the gold to the bank before the money or the way out is gone | **Built** as `miner` |
| Mini Golf | Mitch Voth (Atari version by Rich Bouchard) | S-80, Atari | pp. 42-45 | Nine holes with banked walls: aim the putter, choose how hard, for up to ten players | **Built** as `mini-golf` |
| Changing Hearts | Stan Ockers | Atari | pp. 64-65 | Nine hearts: picking a light one turns it and some neighbors over; get from dark around light to light around dark | **Built** as `changing-hearts`. Also known as Teaser or Shooting Stars |
| Tanks-a-Lot | Mark Koenig | S-80 | pp. 69-70 | Two tanks in a maze: rotate, drive and fire, first to ten hits | **Built** as `tanks-a-lot` |
| Darts | John Daoust | Apple | p. 84 | A dart slides past below the board; let go at the right moment, and reach exactly 210 | Candidate: tiny, and one-button timing again like Angle Cannon (January 1981) |
| Famous Sayings Hangman | Mark Cross | Apple | pp. 59-61 | Hangman with 115 proverbs, hung at the fifth mistake | Skip: the hub has Hangman (September 1979). Sayings could be a word list there |
| Long Distance | Phillip Case | S-80 | p. 33 | Shows the time and cost of a phone call while you talk; marked as public domain | Skip: a stopwatch with a price |

Not programs to port: the data base part six (pp. 16-18), Three-D Rotation (pp. 22-25, turns a drawing around an axis), Denizens of Byte Hotel (pp. 36-38), Out of Sorts (pp. 66-68, sorting routines), Hiding Your Code (p. 70), The Art of the One-Liner (p. 76), all articles or utilities.

The bugs column (p. 52) adds lines to the S-80 version of Convoy (January 1981), which we have ported: they are sound and text routines. Nothing changes in our port.

The next issue is to have Dominoes, for all three machines (p. 7).

## Notes for building

- **Miner (built):** from the listing: $500 to begin with, $5 a square dug, $7,000 to win, topsoil that cannot be dug, 35 prospects of five equal kinds that cost nothing to try, nuggets of 1 to 3 ounces, a price of $501 to $800 that changes with every prospect, cave-ins 9 wide and 3 high that take the gold one time in five. In the listing sandstone even pays $4, by the look of it a slip; here it is free. Changed: 28 by 15 squares; a spring floods only what is joined to it, sideways and down (the listing floods everything open further down the screen); the elevator comes when called, and is hauled up out of the water (it waited where it was left, and the test player was trapped in 43 claims of 60). Added: richer and poorer claims, and a word when there is no way back. The test player wins about half of the listed claims and is trapped in a quarter.
- **Mini Golf (built):** the listing's nine courses, dot for dot but for closed corners, with its pars (24 in all); a stroke of 1 to 9 rolls 20 units each, and a bounce costs 20; the ball drops at any speed. Changed: any angle, not sixteen, real reflection, a ball that slows down, at most ten strokes a hole, and four players, not ten. A careful test player takes 14 to 17 strokes a round, a careless one 21.
- **Changing Hearts (built):** groups as listed; only light hearts may be picked; all dark is lost. The article says "supposedly" eleven moves is the fewest: a search confirms eleven, and it is also the farthest any pattern is from the goal. Added: easier patterns, hints, and taking back (a turn each, as starting over is in the listing).
- **Tanks-a-Lot (built):** the listing's maze (21 by 13 squares of three characters), its corners to start from, and its controls; ten hits win, and a hit sends both home. Changed: the listing stops everything while a shell flies; here it can be dodged. Added: three computer drivers, each of which beats the one below in at least 29 matches of 30.
- **Darts:** rings of 10, 20, 30 and 50 across; three darts a turn; going over 210 does not count.

## Evaluated: December 26, 2026

Downloaded and catalogued at the user's "Next issue". Built the same day at the user's "Build the top four": Miner, Mini Golf, Changing Hearts and Tanks-a-Lot. Screenshots 103 to 106.
