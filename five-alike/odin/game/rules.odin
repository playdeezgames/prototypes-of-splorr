package fivealike

// Five Alike (a working name). After "Yahtzee" by Al Lowe (SoftSide, July 1979), a computer
// version of the dice game; the name is a trademark, so the game and its top box are called Five
// Alike here. From the listing: up to nine players take thirteen turns each. The computer rolls
// all five dice; twice more you may re-roll the ones you pick (or score at once). Thirteen boxes:
// aces to sixes (the count of that face times the face), three of a kind and four of a kind (the
// sum of all five), a full house 25, a small straight 30, a large straight 40, five alike 50 and
// chance (the sum). A box that scores nothing is marked ** and is gone. A box can be scored once,
// except five alike: another five alike adds 50 there, also scores its face's box if that is
// still open, and earns another turn. 63 or more in the top six boxes is a bonus of 35. At the
// end each total is set against the record, 360 by Al Lowe.
// The listing's checks (lines 2000 to 2240) are kept: kinds by counting matching pairs, so a full
// house is exactly three and two (five alike is not a full house), and straights by which faces
// are present.
// Readings: a box already scored cannot be scored again (the listing let three and four of a
// kind be overwritten with **); the record is kept in the browser rather than by editing line
// 9000.
// New here: computer players, who weigh each hold by rolling it out.
// Pure rules: no platform imports.

MAX_PLAYERS :: 9
BOXES :: 13
ROLLS :: 3
RECORD :: 360
RECORD_BY :: "AL LOWE"
BONUS :: 35
BONUS_AT :: 63

Box :: enum {
	Aces,
	Twos,
	Threes,
	Fours,
	Fives,
	Sixes,
	Three_Kind,
	Four_Kind,
	Full_House,
	Small_Straight,
	Large_Straight,
	Five_Alike,
	Chance,
}

BOX_NAMES := [Box]string {
	.Aces           = "ACES",
	.Twos           = "TWOS",
	.Threes         = "THREES",
	.Fours          = "FOURS",
	.Fives          = "FIVES",
	.Sixes          = "SIXES",
	.Three_Kind     = "3 OF A KIND",
	.Four_Kind      = "4 OF A KIND",
	.Full_House     = "FULL HOUSE",
	.Small_Straight = "SMALL STRAIGHT",
	.Large_Straight = "LARGE STRAIGHT",
	.Five_Alike     = "FIVE ALIKE",
	.Chance         = "CHANCE",
}

// The listing's keys: 1 to 8, F, S, L, Y, C.
BOX_KEYS := [Box]u8 {
	.Aces           = '1',
	.Twos           = '2',
	.Threes         = '3',
	.Fours          = '4',
	.Fives          = '5',
	.Sixes          = '6',
	.Three_Kind     = '7',
	.Four_Kind      = '8',
	.Full_House     = 'F',
	.Small_Straight = 'S',
	.Large_Straight = 'L',
	.Five_Alike     = 'Y',
	.Chance         = 'C',
}

SCRATCH :: -1 // the listing's ** (a box that scored nothing)

Player :: struct {
	name:     string,
	computer: bool,
	box:      [Box]int, // 0 open, SCRATCH, or the score
}

Verdict :: enum {
	Scored,
	Scratched,
	Already, // "YOU'VE SCORED THAT ONE BEFORE"
	Refused, // five alike pressed when it can't take them
	Extra_Turn, // a second five alike
}

Game :: struct {
	p:       [MAX_PLAYERS]Player,
	n:       int,
	cur:     int,
	dice:    [5]int,
	held:    [5]bool,
	roll:    int, // rolls made this turn, 1 to 3
	turns:   int, // turns taken (extra turns not counted)
	over:    bool,
	rng:     u64,
}

next_random :: proc(g: ^Game) -> f32 {
	x := g.rng
	x ~= x << 13
	x ~= x >> 7
	x ~= x << 17
	g.rng = x
	return f32(x >> 40) / f32(1 << 24)
}

rnd :: proc(g: ^Game, n: int) -> int {
	return 1 + min(n - 1, int(next_random(g) * f32(n)))
}

init :: proc(g: ^Game, names: []string, computer: []bool, seed: u64) {
	g^ = {}
	g.rng = seed | 1
	for _ in 0 ..< 4 {next_random(g)}
	g.n = clamp(len(names), 1, MAX_PLAYERS)
	for i in 0 ..< g.n {
		g.p[i].name = names[i]
		g.p[i].computer = computer[i]
	}
	g.cur = 0
	first_roll(g)
}

// Line 8100: the computer rolls all five for you first.
first_roll :: proc(g: ^Game) {
	g.held = {}
	for i in 0 ..< 5 {g.dice[i] = rnd(g, 6)}
	g.roll = 1
}

can_reroll :: proc(g: ^Game) -> bool {
	return !g.over && g.roll < ROLLS
}

// Lines 600 to 690: re-roll every die not held.
reroll :: proc(g: ^Game) -> bool {
	if !can_reroll(g) {return false}
	for i in 0 ..< 5 {if !g.held[i] {g.dice[i] = rnd(g, 6)}}
	g.held = {}
	g.roll += 1
	return true
}

// Line 2000's H: matching ordered pairs, each die with itself included.
pairs :: proc(d: [5]int) -> int {
	h := 0
	for a in 0 ..< 5 {for b in 0 ..< 5 {if d[a] == d[b] {h += 1}}}
	return h
}

// Line 2100's H: 2 for a run of five faces, 1 for a run of four, else 0.
straight :: proc(d: [5]int) -> int {
	has: [7]bool
	for v in d {has[v] = true}
	h := 0
	for lo in 1 ..= 3 {if has[lo] && has[lo + 1] && has[lo + 2] && has[lo + 3] {h = 1}}
	for lo in 1 ..= 2 {if has[lo] && has[lo + 1] && has[lo + 2] && has[lo + 3] && has[lo + 4] {h = 2}}
	return h
}

sum :: proc(d: [5]int) -> int {
	s := 0
	for v in d {s += v}
	return s
}

// What the dice would put in a box (0 means a scratch).
value :: proc(d: [5]int, b: Box) -> int {
	switch b {
	case .Aces ..= .Sixes:
		face := int(b) + 1
		n := 0
		for v in d {if v == face {n += face}}
		return n
	case .Three_Kind:
		return pairs(d) >= 11 ? sum(d) : 0
	case .Four_Kind:
		return pairs(d) >= 17 ? sum(d) : 0
	case .Full_House:
		return pairs(d) == 13 ? 25 : 0
	case .Small_Straight:
		return straight(d) >= 1 ? 30 : 0
	case .Large_Straight:
		return straight(d) == 2 ? 40 : 0
	case .Five_Alike:
		return pairs(d) == 25 ? 50 : 0
	case .Chance:
		return sum(d)
	}
	return 0
}

// Lines 1000 to 1260 (and 1300 to 1340 for the extra turn).
score :: proc(g: ^Game, b: Box) -> Verdict {
	if g.over {return .Refused}
	pl := &g.p[g.cur]
	if b == .Five_Alike && pl.box[.Five_Alike] > 0 {
		if pairs(g.dice) != 25 {return .Refused}
		pl.box[.Five_Alike] += 50
		face := Box(g.dice[2] - 1)
		if pl.box[face] == 0 {pl.box[face] = value(g.dice, face)}
		// another turn, unless that filled the card
		for bb in Box {
			if pl.box[bb] == 0 {
				first_roll(g)
				return .Extra_Turn
			}
		}
		end_turn(g)
		return .Scored
	}
	if b == .Five_Alike && pl.box[.Five_Alike] == SCRATCH {return .Refused}
	if pl.box[b] != 0 {return .Already}
	v := value(g.dice, b)
	pl.box[b] = v > 0 ? v : SCRATCH
	end_turn(g)
	return v > 0 ? .Scored : .Scratched
}

end_turn :: proc(g: ^Game) {
	g.turns += 1
	if g.turns >= g.n * BOXES {
		g.over = true
		return
	}
	g.cur = (g.cur + 1) % g.n
	first_roll(g)
}

upper :: proc(pl: ^Player) -> int {
	t := 0
	for b in Box.Aces ..= Box.Sixes {if pl.box[b] > 0 {t += pl.box[b]}}
	return t
}

total :: proc(pl: ^Player) -> int {
	t := 0
	for b in Box {if pl.box[b] > 0 {t += pl.box[b]}}
	if upper(pl) >= BONUS_AT {t += BONUS}
	return t
}

open :: proc(pl: ^Player, b: Box) -> bool {
	return pl.box[b] == 0
}

// ---- the computer ----

// How much a box is worth to fill now with these dice, against what it is usually worth:
// scoring under par in a box you could have done better in costs you.
PAR := [Box]f32 {
	.Aces           = 2,
	.Twos           = 5,
	.Threes         = 8,
	.Fours          = 11,
	.Fives          = 14,
	.Sixes          = 17,
	.Three_Kind     = 15,
	.Four_Kind      = 6,
	.Full_House     = 12,
	.Small_Straight = 18,
	.Large_Straight = 12,
	.Five_Alike     = 10,
	.Chance         = 22,
}

worth :: proc(pl: ^Player, d: [5]int, b: Box) -> f32 {
	v := f32(value(d, b))
	w := v - PAR[b]
	if b <= .Sixes {
		face := f32(int(b) + 1)
		// toward the bonus: three of a face is par for it
		if pl.box[b] == 0 && upper(pl) < BONUS_AT {w += (v - 3 * face) * 0.6}
	}
	return w
}

best_box :: proc(pl: ^Player, d: [5]int) -> (best: Box, best_w: f32) {
	best_w = -1e9
	for b in Box {
		if !open(pl, b) {continue}
		w := worth(pl, d, b)
		if w > best_w {best_w = w; best = b}
	}
	// a second five alike is always taken
	if pl.box[.Five_Alike] > 0 && pairs(d) == 25 {return .Five_Alike, 100}
	return
}

// Rolls out a hold: the average worth of the best box after the rolls left.
@(private)
rollout :: proc(g: ^Game, pl: ^Player, hold: u8, rolls_left: int, samples: int) -> f32 {
	t: f32 = 0
	for _ in 0 ..< samples {
		d := g.dice
		for r in 0 ..< rolls_left {
			for i in 0 ..< 5 {
				if r == 0 && hold & (1 << uint(i)) != 0 {continue}
				if r > 0 {
					// on later rolls keep the most common face (a simple follow-up)
					counts: [7]int
					for v in d {counts[v] += 1}
					top := 1
					for f in 1 ..= 6 {if counts[f] >= counts[top] {top = f}}
					if d[i] == top {continue}
				}
				d[i] = rnd(g, 6)
			}
		}
		_, w := best_box(pl, d)
		t += w
	}
	return t / f32(samples)
}

// The computer's turn, one decision at a time: returns the dice to hold and whether to roll; when
// it will not roll, `box` is where to score.
computer_choice :: proc(g: ^Game) -> (hold: [5]bool, roll_again: bool, box: Box) {
	pl := &g.p[g.cur]
	b, now := best_box(pl, g.dice)
	if !can_reroll(g) || (pl.box[.Five_Alike] > 0 && pairs(g.dice) == 25) {
		return {}, false, b
	}
	left := ROLLS - g.roll
	best_mask := u8(31)
	best_v := now
	for mask in u8(0) ..< 31 {
		v := rollout(g, pl, mask, left, 40)
		if v > best_v + 0.5 {best_v = v; best_mask = mask}
	}
	if best_mask == 31 {return {}, false, b}
	for i in 0 ..< 5 {hold[i] = best_mask & (1 << uint(i)) != 0}
	return hold, true, b
}
