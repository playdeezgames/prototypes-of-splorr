# SoftSide Vol. 3 No. 3 (December 1980): program listings

Source: https://www.atarimania.com/mags/pdf/SoftSide_Vol_3_No_03.pdf (downloaded December 26, 2026). The twenty-seventh issue in this repo, after Vol. 3 No. 2 (November 1980).
`softside.txt` is the PDF's own OCR text layer (`pdftotext -layout`); the articles read well, the listings' OCR is garbled, so read them from the page scans (`pdftoppm -r 130`) when building. The scans of this issue are clear.

The PDF has 100 pages. Page numbers below are the printed ones; the PDF's run 2 ahead.

| Program | Author | Machine | Pages | Kind | Verdict |
|---|---|---|---|---|---|
| Kidnapped! | Peter Kirsch | S-80 | pp. 52-56 | Text adventure: wake on the ninth floor of a strange building and get out floor by floor; 65 places, each floor a small adventure of its own | **Built** as `kidnapped` |
| Speedello | David Bohlke | Atari | pp. 88-89 | Othello against the computer and the clock: win, and win fast | **Built** as `speedello`. The name Othello is a trademark: credit lines only |
| Connect-a-Dot | Duane Barts | Apple | pp. 34-37 | Dots and boxes for two on ten by ten dots, where boxes toward the bottom right are worth more | **Built** as `connect-a-dot`, with a computer opponent, which the listing has not |
| Missile Evasion | Thomas Harleman | S-80 | pp. 43-46 | Gather the pellets of a maze on limited fuel while a missile, then two, hunts you on sight | Candidate: good, but close to Ring Road (November 1980) |
| Space Dodge | Michael McKenna (Atari version by Rich Bouchard) | S-80, Atari | pp. 70-71 | Cross a field where mines keep appearing, and come back | Candidate: small |
| States and Capitals | David Bohlke | Atari | pp. 80-83 | Each state is outlined on a map; pick its name or capital, all fifty against the clock | Candidate: the hub has State Capital Quiz (Vol. 1 No. 1), but not a map |
| Word Problems | Denslo Hamlin Jr. | S-80 | pp. 38-42 | Arithmetic word problems made from seven patterns | Candidate: weak; the hub has Math Drill |
| Baseball | David Bohlke, Steve MacLeay, Steve Justus | Apple | pp. 65-68 | Baseball for two with paddles | Skip: the Apple version of All Star Baseball (July 1979), which the hub has |
| Christmas Card | Fred Pence | Apple | pp. 20-21, 48-51 | A drawn card with music | Skip: nothing to play |

Not programs to port: the data base part four (pp. 30-33), Whoa! (p. 57), Squish-3 (pp. 59-60), Command (pp. 61-63), all utilities, and the one-liners (pp. 51, 94; drawings). The hints page (p. 94) corrects none of the games we have.

## Notes for building

- **Kidnapped! (built):** all 65 places, their ways, the things and every solution are the listing's, with new words. There is no chance in it. As listed: nothing goes down with you to the next floor; on the ninth floor an order is half an hour and a WAIT three, and the power fails at midnight (24 orders), after which one step without a lit flashlight is death. Ours differs so: the wires are live until that same moment (the listing let them be taped one order sooner); in the dark you may still light the flashlight; the power is off on the ninth floor only; the time counts only there; death can be taken back with UNDO; no limit of seven things. Changed on purpose: you lose your clothes only down to your underwear, the office workers are a typing pool, and no Liberace, Mary Poppins or Mr. Hyde. A test walks all 8,284 states: on no floor can you be stuck, but for the ninth, where it can be too late to find the light. The walkthrough in the test takes 152 moves.
- **Speedello (built):** the computer takes the legal square with the highest value from a fixed table (corners 9, the squares diagonal to them 1). Line 440 means a coin to decide between equals, but line 442 undoes it, so in the listing the last square always wins; ours uses the coin. That is the first level, SPEEDY. Added: SHARP (looks a move ahead), MASTER (five moves, and the last ten squares to the end) and a friend. A turn is missed only when there is no move (the listing let you pass by three illegal tries), and the game ends when neither can move, not only on a full board. In simulated games SHARP beat SPEEDY 49 of 60, MASTER beat SHARP 40 of 40. The rules agree with the known counts of positions up to eight moves.
- **Connect-a-Dot (built):** a box is worth the product of its column and row counted from 0 at the top left, but 1 along the top and left edges, so the corner box is worth 64 and the whole board 1,313. Added: a computer at three levels, boards of 5 by 5 and 7 by 7 dots besides the listing's 10 by 10, and drawing by finger instead of typing two pairs of numbers. EASY draws mostly at random; MIDDLING gives nothing away while it can help it; HARD counts the rows at the end and leaves two boxes to win the rest. In 40 games on each board MIDDLING beat EASY 36 to 40 times, HARD beat MIDDLING 34 to 37 times.
- **Missile Evasion:** pellets 10 points in the first maze and 20 in the second; the fuel gauge runs faster at Hot Shot. The missile chases only while it sees you along a passage, and turns at random otherwise. The game ends after two mazes.
- **Space Dodge:** the ship flies by itself; you steer only up and down. Leaving by the top or bottom is death.

## Evaluated: December 26, 2026

Downloaded and catalogued at the user's "Next issue". Built the same day at the user's "Build the top three": Kidnapped!, Speedello and Connect-a-Dot. Screenshots 96 to 98.
