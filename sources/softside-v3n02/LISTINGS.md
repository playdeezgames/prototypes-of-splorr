# SoftSide Vol. 3 No. 2 (November 1980): program listings

Source: https://www.atarimania.com/mags/pdf/SoftSide_Vol_3_No_02.pdf (downloaded December 25, 2026). The twenty-sixth issue in this repo, after Vol. 3 No. 1 (October 1980).
`softside.txt` is the PDF's own OCR text layer (`pdftotext -layout`); the articles read well, the listings' OCR is garbled, so read them from the page scans (`pdftoppm -r 130`) when building.

The PDF has 100 pages. Page numbers below are the printed ones; the PDF's run 2 ahead.

| Program | Author | Machine | Pages | Kind | Verdict |
|---|---|---|---|---|---|
| Kriegspiel | Ron Potkin | S-80 | pp. 34-40 | Hex wargame for two: sixteen pieces a side, mountains, a river, a combat table; first into the enemy capital wins | **Built** as `kriegspiel`, with a computer opponent, which the listing has not |
| Mad Scientist | Thomas Hamlin III | S-80 | pp. 52-55 | Text adventure: 64 places, secret passages, monsters; rescue the daughter before the house blows up | **Built** as `mad-scientist` |
| Collision | Mark Pelczarski | Apple | pp. 44-46 | After the arcade game "Head On": clear five ringed tracks of mines while a car comes the other way | **Built** as `ring-road`; Bohlke's Collision (July 1979) is another game and has the name |
| Trench | Tim Hays | Atari | pp. 66-67 | Fly a trench between three lasers, then line up on the exhaust vent and fire | Candidate; it is Star Wars by name (Death Star), so it needs its own names |
| Meteor Storm | Roy Harper | S-80, Atari, Apple | pp. 23-27 | Dodge or shoot meteors scrolling up the screen, with a hyperspace jump | Candidate: small |
| Boing! | Ron Webster (Atari version by James Garon) | S-80, Atari | pp. 82-83 | Keep a trampoline under Bouncing Barney, ten skill levels | Candidate: small |
| Space Slalom | Will Evans | S-80 | p. 23 | One-liner: steer between stars and boundaries | Tiny |
| Bowling (Applebowler) | Com-Soft, submitted by Phillip Case | Apple | pp. 47-49 | Bowling for one or two, stop a moving marker | Skip: the hub has Ten Pin Bowling (January 1979) |
| Engineer | David Bohlke (Atari version by James Hagani) | Atari | pp. 50-51 | Build a bridge past the inspector | Skip: the Atari version of Engineer (September 1979), which the hub has |

Not programs to port: Card Draw (p. 19) and Cards (pp. 57-59; subroutines), the data base part three (pp. 30-31), Keyboard Organ (pp. 62-63; plays notes from Apple keys), image rotation (pp. 74-75), Pocket Tape Dubber (p. 85) and Copycat + (p. 87; utilities). Ron Potkin's page on game design (p. 29) is worth reading for Kriegspiel: keep input simple, keep the board on the screen, do not talk down to the player.

The next issue (p. 94) announces Kidnapped (escape from ten floors, each a small adventure), a Christmas card, Baseball, Missile Evasion, and States and Capitals.

## Notes for building

- **Kriegspiel (built):** the listing's 120 hexes, starting places, values, moves, combat table (lines 20162-20167), odds, river and support rules, and numbered maps. A side has a capital, an engineer (value 1, moves 5), six tanks (2, 5) and eight infantry (1, 3). Ours differs so: the computer can play the southeast, at three levels; pieces are moved in any order and moves can be taken back; a piece that was already next to an enemy need not attack (the listing allowed that only by its "C" key); retreats and the attackers given up in an exchange are chosen for you, toward home and at the least cost; an army wiped out loses; a map where a capital is walled in is made again; the maps are not the same as the listing's for the same number. In 30 simulated wars each, Captain beat Cadet 19 to 11, General beat Cadet 26 to 4 and Captain 22 to 8; a war takes 8 to 14 turns.
- **Mad Scientist (built):** all 64 places and their ways are the listing's, with new words. One way was misprinted: place 34's "-2.5" is "-2,5", the way up into the graveyard. A test walks all 4,257 states of the house and finds a way out of every one. As listed: 151 to 300 moves until the house blows up, a monster about one move in thirty, five laser shots, slippery goo seven times in ten. Added: LOOK, HELP, UNDO, a saved story, and warnings 50, 25 and 8 moves before the end. The shortest rescue known is 32 moves.
- **Ring Road (built from Collision):** the listing's 23 by 13 board, five rings, 200 mines, two places at each gap to change rings (one for the other car), 5% chance at each gap that it leaves five-point mines until the next, and a second car from the third rack. Added: three cars instead of one, three speeds, and each rack 8% faster. In the listing the two cars of the third rack took turns at two steps; here both take one. A test driver that looks ahead clears five racks without a crash.
- **Trench:** the lasers aim halfway between the ship and the last place they fired at, so the way through is to keep moving. The last 20 miles are for lining up; pull up after the shot.

## Evaluated: December 25, 2026

Downloaded and catalogued at the user's "Next issue". Built the same day at the user's "Build the top three": Kriegspiel, Mad Scientist and Ring Road. Screenshots 93 to 95.
