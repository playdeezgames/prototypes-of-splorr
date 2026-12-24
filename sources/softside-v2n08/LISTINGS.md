# SoftSide Vol. 2 No. 8 (May 1980): program listings

Source: https://www.atarimania.com/mags/pdf/SoftSide_Vol_2_No_08.pdf (downloaded December 24, 2026). The twentieth issue in this repo, after Vol. 2 No. 7 (April 1980). A *Star Trek* special, with photographs from the 1979 film; the month is not on the contents page, but p. 7 announces the new editor "effective with the June issues" and p. 69 is headed with a May calendar.
TRS-80 BASIC. `softside.txt` is the PDF's own OCR text layer (`pdftotext -layout`); the listings' OCR is garbled, so read them from the page scans (`pdftoppm -r 130` is clear) when building.

The PDF has 96 pages; PDF page numbers match the printed ones, and every listing's pages are present.

| Program | Author | Pages | Kind | Verdict |
|---|---|---|---|---|
| Star Trek III.4 | Lance Micklus, November 1979 | pp. 40-65 | Explore 192 quadrants (8 by 8 by 3), survey five planets, stop 20 warships and be back at base by the date given; up to two hours, with saving | Strong candidate (the best known program in the magazine so far, and nothing like it in the hub), and the biggest listing yet. Needs its own name and world |
| Encounter in the Near Tholian Sector | Barry L. Adams, 1979 | pp. 72-85 | A turn-based duel with one warship after another: nine orders, all paid from one store of energy | Strong candidate (short, tense, fits touch; the fighting and the exploring do not overlap). Needs its own name and world |
| The $44,000,000 Star Trek Game: five screens from the film | Jesco von Puttkamer, 1978, changed to Level II by Lance Micklus | pp. 18-32 | Five animated displays made on a TRS-80 for the sets of the 1979 film: force field, reactor, life support, power use, star table | Candidate as a Toy (no play in it, but a rare piece of history). Could be a console where the faults it shows are yours to put right |
| Day of the Week | George Blank (algorithm by Gruenberger, Jaffray and Beitz) | p. 69 | Give a date, get its day | Weak alone, as a Tool; better as a small quiz that teaches working out the day in your head. The only listing here given to the public domain |
| Livekeys | A. Douglas Werbeck, 1980 | pp. 12-13 | Eight working lines that send each key to a line printer | Skip: a browser has nothing for it to do |

Also in the issue: "Outgoing Mail" (pp. 6-7: James Garon becomes the editor), a review of Bohlke's Tycoon (pp. 37-38), letters (p. 68), programming hints (pp. 86-87: sound input, the BREAK key), the bug report (p. 87; the contents page says 89) and ads. The programs in the ads (Galactic Trilogy, Bee Wary and others) have no listing here.

## Names

Three of the five use *Star Trek*, whose names belong to Paramount; the magazine thanks the studio for its help. A port should take the rules and none of the names: no Enterprise, Klingons, Tholians, Federation, Star Fleet, stardates, phasers, photon torpedoes, dilithium or crew, no ship outlines from the films, and a title of its own. The credit line can still name the original program and its author, as every port here does.

## Notes for building

- **Star Trek III.4:** the galaxy is one number a quadrant (warships, bases, stars, planets, type), negative until seen. Twelve orders (0 to 11). Energy starts at 3,999, torpedoes at three; the date starts at 2200 (the orders on p. 41 say 2000) and the mission is due by 2500, with a warning from 2470. Every turn costs 0.2 of a day and 10, 40 or 90 energy for green, yellow or red alert (line 2480), so a red alert left on is slow death. A trip of length L at speed K costs L x K^3 energy and 2L^2/K days (line 5940). Black holes and class O stars kill at once; around the pulsar the sensors show only noise, and warships hide there. One space storm in a hundred turns. The score is 1 for each quadrant seen, 20 for each planet surveyed and 10 for each warship, 492 in all, less 10 for each day late, divided by 4.91 to make a rating out of 100. Rewards run from "promoted" to "executed" (p. 64). Everything is a page of text: a port should show the map, the quadrant and the ship at once.
- **Encounter in the Near Tholian Sector:** the date you type in is a hidden difficulty setting: it decides how many ships come (at most a thousandth of it, so one to nine), your energy, theirs, and how far off they start (lines 20 to 40). Its nine orders: forward weapons, rear weapon, torpedo, close in, veer off, stand by, move energy to the shields, recharge, repair. Forward weapons and torpedoes reach only ahead and the rear one only behind, so where the enemy lies matters more than how far off it is. Below five million meters a torpedo also strikes back at whoever fired it (lines 160 to 165). The enemy pays for its shots from its own store as you do, can lose each weapon and engine, and blows itself up, hurting you if you are close, when it is almost out of energy or has no weapon or engine left (lines 85 and 370). Differences between the article and the listing: forward weapons cost 700 (article 500), the rear 350 (250), repairs 650 (625). The insults on losing are on p. 80.
- **The five screens:** fixed pictures with a few seconds of animation each; only the force field and the power bars are random. The star table (pp. 30-32) gives brightness and position of the navigators' stars, and ends partway through the alphabet, as Micklus notes.
- **Day of the Week:** checked against the calendar for every day from 1583 to 4999: right until February 29, 4000, then a day out, because it drops that leap day on purpose, a correction the real calendar has never adopted. It takes impossible dates such as February 31 without a word.

## Letters and hints, and our ports

- **Sonic Torpedoes (March):** Al Ragsdale's letter (p. 68) asks that the last torpedo be allowed to hit or miss before the game ends; our port already does. It also adds steering the torpedo in flight by saying a short "dit" for left or a long "dah" for right: a possible extra class for our port.
- **Play It Again, Sam (February):** the bug report (p. 87) concerns only lines too long to type. Nothing changes.

## Evaluated: December 24, 2026

Downloaded and catalogued at the user's "Next issue".

## Built: December 24, 2026

At the user's "Build the top two", Star Trek III.4 and Encounter in the Near Tholian Sector were built as **Far Survey** and **Picket Duty** (8 native tests) and played in a browser; on the hub under May 1980. Titles, ships and world are ours; the originals are named only in the credit lines, which add that the games are not connected with the series or its owners.

- **Far Survey** (`far-survey/`): the listing's contents of space, costs, damage, storms and score. Readings: looking at the charts and changing the alert take no turn; a jump into a danger already on the chart is refused; the alert turns aside a quarter (yellow) or half (red) of each hit, which the article promises but the listing does not do; a star swallows a torpedo, while hitting a base or planet still ends your command; the repair order runs six rounds and takes a day (the listing's runs eleven by accident, for nothing); the ship stops short of obstacles, so nothing is rammed. Changed: the region, the chart and the ship's state are in view together. Added: a short survey (50 regions, 70 days), and the survey is kept after every order. As printed, only a visit tells which planets live, which is what uses up the 300 days.
- **Picket Duty** (`picket-duty/`): the listing's nine orders, costs, fading of weapons, damage and raider's thinking. Readings: each ship has a bearing of its own, where the listing swings one shared angle by about 140 degrees a move; an order you cannot pay for is refused, where the listing ends the game. Changed: three stations in place of the date that secretly set the difficulty; between raiders the ship is mended and its screens brought back to 3,500, without which hardly anybody won; the plot, and what each weapon would do now, are shown. In simulation random orders win 2% at Siege, a careful habit 28%, and thinking each order through 97%.
