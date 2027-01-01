# SoftSide Vol. 3 No. 7 (April 1981): program listings

Source: https://www.atarimania.com/mags/pdf/SoftSide_Vol_3_No_07.pdf (downloaded January 1, 2027). The thirty-first issue in this repo, after Vol. 3 No. 6 (March 1981).
`softside.txt` is the PDF's own OCR text layer (`pdftotext -layout`); the articles read well, the listings' OCR is garbled, so read them from the page scans (`pdftoppm -r 130`) when building. The scans of this issue are clear.

The PDF has 100 pages. Page numbers below are the printed ones; the PDF's run 2 ahead.

| Program | Author | Machine | Pages | Kind | Verdict |
|---|---|---|---|---|---|
| Dominoes | Peter Kirsch | S-80 | pp. 48-51 | Three domino games (Block, Draw and Bergen) against the computer | **Built** as `dominoes` |
| International Bridge Contractors | Phillip Case | S-80 | pp. 22-24 | Hire crews, buy materials, pay for research and bid for bridges, from office manager to chairman of the board; one to four players | **Built** as `bridge-contractors` |
| Assault IV | Jerald Uptain | S-80 | pp. 42-44, 63-64 | Move infantry, armored and airborne divisions between four corps and push the front line across Germany in 1993 | **Built** as `assault-iv` |
| Skunk | John Daoust | Apple | pp. 58-59 | Push-your-luck with two dice, two to four players, one of them the computer | **Built** as `skunk` |
| Robot Builder | Arnold Gross | S-80 | pp. 70-72 | Roll a die for the twelve parts of a robot before the computer builds its own | Candidate: weak. All luck, no choices; for small children, so a Toy if built |
| Messiah | William Morris and John Cope | Atari | pp. 20-21 | Plays Handel's Hallelujah chorus in four voices while the sun rises behind three crosses | Candidate: weak. Nothing to do but listen; a Toy if built |
| Battle at Sea | Jon Voskuil | Apple | pp. 78-83 | Battleship for two to six fleets | Skip: the hub has Six Ships. Its free-for-all of up to six fleets could be added there |
| Math Decathlon | Jon Voskuil | Apple | pp. 66-68 | Events three (speed math) and four (count the stars), and the music | Wait: part two of four |
| Convoy | William Morris and John Cope | Atari | pp. 34-39 | The Atari version | Skip: the hub has Convoy (January 1981) |
| Strategy Strike | David Steenson (Atari version by Rich Bouchard) | Atari | pp. 60-62 | The Atari version | Skip: the hub has Strategy Strike (March 1981) |
| Flags | William Morris and John Cope | Apple | pp. 74-76 | The Apple version | Skip: weak in March 1981, and the same quiz |

Not programs to port: Modifying String Variables (p. 10), Perspective Drawing (p. 26), Applesoft Chaining (p. 54), What to Do After the Program Loads (p. 69, humour), Paddle Sound Effects (p. 83), Auto Modprog (p. 93), the one-liners (pp. 24 and 32) and the word puzzle (p. 77), all articles, utilities or page fillers.

The bugs column (p. 87) mends the S-80 disk version of Convoy, the printed keys of Tanks-a-Lot, a character string in the Atari Changing Hearts, the data base, and the Apple version of Strategy Strike, which looked for a miner as number 5 where it is number 8.

## Notes for building

- **Dominoes:** a double-six set. Block: seven tiles each, no drawing, to 50. Draw: seven each, draw until you can play, the last two in the yard are frozen, to 100. Bergen: six each, one draw a turn, to 15; 2 points for making both ends match, 3 when one of them is a double, 1 for going out. Two passes in a row end a hand. Built: the three games as listed, and three computer levels: Beginner (any bone that fits), TRS-80 (the listing's way) and Old Hand (new; it knows only its own hand and what the player could not play). Changed: drawing and passing only when nothing fits, and the whole chain is drawn.
- **International Bridge Contractors:** $40,000,000 to start; six kinds of bridge from pontoon to suspension, each with a cost per 100 feet; five crews cost $1,000,000; research cuts one kind's cost by a quarter; a news item a turn. One random bridge is offered a turn. The highest price a client takes is a random 1.8 to 10.8 times the list cost, and the player gets no hint of it, so the bid is a blind guess. Promotions go by cash; the chairman needs over $500,000,000. Built: the listing's costs, crews, materials, news sums, research, debts and ranks. Changed: two clients a turn to choose from, seen before buying; each sort of client has a range of five possible limits, shown as a green bar; a bid within a quarter over gets one second chance; "buy all it needs"; the risk of ruin is shown; computer firms; the news in new words; the fewest turns are kept. Money is `i64`, as `int` is 32 bits in the browser.
- **Assault IV:** sixteen divisions (eleven infantry, three armored, two airborne) dealt out at random, at most four in a corps, and no corps may be left empty. Strength is 8 for infantry, 10 for armored and 6 for airborne; a corps gains or loses ground by comparing its strength with the enemy's, which is the same in front of every corps, and a bad enough loss costs one or two divisions. The corps commanders sometimes attack without orders. Too many mistakes at the keyboard get the player relieved of command; drop that. The text has atomic weapons and jokes about being shot, to be rewritten. Built: Recruit is the listing's war; Veteran and General (new) have an uneven enemy that loses less, a rout when badly beaten, and for the General fresh enemy strength every day. The sums and what will come of each fight are shown. Dropped: the count of mistakes, the atomic weapons and being shot.
- **Skunk:** a one on either die loses the turn's points, two ones lose the whole score; the players set the goal. Widely known dice game (Pig with two dice). Built: the listing's rules, goals of 50, 100 or 200, and one last turn for everyone else once somebody has the goal. The Apple stops one time in four, as listed; Careful (new) stops at 20. Dropped: the paddle's rolling force.
- **Robot Builder:** body first; then wheels (six), neck and arms (two); the head needs the neck, the scanner needs the head. Much like the commercial game Cootie; never take that name.

## Evaluated: January 1, 2027

Downloaded and catalogued at the user's request for the next issue. The top four (Dominoes, International Bridge Contractors, Assault IV and Skunk) were built the same day at the user's request. Screenshots 111 to 114.
