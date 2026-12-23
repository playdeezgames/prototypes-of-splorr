# SoftSide Vol. 2 No. 7 (April 1980): program listings

Source: https://www.atarimania.com/mags/pdf/SoftSide_Vol_2_No_07.pdf (downloaded December 23, 2026). The nineteenth issue in this repo, after Vol. 2 No. 6 (March 1980). A "special Casino Games issue"; the month is not on the contents page, but follows from the volume and the back-issue list on p. 17, which ends with March 1980.
TRS-80 BASIC. `softside.txt` is the PDF's own OCR text layer (`pdftotext -layout`); the listings' OCR is garbled, so read them from the page scans (`pdftoppm -r 130` is already clear) when building.

The PDF has 80 pages; PDF page numbers match the printed ones, and every listing's pages are present.

| Program | Author | Pages | Kind | Verdict |
|---|---|---|---|---|
| Stud Poker | Dave (David) Bohlke | pp. 48-54 | Five-card stud for five seats, up to four of them people, the rest the computer; 15 to 20 deals, most money wins | Strong candidate (a whole game with computer players; the best of the casino set) |
| ICBM | Rod Fitzgerald, December 1979 | pp. 24-27 | Steer a missile by compass bearing and climb angle to meet an incoming one before it lands | Strong candidate (nothing like it in the hub: a chase in three dimensions, steered by numbers) |
| Draw Poker | Lee Blumenthal and Joel Willard, April 1979 | pp. 55-62 | Five-card draw, you against the computer, $1,000 each, until one is broke | Strong candidate (one opponent that bluffs; can share its cards and hand ranking with Stud Poker) |
| Solitaire | James Garon | pp. 12-14 | The 33-hole peg puzzle, with a peg you may mark and try to finish with | Candidate (short, a classic, fits touch), but close to our Pyramids (the fifteen-peg triangle), so it needs something of its own, such as the marked peg as a goal and more starting boards |
| Slot Machine ("Compu-Slot") | James A. Hagan | pp. 40-47 | A three-wheel slot machine, one to five coins of a quarter or a dollar | Weak: nothing to decide, and we have Kiddy Slot. As a Toy only, or with a game built round the article's little old lady, who is paid to win |

Also in the issue: Take a Part (Garon on typing arrow characters into a listing, p. 14), "Hope It Doesn't Work" (Ron Potkin, pp. 18-19, an article on learning from typing errors), reviews of T-Short and Word Challenge (pp. 34-35), programming hints (pp. 19, 70, 71: printers, ON ERROR, entering machine code), the bug report (p. 31) and ads.

## Notes for building

- **Stud Poker:** $200 each, $10 ante, one card down and four up, a bet after each card from the second, raises of 1 to 9 with one raise a round. Hand scoring is lines 2000 to 2930, the computer's play lines 4000 to 4710. Checked with a copy of the scoring on 300,000 pairs of hands: it is mostly right, as each pair is counted twice. Slips: a straight flush counts as a plain straight (line 2680 overwrites the flush, so line 2700 never fires); two pairs are compared by their sum, so kings and queens beat aces and twos; equal pairs go to the first player, with no kicker; ace to five is no straight. **The computer peeks:** on the last card line 315 scores everybody's hand with the hole card, and lines 4010 to 4390 bet on the result. Before that it ignores its own hole card. A port needs an opponent that plays fair. Nobody can run out of money.
- **ICBM:** the missile starts 70 to 90 miles east or west and 66 to 86 north or south, at 3 to 4 miles a scan; yours is a quarter faster. A scan prints each one's position and your position as a percentage of its position on all three axes: keep the three equal and you are on a line to meet it, which the article does not say. Within 1.5 miles it goes off, and one time in five the missile survives and you launch again (line 1500). The space bar interrupts to change course; otherwise time runs. No score is kept.
- **Draw Poker:** $5 ante, bets to $100, draw three cards (four with an ace). Each hand the computer picks one of three styles at random (line 20) and bets on its own hand only; it does not peek. It bluffs (lines 820 and 5235) and sometimes says so (line 652). Slips: line 955 takes your raise from your bank where it should take your call; bets are never checked against either bank. The byline prints "Williard", the listing "Willard".
- **Solitaire:** the cross of 33, centre empty; 31 jumps is perfect. It never says that no jumps are left, and there is no undo. The article names a trade-marked version of the puzzle: do not use that name.
- **Slot Machine:** eleven stops a wheel (lines 1410 to 1630). By count of all 1,331 results it pays on 22% of pulls and keeps 2.6% of what is bet. The symbols called flag on the screen are "star" in the listing.

## The bug report, and our ports

- **Oil Baron (December):** p. 31 gives the targets as minimums: $10,000,000, 31 refinery units, 20 class S and 15 class A stations, $150,000 and $75,000 of lobbying, 90% refined, 80% of units with smog control, 20 domestic wells. They agree with line 9936 (and with our port, which follows it) but for the refineries, where the code wants more than 41. Our port shows its targets all the time, so nothing needs changing.

## Evaluated: December 23, 2026

Downloaded and catalogued at the user's "Next issue".

## Built: December 23, 2026

At the user's "Add Solitaire too" (to the top three), Solitaire, ICBM, Stud Poker and Draw Poker were built (13 native tests) and played in a browser; on the hub under April 1980. The slot machine was not picked.

- **Solitaire** (`solitaire/`): the listing's board, jumps and marked peg. A peg moves two holes at a time, so only four of the 32 can ever stand in the middle; mark another and the game says so. Added: five smaller boards (all proved to finish in the middle by the solver in the tests), undo, hints that say whether the middle can still be reached, the end of the game noticed, a best for each board.
- **ICBM** (`icbm/`): Base is the listing. Reading: the nearest approach during a scan counts, not only the distance at its end, as two missiles closing at eight miles a scan could otherwise fly through each other. Added: a view from the side, watches of ten with points for meeting them far out, giving a missile up, Towns (three possible targets, to be headed off) and Weavers (faster, and they change target once). In simulation somebody who points straight at the missile stops all ten at Base but about six at Towns; working out the meeting point stops about nine.
- **Stud Poker** (`stud-poker/`): the listing's stakes, ante, order of betting, raises and length of game. Readings: hands rank as in any poker book (all 2,598,960 were counted), ties share the pot, a player out of money stays in for what they have put in. Changed: the computer's players see only what somebody in their seat could see, which a test checks; each has a manner of their own.
- **Draw Poker** (`draw-poker/`): the listing's stakes, limits, draws, false draws, three styles a hand and owning up to a bluff. Readings: nobody bets more than either has; a call is paid as a call. Added: who speaks first changes every hand, three raises a round at most, a $300 table, leaving with your money. The computer deals itself the unseen cards to judge its chances, and counts how many you changed.
- **Shared:** `shared/odin/cards` (deck, hand ranking, side pots; tested in `stud-poker/odin/game`) and `shared/odin/cardart` (drawing them).
