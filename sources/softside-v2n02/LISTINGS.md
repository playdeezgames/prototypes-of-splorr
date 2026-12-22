# SoftSide Vol. 2 No. 2 (November 1979): program listings

Source: https://www.atarimania.com/mags/pdf/SoftSide_Vol_2_No_02.pdf (downloaded December 22, 2026). The fourteenth issue in this repo, after Vol. 2 No. 1 (October 1979). The issue prints only "VOL. II, NO. 2"; the month is inferred from the run (its notices mention November 1979 expiries).
TRS-80 BASIC. `softside.txt` is the PDF's own OCR text layer (`pdftotext -layout`); the articles read well, the listings' OCR is garbled, so read them from the page scans (`pdftoppm`) when building.

The PDF has 72 pages; PDF page numbers match the printed ones, and every listing's pages are present.

| Program | Author | Pages | Kind | Verdict |
|---|---|---|---|---|
| Everest | Byron A. Myhre (version 3.4; the cover story) | pp. 36-52 (article pp. 37-39) | An expedition game after the 1963 American climb: buy food and oxygen and hire Sherpas in Katmandu, then move supplies and climbers up six camps in 30 days before the monsoon; bad weather one day in five, an avalanche one night in ten on a random camp, a day of mourning after a death; two or more climbers assault the summit from Camp 6 | Strong candidate (the issue's biggest program: a complete logistics game) |
| Isolate | James Garon | pp. 18-22 | One player against the computer on a 6 by 8 board: move to a neighbouring square, then destroy any empty square; whoever cannot move loses; at levels 2 and 3 the computer destroys two or three squares a turn | Strong candidate (small, quick, touch friendly) |
| Picture Puzzles | Arnold Gross (dated August 1, 1979) | pp. 30-35 | A block-graphics picture cut into 16 strips (A to P, two columns of eight) and scrambled; swap two pieces at a time; peek at the whole picture; moves and time counted; five pictures from "beginners only" to "nearly impossible" (Letter from Camp, Diamond, Jigsaw Man, Milk Truck, Abstract) | Candidate (simple; needs more pictures and records. Not the same as `jig-saw/`, which is a deduction puzzle) |
| Doodle Pad | R. B. Nottingham | pp. 60-61 | Arrow keys draw, shift and arrow erases, space clears, a flashing point shows where you are | Weak (a Toy; `comput-a-sketch/` already covers it) |
| Energy Cost | George Blank | pp. 12-14 | Give the price of one of six heating fuels, get the price at which the other five are equal value | Weak (a Tool; small, and the efficiencies are 1979's) |

Also in the issue: letters (p. 15), "Take A Part: Isolate" (p. 22), Programming Hints (p. 62), a review of Bridge Challenger (p. 63), used-computer prices (pp. 56-57), ads and the TSE catalogue (pp. 65-68).

## Notes for building

- **Everest:** the climbing team is ten; loads are 20 lb of food or 4 oxygen tanks a climber, up or down one camp; an unloaded climber goes up one or down one or two; 2 lb of food a climber a night, one tank a climber a night at Camp 6. Without them for two nights running, a climber dies (but line 2950 clears the oxygen warning at once, so as printed nobody ever dies of that). Sherpas' pay: the article and the sum actually charged (line 3030) are 50 rupees a day, but the prompt at line 460 (100) and the instructions at line 6030 ($10) say 100, so a reading is needed.
- **Isolate:** the computer moves to the neighbour with the most free squares round it, ties at random (lines 600 to 690), and destroys random squares next to the player (line 540), so a stronger computer is worth adding. The board and rules are those of the published board game Isola: do not use that name.
- **Isolate, line 3000:** the odd characters are space for a machine-language sound routine (p. 22 explains it), not part of the game.

## Evaluated: December 22, 2026

Downloaded and catalogued at the user's "find the next issue of softside magazine to port". Which to build is the user's pick.

## Built: December 22, 2026

At the user's "Build the top three", Everest, Isolate and Picture Puzzles were built (20 native tests) and played to an ending in a browser; on the hub under November 1979. Doodle Pad and Energy Cost not built.

- **Everest** (`everest/`): the bill, the ten climbers, the loads, the refusals, the weather, avalanches, hunger, mourning, the assault from Camp 6, the monsoon and the accounting; the mountain, sunrise, mourning card, avalanche and summit drawn from its own SETs and POKEs. Readings: Sherpas are paid the 50 rupees a day the listing charges; oxygen kills on the second short night, as the instructions say; the assault needs the 2 pounds of food each of line 2270 (the instructions say 4). Added: orders by button, camp tap or key, tonight's arrivals shown, running costs in the shop, a best day and a lowest cost.
- **Isolate** (`isolate/`): the 6 by 8 board and starting squares, the pieces and cursor from its CHR$ strings, keys 1 to 9, arrows and ENTER, three levels, its computer's move and random destruction. Added: Sharp (one square, chosen by looking one turn ahead), a second player, a tally for each opponent. The machine-language sound is replaced by tones.
- **Picture Puzzles** (`picture-puzzles/`): the five pictures (the four drawn ones from the DATA at lines 1160 to 1790), the letters, clocks and moves, peeking. Readings: pieces that look the same count as the same piece; the same letter twice lets go of it; real seconds. Added: Sailboat, Castle and Tangle (random every time), tapping, the fewest moves it could take, best moves and time.
