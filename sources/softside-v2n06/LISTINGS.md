# SoftSide Vol. 2 No. 6 (March 1980): program listings

Source: https://www.atarimania.com/mags/pdf/SoftSide_Vol_2_No_06.pdf (downloaded December 23, 2026). The eighteenth issue in this repo, after Vol. 2 No. 5 (February 1980).
TRS-80 BASIC. `softside.txt` is the PDF's own OCR text layer (`pdftotext -layout`); the articles read well, the listings' OCR is garbled, so read them from the page scans (`pdftoppm -r 170` is clear) when building.

The PDF has 88 pages; PDF page numbers match the printed ones, and every listing's pages are present.

| Program | Author | Pages | Kind | Verdict |
|---|---|---|---|---|
| Broadway | Robert Saturn | pp. 40-53 | Produce a Broadway musical: raise a million dollars, hire twelve people, choose a theatre and designs, rehearse, read five reviews, then set advertising and ticket price week by week until you close | Strong candidate (the issue's big game; the author worked backstage on Broadway for ten years). The critics are real people and need inventing anew |
| Line-Four | Robert Speaks | pp. 18-22 | Drop men into nine columns, six high; four in a row in any direction wins; two players, with a running score | Strong candidate (short, familiar, fits touch). Needs a computer player. It plays like a well-known commercial game: credit Speaks and never use that game's name |
| Sonic Torpedoes | (William) Phillip Case, Jr., 1979 | pp. 69-71 | A fixed launcher, twenty torpedoes and three kinds of ship passing over; fire by saying "FIRE" into a microphone | Candidate (one button, small). As printed it is Duck Hunter with one gun, so it needs something of its own: the voice, or ships that differ |
| System Emulator | Roy Niederhoffer | pp. 28-35 | An April Fool: a false BASIC prompt that answers commands with jokes | Candidate as a Toy (nothing to win). The jokes are the author's and must be written anew, and some must go (see below) |
| Add | Terry Hazelett, November 1979 | pp. 12-15 | The computer gives an answer and the child finds two or three numbers that add up to it | Candidate only if gamified (any numbers will do, even 0, so there is little to solve) |

Also in the issue: Take a Part on voice control (pp. 72-73, how Sonic Torpedoes hears you), A Game Designer's View (Ian Chadwick, pp. 58-61, on SoftSide's own games), programming hints (a key-matrix chart, a live-key routine, getting back a program after NEW, pp. 65-66), letters (pp. 25-26), the bug report (p. 37) and ads. The word-guessing game on p. 68 is an advertisement with no listing.

## Notes for building

- **Broadway:** personnel are lines 2600 to 2710 (first fee, weekly pay, quality factor for each of three choices), designs 2720 to 2760, theatres 1110 to 1130, reviews 1720 to 2020, events 2240 to 2350, the week's sums 2380 to 2520. Quality factors are multiplied together, then cut to a few steps (lines 990 to 1040 and 1300 to 1320). Tickets sold are IX x P9 / 60 of the week's seats. Money raising gives no choice: it is a random track record times a random number, eight times, so about half of all producers must fail before they begin; give the player something to decide. Slips: line 920 pays the third choice the second one's wage; line 1940 goes to line 6025, which is not there; line 1660 says it doubles the personnel points but squares them; the article says ten jobs and 98% paid to investors, the listing twelve and 90%. Each dollar on or off the price moves the box office by 2 points for good (lines 2940 and 2950).
- **Line-Four:** the starting player changes each game, the men stay the same; Clear resets the score. The win test (lines 580 to 700) and the tie (all 54 places filled) are right.
- **Sonic Torpedoes:** 799 units of time and 20 torpedoes; a torpedo climbs 2 rows for each step the ship takes, one in the air at a time. Rating by hits: Granny, then Fair at 8, Good at 10, Very Good at 14, Marksman at 17 and Ace Shot at 20 (line 340). Each kind of ship has its own note. All three fly at the same height and speed. A microphone would need the browser's permission, so a key or tap must do as well.
- **System Emulator:** random "READY" prompts, false errors, false program loads, about fifty commands with a set joke, and a list of refusals (lines 65527 and 65528). Leave out line 710's and line 65527's mock-dialect jokes at the expense of Black people, and the jokes that use real products and authors (lines 210 to 238).
- **Add:** two or three numbers at random (line 220). After a second miss it offers to show four ways (line 960). That help never ends when the answer is 1, or 2 with three numbers, as RND never gives 0.

## The letters and bug report, and our ports

- **Dante's Inferno (January):** Thomas Hanlin III writes (p. 26) that it was "in a large part stolen from Roger Chaffee's 'Quest'", *Byte*, July 1979, with most descriptions changed. No reply is printed. Our port keeps the listing's map and ambush, with descriptions of its own, and credited only Gerard Bernor until December 23, 2026; now it names Quest too. Not checked against *Byte*. The bug report's line 2030 correction does not touch our port.
- **Backgammon and Deadstick (February):** rubbish in line 9130 and a needless line 1245; a doubled line 648 on the cassette only. Neither matters to our ports.

## Evaluated: December 23, 2026

Downloaded and catalogued at the user's "find the next issue of softside magazine to port".

## Built: December 23, 2026

At the user's "Build the top three", Broadway, Line-Four and Sonic Torpedoes were built (10 native tests) and played in a browser; on the hub under March 1980. System Emulator and Add were not picked.

- **Broadway** (`broadway/`): the listing's jobs, fees, qualities, theatres, reviews, events and weekly sums, with everyone hired from one sheet. Readings: the third choice is paid his own wage (line 920); the personnel quality is squared, as in line 1660; a price put up and down again gains nothing. Changed: as printed hardly any show pays its investors back, and the few that get away on advertising make 25 times their money, so the box office was tuned by simulation (a full house needs 36 points, not 60; advertising fades by 15% a week; ageing starts slower and grows). In 1,000 simulated shows each, a well-chosen and well-run company returns +45% at the middle, the dearest of everything -19%, the cheapest -56%. Added: a choice of whom to ask for money, opening on $600,000 or more, tips on four of the people, refusing the director, four weeks at once, and a track record that carries over. The critics and their words are invented.
- **Line-Four** (`line-four/`): the listing's board, turns and score. Added: Learner, Club Player (beat Learner 98 to 2) and Master (beat Club Player 19 to 4, one tie).
- **Sonic Torpedoes** (`sonic-torpedoes/`): Patrol is the listing. Reading: as printed the game ends as the twentieth torpedo leaves, so Ace Shot (20 hits) cannot be had; here it is let finish. Added: Raid (speeds, heights, both sides) and Sonar (ships seen only at a ping). Fire by voice is a link under the game: it asks for the microphone, reacts to any sudden sound as the listing did, and keeps and sends nothing.
- **Dante's Inferno**: its page, title screen and the README now mention Chaffee's "Quest", as the letter says.
