# SoftSide Vol. 2 No. 3 (December 1979): program listings

Source: https://www.atarimania.com/mags/pdf/SoftSide_Vol_2_No_03.pdf (downloaded December 22, 2026). The fifteenth issue in this repo, after Vol. 2 No. 2 (November 1979). The issue prints only "VOL. II, NO. 3"; the month is inferred from the run (its "Seasons Greetings", and a bug report on November's Energy Cost).
TRS-80 BASIC. `softside.txt` is the PDF's own OCR text layer (`pdftotext -layout`); the articles read well, the listings' OCR is garbled, so read them from the page scans (`pdftoppm`) when building.

The PDF has 80 pages; PDF page numbers match the printed ones, and every listing's pages are present.

| Program | Author | Pages | Kind | Verdict |
|---|---|---|---|---|
| Oil Baron | Paul Knechtel (copyright April 1, 1979) | pp. 8-11, 14-23, 26 | Two to four oil company chairmen, one turn each half year: buy domestic or foreign oil and release it to the refineries, sell gas, buy smog units, research, stations, wells, refineries, lobbying and six stocks; equipment failures, E.P.A. fines, bankruptcy; reach the board's targets before your term (8 to 10 years) runs out | Strong candidate (the issue's biggest program; it needs computer rivals and a shorter turn, as the article says a two-player game takes an hour and a half) |
| Slalom | Denslo Hamlin (its title screen says "Ski Challenge") | pp. 50-55, 58-61 | A skier with seven headings comes down a scrolling hill through set gates: slalom, giant slalom or downhill; pointing downhill gains speed, turning loses it; hit a pole or a tree and the injuries depend on your speed; timed and rated | Strong candidate (real time, small, three set courses) |
| Drag Race | Chris Freund | pp. 28-31 | SPACE is the accelerator, 1 to 4 the gears, and you must let up to shift; 60 steps to get the highest speed without blowing the engine past about 10,000 rpm; over 130 mph is good, over 135 "pro" | Candidate (tiny and quick; wants an opponent in the other lane and a best speed) |
| Towers of Hanoi | Chet Kaczneski | pp. 44-47 | The classic puzzle, 1 to 7 disks, moves counted | Candidate (the puzzle is Edouard Lucas's, 1883; needs records, the fewest moves shown, and touch) |
| Christmas Show and Tell | Randy Hawkins, modified by Freida Day | pp. 33-36 | Two players: nine numbered answers flash up and vanish, then questions are asked in turn; a right number scores and keeps the turn, a wrong one gives a silly answer; round two counts double | Candidate (seasonal; only eighteen questions, so it needs more sets and a computer player) |

Also in the issue: an index to the Level II BASIC manual (pp. 39-42), Programming Hints (pp. 62-63), a bug report (p. 65), letters (pp. 71-72), used-computer prices (p. 57), ads and the TSE catalogue. Typing Tutor (p. 27), Safari (p. 74, already built from its April 1979 listing) and the others in the ads have no listing here.

## Notes for building

- **Oil Baron, winning (line 9936):** all at once: over $10,000,000 cash; refineries (R) over 4.1 to 6.1; class B stations over 21 to 40; class A over 16 to 30; foreign lobby over $150,000; domestic lobby over $75,000; crude to refined over 90%; smog units over eight tenths of the need; wells over 21 to 40. Ranges are rolled afresh every turn. The last chairman left also wins (line 9970).
- **Oil Baron, slips as printed:** a Colectro split halves Amertex's price, not Colectro's (line 3050: SA for SJ); QX is never set back to 0 (line 12000), so with three or four players, once player 1 is out the game ends itself a few turns later; CC never counts up (line 596), so the lobby reset at line 598 never happens. The article counts refinery units in tenths (31 units is R = 3.1), while the code wants more than 41.
- **Slalom:** missing a gate is never noticed: only hitting a pole is (lines 600 to 690), and line 8060 jokes about it. Running off the side is a BASIC error that line 55 turns into a tree. Speed is 2700 / (B + 40) mph, B the delay a row; 150 rows a course. Its best outcome of a crash is no injury and its worst is a tombstone.
- **Drag Race:** a step in gear 1 to 4 adds 4, 3.3, 2.5 or 2 to the tachometer and 1, .75, .5 or .3 to the speed (shown times 4); shifting sets the tachometer to 10; the engine blows above 50 plus 1 to 5 (times 200 rpm).
- **Christmas Show and Tell:** some answers are other people's characters (Rudolph, Frosty, the Grinch), so write new sets.

## The bug report (p. 65) and our ports

- **All Star Baseball (July):** lines 3890, 3910 and 3940 should add a time at bat for a bunt that fails or is a single. Our port follows the listing as first printed and has the bug: `bunt_frame` in `all-star-baseball/odin/game/rules.odin` never adds to `at_bats`, so a bunt single is a hit with no time at bat. Not fixed yet.
- **Ten Pin Bowling, Westward 1847, Melt Down:** printing and meter-display slips of the BASIC; our ports are written anew and do not use those lines.
- **Energy Cost (November):** not ported.

## Evaluated: December 22, 2026

Downloaded and catalogued at the user's "find the next issue of softside magazine to port". Which to build is the user's pick.

## Built: December 22, 2026

At the user's "Build all five", all five were built (24 native tests) and played to an ending in a browser; on the hub under December 1979.

- **Oil Baron** (`oil-baron/`): the oil market, refining, wholesale, smog units, research, the six investments, the six stocks, equipment failures, the E.P.A., interest, forced sales, bankruptcy and the board's nine targets. Readings: a split halves the stock that split; the end-of-game flag is reset; the lobby discount stops at its cap; refinery units are counted as the code counts them, not in the article's tenths. Added: three computer rivals (Cautious, Wildcatter, Tycoon), all of a turn's orders on five screens with the targets always shown, a forecast of next half year, the richest company winning when the term runs out, a quickest baronage.
- **Slalom** (`slalom/`): the three courses, seven headings, speeds, crashes, injuries and tombstone of the listing. Added: gates are watched, and a missed one adds ten seconds and takes a class off the rating (otherwise skiing straight down pays); a best time for each course.
- **Drag Race** (`drag-race/`): the listing's gears, tachometer, blowout and 60 steps. Added: a driver in the other lane (Rookie, Regular, Pro) or nobody, best speed and a tally.
- **Towers of Hanoi** (`towers-of-hanoi/`): one to seven disks. Added: undo, "show me how", the fewest moves, a best for each size, tapping.
- **Show and Tell** (`show-and-tell/`): the two rounds, scoring and silly answers of the listing, with five new sets of eighteen questions (Christmas, Fairy Tales, The Kitchen, The Farm, Pirates) in place of the printed ones. Added: three computer memories (Scatterbrain, Steady, Elephant) and three lengths of look.
