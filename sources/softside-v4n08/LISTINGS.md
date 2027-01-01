# SoftSide Vol. 4 No. 8 (May 1981): program listings

Source: https://www.atarimania.com/mags/pdf/SoftSide_Vol_4_No_08.pdf (downloaded January 1, 2027). The thirty-second issue in this repo, after Vol. 3 No. 7 (April 1981). No issue is missing between them: the magazine changed its volume number, and the cover says "Volume IV, Number Eight".
`softside.txt` is the PDF's own OCR text layer (`pdftotext -layout`; the articles read better without `-layout`). The listings' OCR is garbled, so read them from the page scans (`pdftoppm -r 130`) when building.

The PDF has 100 pages. Page numbers below are the printed ones; the PDF's run 2 ahead.

| Program | Author | Machine | Pages | Kind | Verdict |
|---|---|---|---|---|---|
| Orienteering at Jacque's Coulee | Michael A. O'Keefe | S-80 | pp. 87-97 | Find markers in the woods with a map, a compass bearing and a choice of speed | **Built** as `orienteering` |
| Dairy Farming | Scott Tapley | S-80 | pp. 48-52 | Buy a farm and cows, milk, feed, graze and sell, to 10,000 points in as few days as you can | **Built** as `dairy-farming` (the cover game) |
| Galaxia | Michael Prescott | Apple | pp. 39-45 | Aliens hover in ranks and swoop down in attack formation on a laser base | **Built** as `invader-from-ceres` |
| Bombardment | Alan Hartman | Atari | pp. 14-19 | Aim a crosshair ahead of rising missiles, some of which split, to save four bases | **Built** as `bombardment` |
| Trivia | Michael Bendik (the contents page has "Bendick") | Apple | pp. 30-31 | Six moving line patterns in a loop of twelve minutes; not a quiz | Candidate: weak. Nothing to do but watch; a Toy if built |
| Dodge | Matt Rutter | Atari | pp. 34-36 | Pick up pellets on ring roads while a computer car comes the other way | Skip: the hub has Ring Road (November 1980), the same game |
| Lunar Mission | Matt Rutter | Atari | pp. 60-61 | Land on a random moon with one tank of fuel for as many landings as you can | Skip: the hub has Moonlanding (October 1980) |
| Math Decathlon | Jon Voskuil | Apple | pp. 56-59 | Events five (lowest common denominator), six (magic squares) and seven (clock sums) | Wait: part three of four; the last is due in June 1981 |
| Domod | Rich Bouchard | S-80 | p. 61 | Edits the command files of the Model III's disk system | Skip: a utility for that machine only |

Not programs to port: Perspective Drawing, Part II (p. 53), the second word search puzzle (p. 13) and the one-liners.

The bugs column (p. 13) mends the sound routine of the S-80 Strategy Strike and a sound line in the Atari Boing; neither touches anything on the hub.

## Notes for building

- **Orienteering at Jacque's Coulee:** a map 600 by 600, 24 markers with two-letter codes. Set a start, a bearing (0 to 360) and one of five speeds; you go 25 meters at a time and are told what is around you, and which way is uphill. The most you can stray is 2 degrees at the slowest speed and as much as 35 at the fastest, and it grows as you tire. Within sight of a distinct feature you get your exact place. Following a road or stream along its own bearing takes the straying away. Time depends on speed and ground; a road is a third faster than woods. "PRAY" shows where you are when lost. The article suggests four ways to play: lessons, point to point, score in a set time, and Lost (someone else picks the start). **The map is of a real place and was made with a sponsor's grant: draw new maps, do not copy it.** The listing is long because every place on the map is written out as conditions; a map held as data needs none of that. Built: 999 new maps made from a number, 2,000 m square; the speeds, straying, tiring, paces, line-following, sightings and PRAY (three minutes) as listed; Course, Score and Lost. New: a good time to beat for each map, and the true track drawn at the end.
- **Dairy Farming:** $500,000, one of three farms (140 acres at $439,000, 115 at $399,000, 95 at $369,000), one barn, a 500-gallon cooler and a silo. Cows come from an auction, where more people means higher bids: Holstein, Brown Swiss, Ayrshire, Guernsey and Jersey, from about $1,500 down to $1,185, and from most milk to least. Feed is $2.50 a cow a day; grazing is free, but the grass runs out and must rest. Unfed cows spoil part of the milk, and one dies. Milk sells at $0.90 to $1.25 a gallon, 200 gallons at least, and what the cooler cannot hold goes at $0.75. Debts pay interest. Each day's holdings are turned into points and **added to the total**, so the goal is about a hundred days off; 105 days or fewer is the best rating. Faults: a rating line tests `D` where it means `DA`, and the barn holds 25 cows by the text and 35 by the code. Cows are bought one at a time by typing bids, and the days are much alike, so it needs faster buying, and something to plan for. Built: the farms, purse, breeds, crowd, prices, overflow milk and added-up points of the listing. Changed: a turn is a month, with seasons for grass, hay and milk; one bid a breed a month with its chance shown; buildings score by how full they are; the bigger farms come with cows; wages; loans on request; a short game to 4,000 points beside the listed 10,000.
- **Galaxia:** paddle and one button, five bases, three skill levels. The ranks do not fire; a few at a time swoop down. The game is Galaxian under nearly the same name, so give it a new name and new aliens. Built as Invader from Ceres (the user's title; a dwarf planet was the brief): the aliens are Cereals, and the top rank is Chet-Os, the cereal from the user's cartoon *The Adventures of Chet Wakely*, worth double. Three levels, six hits; a flier that gets past comes back with reinforcements, as listed. New: fliers spit, waves grow, and a finger steers with the gun firing by itself.
- **Bombardment:** four bases and a ship at the top, missiles from below, 15 shots a round, one to ten or so missiles, some splitting. 25 points a missile, 5 a shot left and 100 a base left, all times the level. Much like Missile Command; never take that name. Built: the listing's shots, bases, splitting, scores and colors by round; a base is rebuilt every 5,000 points. Tap to fire, or arrows and Space.

## Evaluated: January 1, 2027

Downloaded and catalogued at the user's request for the next issue. The top four (Orienteering, Dairy Farming, Invader from Ceres and Bombardment) were built the same day at the user's request. Screenshots 115 to 118.
