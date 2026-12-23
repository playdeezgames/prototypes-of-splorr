# SoftSide Vol. 2 No. 5 (February 1980): program listings

Source: https://www.atarimania.com/mags/pdf/SoftSide_Vol_2_No_05.pdf (downloaded December 23, 2026). The seventeenth issue in this repo, after Vol. 2 No. 4 (January 1980); the cover prints "February 1980". From this issue the magazine calls itself *SoftSide: S-80 Edition*.
TRS-80 BASIC. `softside.txt` is the PDF's own OCR text layer (`pdftotext -layout`); the articles read well, the listings' OCR is garbled, so read them from the page scans (`pdftoppm`) when building.

The PDF has 80 pages; PDF page numbers match the printed ones, and every listing's pages are present.

| Program | Author | Pages | Kind | Verdict |
|---|---|---|---|---|
| Deadstick | Al Ragsdale | pp. 35-49 | Fly the Space Shuttle from the end of its reentry blackout to the runway without an engine: pitch and roll only, instruments, a map, two ground controllers with advice, four skills, three starting points | Strong candidate (the cover game, and unlike anything in the set; the author worked on the Shuttle and its flight equations are in the listing). The most work after Backgammon |
| Backgammon | Scott Adams, August-September 1978 | pp. 10-19 | Backgammon against the computer, moves typed as from-to | Strong candidate (a lasting game, fits touch; the longest listing). The rules are traditional, so there is no name to avoid |
| Parachute | Norman McAllister, 1979 | pp. 27-30 | Jump from a passing plane and pull the ripcord so that the wind carries you to the flag; points for how close; the game ends when you pull too late | Candidate (quick, two buttons, well suited to touch; small) |
| Play It Again, Sam | Alan J. Zett | pp. 54-57 | The computer plays a growing tune on four squares and you repeat it; four lengths, 8 to 32 notes | Candidate (small and familiar: it plays like the electronic toy Simon; credit Zett and never use that name) |
| Deep Six | Chris Freund | pp. 70-71 | A plane bombs a ship while the crew jump overboard; the article calls it a graphics display rather than a game | Weak as printed (nothing to do). A Toy, or a new game made from its picture |

Also in the issue: Outgoing Mail (pp. 6-7), Programming Tips (one-liners for the speaker port, p. 63), a bug report (p. 63), letters (p. 68), and ads. The "Special Space Game Section" (pp. 20-26) is all advertisements: Alien Invasion, Space Battles, Strange Odyssey and others have no listing here, nor have Amazing Mazes (p. 53), RPN Calculator and 9 Games for Pre-School Children (p. 59). Next month's issue is announced to have Sonic Torpedoes by Phillip Case.

## Notes for building

- **Deadstick:** four skills (0 Chimp, the autopilot flies; 1 Rookie; 2 Astropilot, with malfunctions, turbulence and lost messages; 3 Ace, no autopilot and no advice) and starts at reentry (Mach 10, 340 miles or more out), the traffic pattern (Mach 2.5 or more) or final approach, or your own figures (lines 1000 to 1047). A safe touchdown: sinking under 10 feet a second, under 220 knots, wings within 10 degrees of level, on a runway 5 miles long and a mile either side (lines 911 to 915; the article says a mile wide). Score 100, plus 10 for each skill level, less 10 for each later start, less 1 for each call or use of the autopilot, less 50 for a crash (lines 933 and 934). Line 650 already counts a call from FIDO and line 652 counts it again when it is shown. Flying straight over the runway at height stops the program with an overflow. The program steps 5 seconds a turn at height, less when low (line 201), so a page can run it in real time or faster. The dynamics are at lines 201 to 242 and the guidance (what FIDO, GUIDO and the autopilot want) at lines 605 to 631; both read cleanly in the scans. Two slips: the autopilot costs a point for every step it flies (line 637), not for each use as the article says; and taking back control always sets the skill to Rookie (lines 502 and 512), so an Astropilot who uses it is demoted. Over 400 knots is "BAIL OUT!" and the end (line 232).
- **Backgammon:** you play X from 24 down to 1, the computer O from 1 up to 24; points 26 and 0 are the bars, 27 and 25 are home. The computer tries every move and scores the position (lines 5000 and 8000; the weights are at line 35), and took up to five minutes over it. The human's move is checked for using every die that can be used (line 6500), but not for the rule that you play the larger if only one can be played. No doubling cube, gammons or backgammons: wins and losses only. "You'll not be warned if you forget to bear off." The computer always enters from the bar before it looks at anything else (line 5200).
- **Parachute:** wind is left, none or right for each jump, shown by a flag; the target is in a random place. You can jump only while the plane is between columns 5 and 47. Free fall drifts forward with the plane, the open chute drifts with the wind. 25 points for the flag, 10 for the target, 1 for landing. The introduction speaks of steering, but the listing has only J (jump) and P (pull): no steering. Nothing rewards a late pull.
- **Play It Again, Sam:** keys Y, G, H and B laid out as a diamond, pitches 190, 206, 228 and 255 (a larger number is a lower note). R repeats the tune, at no cost. One mistake ends the game.
- **Deep Six:** the picture is lines 10 to 15, the plane and bomb lines 20 to 60, and "BOOM!" line 105; the growing explosion at lines 100 to 104 is skipped by the GOTO at the start of line 100.

## The bug report (p. 63) and our ports

- **Isolate (November):** January's correction to lines 100 and 110 was itself wrong and is printed again; not in our port.
- **Oil Baron (December):** too big for a 16K machine; leave out the bar graph. Of no interest to our port.

## Evaluated: December 23, 2026

Downloaded and catalogued at the user's "find the next issue of softside magazine to port".

## Built: December 23, 2026

At the user's "Build the first four", Deadstick, Backgammon, Parachute and Play It Again, Sam were built (14 native tests) and played in a browser; on the hub under February 1980. Deep Six was not picked.

- **Deadstick** (`deadstick/`): the listing's flight and guidance equations in its own steps, four skills, three starts, faults, wrecks and score. Its autopilot lands all of 1,200 simulated flights. Readings: the autopilot costs a point for each use, not each step, and taking over does not demote you; a call from the ground is counted once, and again only if unheeded for four steps; the pilot's stick in the flare answers as the autopilot's does (45 in line 534, not 30) and FIDO calls the flare at a tenth of the height, not a fifth, and watches the landing speed. As printed, a pilot who did everything the ground said crashed every time; now about nine in ten such flights from reentry land. Flying over the runway no longer stops the program. Added: smooth instruments, the wanted figures for a Rookie, a manual, time that can be hurried, a best score for each skill and start. Left out: typing in your own starting figures.
- **Backgammon** (`backgammon/`): Learner (Adams with a wandering mind), Adams (the listing's weights and rules for judging a position, applied to every legal turn) and Sharp (new). In 400 simulated games each, Adams beats Learner 81% and Sharp beats Adams 60%. Added: two players, matches to 1, 3 or 5 points with gammons and backgammons, undo, the larger-die rule. No doubling cube.
- **Parachute** (`parachute/`): Club is the listing. Added: a meet of ten jumps; Gusty (two layers of wind) and Canopy (steering, as the article speaks of). Every flag can be reached.
- **Play It Again, Sam** (`play-it-again-sam/`): the listing's diamond, keys, four lengths and free repeats. Added: Backwards, Duel (two players add a note in turn), and the longest tune played.
