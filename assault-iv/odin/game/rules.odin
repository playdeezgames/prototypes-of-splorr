package assault

// Assault IV, after Jerald Uptain's program for the TRS-80 (SoftSide, April 1981).
// Four corps in line, a reserve behind them, and an enemy that answers what you commit with as much of its own.

Div :: enum {Infantry, Armor, Airborne}
WEIGHT := [Div]int{.Infantry = 8, .Armor = 10, .Airborne = 6}
RESERVE :: 4
FULL :: 4 // divisions in a corps, or in reserve
ENEMY :: 136
DEEP :: 5 // lines from the middle to either end of the map

Level :: enum {Recruit, Veteran, General}

// What a lost corps battle costs the enemy, doubled for a heavy one, and the fresh troops it gets after each day.
// The listing's enemy is the Recruit's: it is gone in two or three days.
HURT := [Level]int{.Recruit = 8, .Veteran = 4, .General = 4}
FRESH := [Level]int{.Recruit = 0, .Veteran = 0, .General = 6}

Event :: enum {None, Enemy_Attacks, Corps_Attacks}

Fight :: struct {
	ours, theirs: int,
	ground:       int, // -2 to 1
	losses:       [Div]int,
	enemy_lost:   int,
}

Ending :: enum {None, Won_Ground, Won_Enemy, Broken, Destroyed, Relieved}

Game :: struct {
	level:  Level,
	at:     [5][Div]int, // the four corps and the reserve
	line:   [4]int, // lines won (or lost, below zero)
	enemy:  int, // its whole strength
	lean:   [4]int, // how it spreads what it commits; the Recruit's enemy spreads it evenly
	turn:   int,
	fight:  [4]Fight,
	rash:   int, // the corps that attacked without orders
	ending: Ending,
	rng:    u64,
}

random :: proc(g: ^Game, n: int) -> int {
	g.rng ~= g.rng << 13; g.rng ~= g.rng >> 7; g.rng ~= g.rng << 17
	return int((g.rng >> 11) % u64(n))
}

start :: proc(g: ^Game, level: Level, seed: u64) {
	g^ = {level = level, rng = seed | 1, enemy = ENEMY, rash = -1, turn = 1}
	for _ in 0 ..< 8 {random(g, 2)}
	// lines 80 and 1070-1120: eleven infantry, three armored and two airborne divisions, and four blanks, dealt by fours
	deck: [20]int
	for &c, i in deck {c = i < 11 ? 0 : i < 14 ? 1 : i < 16 ? 2 : 3}
	for i := 19; i > 0; i -= 1 {j := random(g, i + 1); deck[i], deck[j] = deck[j], deck[i]}
	for c, i in deck {if c < 3 {g.at[i / 4][Div(c)] += 1}}
	spread(g)
}

spread :: proc(g: ^Game) {
	g.lean = {}
	if g.level == .Recruit {return}
	for _ in 0 ..< 3 {
		a, b := random(g, 4), random(g, 4)
		n := random(g, 4) + 1
		g.lean[a] += n
		g.lean[b] -= n
	}
}

count :: proc(g: ^Game, c: int) -> int {return g.at[c][.Infantry] + g.at[c][.Armor] + g.at[c][.Airborne]}

strength :: proc(g: ^Game, c: int) -> (n: int) {
	for k, d in g.at[c] {n += k * WEIGHT[d]}
	return
}

army :: proc(g: ^Game) -> (n: int) {
	for c in 0 ..< 5 {n += count(g, c)}
	return
}

ground :: proc(g: ^Game) -> int {return g.line[0] + g.line[1] + g.line[2] + g.line[3]}

// Lines 1610-1630: the enemy commits the same share of its strength as you do of your divisions, and more as it is
// pushed back; each corps faces a quarter of that.
facing :: proc(g: ^Game, c: int) -> int {
	n := army(g)
	if n == 0 {return 0}
	e := f32(g.enemy) * f32(n - count(g, RESERVE)) / f32(4 * n)
	if w := ground(g); w > 0 {e += (f32(g.enemy) - 4 * e) * f32(w) / 80}
	return max(int(e) + g.lean[c], 0)
}

score :: proc(g: ^Game) -> int {
	return 10 * (ground(g) + (ENEMY - g.enemy) * 2 / 17 - (16 - army(g)))
}

can_move :: proc(g: ^Game, d: Div, from, to: int) -> bool {
	return g.ending == .None && from != to && g.at[from][d] > 0 && count(g, to) < FULL
}

ready :: proc(g: ^Game) -> bool {
	for c in 0 ..< 4 {if count(g, c) == 0 {return false}}
	return true
}

// Can this corps attack without orders? Lines 2350-2370: more than 28 strong, or more than 26 with two armored.
rash :: proc(g: ^Game, c: int) -> bool {
	s := strength(g, c)
	return s > 28 || s > 26 && g.at[c][.Armor] > 1
}

// One division to another place. Three times in a move the enemy may strike first (one in 30) or a strong corps may
// go off by itself (one in 100 each): then the battle is on, and this division never left.
move :: proc(g: ^Game, d: Div, from, to: int) -> Event {
	if !can_move(g, d, from, to) {return .None}
	for _ in 0 ..< 3 {
		if random(g, 30) == 0 {return .Enemy_Attacks}
		if r := random(g, 100); r < 4 && rash(g, r) {g.rash = r; return .Corps_Attacks}
	}
	g.at[from][d] -= 1
	g.at[to][d] += 1
	return .None
}

// What a battle at these odds brings: lines won, divisions lost, and what the enemy loses.
outcome :: proc(level: Level, ours, theirs: int) -> (lines, losses, enemy: int) {
	m := ours - theirs
	switch {
	case m > 5:
		return 1, 0, 2 * HURT[level]
	case m > 3:
		return 1, 0, HURT[level]
	case m > 1:
		return 1, 0, 0
	case m < -11 && level != .Recruit:
		return -2, 2, 0 // new: a rout
	case m < -5:
		return -1, 2, 0
	case m < -3:
		return -1, 1, 0
	case m < -1:
		return -1, 0, 0
	}
	return 0, 0, 0
}

battle :: proc(g: ^Game) {
	if g.ending != .None {return}
	before: [4]int
	for c in 0 ..< 4 {before[c] = facing(g, c)}
	for c in 0 ..< 4 {
		f := Fight{ours = strength(g, c), theirs = before[c]}
		losses: int
		f.ground, losses, f.enemy_lost = outcome(g.level, f.ours, f.theirs)
		for _ in 0 ..< min(losses, count(g, c)) {
			r := random(g, count(g, c))
			for d in Div {
				if r < g.at[c][d] {g.at[c][d] -= 1; f.losses[d] += 1; break}
				r -= g.at[c][d]
			}
		}
		g.enemy = max(g.enemy - f.enemy_lost, 0)
		was := g.line[c]
		g.line[c] = clamp(was + f.ground, -DEEP, DEEP)
		f.ground = g.line[c] - was
		g.fight[c] = f
	}
	g.rash = -1
	for l in g.line {if l == -DEEP {g.ending = .Broken}}
	switch {
	case g.ending != .None:
	case army(g) < 4:
		g.ending = .Destroyed
	case ground(g) < -14:
		g.ending = .Relieved
	case ground(g) > 12:
		g.ending = .Won_Ground
	case g.enemy < 28:
		g.ending = .Won_Enemy
	}
	if g.ending != .None {return}
	g.turn += 1
	g.enemy = min(g.enemy + FRESH[g.level], ENEMY)
	spread(g)
}

won :: proc(g: ^Game) -> bool {return g.ending == .Won_Ground || g.ending == .Won_Enemy}
