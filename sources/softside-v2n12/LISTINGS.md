# SoftSide Vol. 2 No. 12 (September 1980): program listings

Source: https://www.atarimania.com/mags/pdf/SoftSide_Vol_2_No_12.pdf (downloaded December 25, 2026). The twenty-fourth issue in this repo, after Vol. 2 No. 11 (August 1980), and the last of volume two.
`softside.txt` is the PDF's own OCR text layer (`pdftotext -layout`); the articles read well, the listings' OCR is garbled, so read them from the page scans (`pdftoppm -r 135`) when building.

The PDF has 96 pages; PDF page numbers match the printed ones.

| Program | Author | Machine | Pages | Kind | Verdict |
|---|---|---|---|---|---|
| Super Barricade | Paul Johnson, 1980 | Atari | p. 24 | Two players leave walls behind them and try not to be the first to crash, in eight directions, with diagonal walls that can be slipped through | Strong candidate: short, quick and new to the hub. Needs a computer opponent for one player |
| Dr. Livingston, In Search Of... | Carl and Karen Russell, Ralph and Becky Fullerton, 1980 | S-80 | pp. 26-29 | A two-word adventure: a dream of Africa that starts in a bedroom, with sixteen things to find and up to 250 points | Strong candidate, and the largest build. The people and places need new words; Lost Dutchman's Gold and Dog Star Adventure are the hub's other two |
| Foosball | Douglas Johnson | Apple | pp. 30-32 | Table football: each player moves three columns of paddles as one; first to 15 | Strong candidate: new to the hub. Needs a computer opponent |
| Lone Star Corral | Robert C. Hall III | S-80 | pp. 34-35, 75 | Fence in a horse that takes a random step every turn, in the fewest moves | Candidate: small and good; a kind of Isolate for one |
| Sleuth | Paul Johnson, 1980 | Atari | pp. 42-43 | Find words of adjacent letters in a 4 by 4 or 5 by 5 square in three minutes | Candidate: it only deals the letters and keeps the time, so a port should check the words, which takes a word list with a free licence. Never the name of the party game it adapts |
| Goal | Fred Pence, 1979 | Apple | pp. 14, 86 | Take turns to move one counter down a 6 by 5 grid, never back; whoever moves it into the goal wins | Candidate: tiny, a cousin of Nim; the listing's computer moves mostly by rule and chance |
| Ricochet | Paul Johnson, 1980 | Atari | pp. 48-49 | Find five targets hidden in a box from where shots come out | Skip: Reflection is already this game |
| Concentration II | Randy Hawkins | S-80 | pp. 22-23, 80 | Find 17 pairs of prizes and guess the secret five-digit number under them | Skip: Prize Board is already this game. A wild card, and digits drawn in pieces, could be added to it |
| One Liners | Harry A. Hopkins, Richard A. Vossell, Joseph Gaudreau and one unknown | S-80 | p. 29 | A pinwheel, a rocket taking off, mirrored patterns and a changing screen | Tiny moving pictures |

Not programs to port: the Stereo Generator, music for the Apple through a cassette recorder (pp. 18-19, 45, 74, 82), scaling of drawings (pp. 15, 83), HPLOT and DRAWTO for the S-80 (pp. 45, 78), hoofbeats (p. 41), part one of a data base for three machines (pp. 50-51, 66-68), and programs that look at memory (pp. 16, 76-77). The adventurer's guidebook (pp. 36-37) is advice on shorthand, maps and mazes.

The bugs column (p. 16) corrects two listings that we have ported, Draw Poker (April 1980) and Lost Dutchman's Gold (July 1980). All are slips of typing; nothing changes in our ports. The next issue (p. 94) announces Imhotep, World Series, Moon Landing, Earth Port II, Octadraw and Escape, and a look at how Dr. Livingston works.

## Notes for building

- **Super Barricade:** you may not hit a wall of either color or the edge. The joystick gives eight directions and a wall keeps going the way it last went. A diagonal wall is not solid: a diagonal move can pass between its squares. The loser's opponent scores a point, and the next round starts at once. The article's two plans are to box the other player in, or to wall off the largest area and live in it.
- **Dr. Livingston:** some 27 verbs and 46 nouns; directions, HINT, LOOK, I, SCORE and QUIT. Things brought back to one place score points; 215 ends the story, and speed adds up to 35 more. Trails lead somewhere else from one visit to the next. Hazards include quicksand, a leopard, a viper, an alligator and an angry village. Losing a thing can be worth it. The four authors give the map as numbers in DATA lines on p. 29. Its villagers are a caricature (thrown spears, a taste for people) and are not to be repeated.
- **Foosball:** three sizes of paddle; all three columns of a side move together, up and down only. Where the ball meets a paddle sets its slant. Both players press a button to start each ball. First to 15 goals.
- **Lone Star Corral:** a 10 by 10 field, a letter and a number for each fence. The horse moves one square in any direction to an empty square, at random, after you choose and before the fence lands, so a fence can land on the horse, which loses. Won when it cannot move; fewest moves is best.
- **Sleuth:** 96 letters in the bag, Q always comes with U. Words of 3, 4, 5, 6, 7 and 8 or more letters score 1, 1, 2, 3, 5 and 11; in the 5 by 5 game words of 4 to 8 or more score 1, 2, 3, 5 and 7. The photograph on p. 42 still shows the name of the party game. A word that two players found counts for neither. 50 points wins.
- **Goal:** move left, right or down, never onto a square that has been used. The first move chooses one of six columns.

## Evaluated: December 25, 2026

Downloaded and catalogued at the user's "Next issue".

## Built: December 25, 2026

At the user's "Build the top three", **Super Barricade**, **Dr. Livingston** and **Foosball** were built (12 native tests) and played in a browser; on the hub under September 1980. The other programs were not picked.

- **Super Barricade** (`super-barricade/`): the printed field of 67 by 33 squares, starting places, eight directions and diagonal walls with gaps. Changed: first to five rounds; both start at the first turn of either, and who moves first alternates; turning straight back is ignored instead of fatal. Added: a computer for red at three levels (it counts which squares each side can reach first), three speeds, a pad of eight arrows for each player.
- **Dr. Livingston** (`dr-livingston/`): the listing's map of 35 places, its uncertain trails, points (215, and up to 35 for finishing in under 190, 160 or 130 turns), five things to carry, both ways home, and all the tricks. All of the text is new, and the caricature of Africans is gone: the villages have a library, a goldsmith and a shop, and ask that spears be left at the gate. Changed: the spear falls from the sky; going barefoot sends you back to bed; the magic word leaves the doctor at the cave instead of anywhere on the map; UNDO replaces the one resurrection; looking costs no turn. In simulation a player who knows the dream finishes in 115 to 148 turns.
- **Foosball** (`foosball/`): the field of 40 squares, the six rods where the listing has them, men every 12 squares who come round again, three sizes, the ball that turns back from anybody's man, and the slant that depends on where it hits. Changed: smooth movement; every slant between the printed three; the ball quickens with each touch; a goal sends the next ball toward the scorer; to 5 or 15 goals. Added: a computer for yellow at three levels, three speeds, play by pointer, touch or keys.
