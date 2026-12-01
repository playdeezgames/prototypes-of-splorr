package awari

// Awari. After "Awari" by Scott Adams (SoftSide, May 1979; "modified Awari"), the traditional
// African sowing game. From the listing: fourteen holes, six small ones a side and a home at each
// end (the player's on his right), three beans in each small hole. A move picks up every bean in
// one of your holes and drops them one at a time counter-clockwise; both homes are skipped unless
// a bean is the last one in the hand (so a last bean may even fall in the opponent's home). A last
// bean in your own home lets you go again, as often as it happens. A last bean that lands alone in
// an empty small hole (on either side) takes itself and every bean in the hole opposite into the
// mover's home, if there are any. The round ends as soon as either side's small holes are all
// empty; the player who did not make the last move loses the beans left on his side, taken off his
// home's count; the bigger home wins the round, and the homes are tallied over many rounds.
// The computer (the medicine man) is the listing's: a last bean that reaches home first (hole 6
// with one bean, else hole 5 with two and hole 6 empty); otherwise each move is scored as its home
// lead after the move less the best reply it can see for you, and it learns: the first eight moves
// of every game it loses are kept, and while a game follows one of them a move that would repeat it
// costs two points. Its starting memory is the listing's fourteen DATA lines.
// New here: two players at one board, and the Elder, a computer that looks several moves ahead.
// Pure rules: no platform imports.

HOLES :: 14
HOME_SOUTH :: 6 // the player's (or player one's) home
HOME_NORTH :: 13 // the computer's (or player two's)
START_BEANS :: 3
MEMORY_MOVES :: 8 // moves of a lost game remembered
MEMORY_MAX :: 150 // the listing's DIM F(150)

// The listing's DATA: games the medicine man has lost, each its first eight moves in base 6.
START_MEMORY := [?]i64{1095754, 1094447, 1115657, 1562299, 1107407, 1084462, 1076966, 1093151, 115665, 864412, 880122, 1090974, 1089143, 1095736}

Side :: enum {
	South, // holes 0-5, home 6
	North, // holes 7-12, home 13
}

Board :: [HOLES]int

home_of :: proc(s: Side) -> int {return s == .South ? HOME_SOUTH : HOME_NORTH}
first_of :: proc(s: Side) -> int {return s == .South ? 0 : 7}
other :: proc(s: Side) -> Side {return s == .South ? .North : .South}

new_board :: proc() -> Board {
	b: Board
	for i in 0 ..< HOLES {
		if i != HOME_SOUTH && i != HOME_NORTH {b[i] = START_BEANS}
	}
	return b
}

Sow_Result :: struct {
	last:     int, // the hole the last bean fell in
	captured: int, // beans taken into the home by a capture (with the last bean), 0 if none
	again:    bool, // the last bean fell in the mover's home
}

// Sows hole m for the side whose home is `home` (lines 600-625).
sow :: proc(b: ^Board, m: int, home: int) -> Sow_Result {
	p := b[m]
	b[m] = 0
	pos := m
	for p >= 1 {
		pos += 1
		if pos > 13 {pos -= 14}
		if p == 1 || (pos != HOME_SOUTH && pos != HOME_NORTH) {
			b[pos] += 1
			p -= 1
		}
	}
	r := Sow_Result{last = pos}
	if b[pos] == 1 && pos != HOME_SOUTH && pos != HOME_NORTH && b[12 - pos] != 0 {
		r.captured = b[12 - pos] + 1
		b[home] += r.captured
		b[pos] = 0
		b[12 - pos] = 0
	}
	r.again = pos == home
	return r
}

side_empty :: proc(b: Board, s: Side) -> bool {
	f := first_of(s)
	for i in f ..< f + 6 {if b[i] != 0 {return false}}
	return true
}

round_over :: proc(b: Board) -> bool {
	return side_empty(b, .South) || side_empty(b, .North)
}

// The end of a round: the side that did not move last loses what is left on its side.
settle :: proc(b: ^Board, last_mover: Side) -> int {
	loser := other(last_mover)
	f := first_of(loser)
	k := 0
	for i in f ..< f + 6 {
		k += b[i]
		b[i] = 0
	}
	b[home_of(loser)] -= k
	return k
}

legal :: proc(b: Board, s: Side, pit: int) -> bool {
	return pit >= 0 && pit < 6 && b[first_of(s) + pit] > 0
}

// ---- the game: a round in progress and the tally ----

Kind :: enum {
	Medicine_Man, // the listing's computer, which learns
	Elder, // looks ahead
	Two_Players,
}

Game :: struct {
	kind:       Kind,
	board:      Board,
	turn:       Side,
	moves:      int, // C: moves made this round
	record:     i64, // F(N): this round's first eight moves in base 6
	memory:     [dynamic]i64,
	over:       bool,
	removed:    int, // beans taken off at the end
	last_mover: Side,
	last:       Sow_Result,
	last_hole:  int,
	// the tally over rounds
	wins, losses, ties: int, // South's view
	total:      [Side]int, // M1, M2
	learned:    bool, // the last round added a lost game to memory
	rng:        u64,
}

init :: proc(g: ^Game, kind: Kind) {
	mem := g.memory
	g^ = {}
	g.memory = mem
	g.kind = kind
	if g.memory == nil {
		for v in START_MEMORY {append(&g.memory, v)}
	}
	new_round(g, .South)
}

destroy :: proc(g: ^Game) {
	delete(g.memory)
	g.memory = nil
}

new_round :: proc(g: ^Game, first: Side) {
	g.board = new_board()
	g.turn = first
	g.moves = 0
	g.record = 0
	g.over = false
	g.removed = 0
	g.learned = false
	g.last = {}
	g.last_hole = -1
}

// Plays pit 0-5 of the side to move. Returns false if it is not a legal move.
play :: proc(g: ^Game, pit: int) -> bool {
	if g.over || !legal(g.board, g.turn, pit) {return false}
	s := g.turn
	m := first_of(s) + pit
	g.last_hole = m
	g.last = sow(&g.board, m, home_of(s))
	g.moves += 1
	if g.moves < 9 {g.record = g.record * 6 + i64(pit)}
	g.last_mover = s
	if round_over(g.board) {
		finish(g)
		return true
	}
	if !g.last.again {g.turn = other(s)}
	return true
}

finish :: proc(g: ^Game) {
	g.over = true
	g.removed = settle(&g.board, g.last_mover)
	g.total[.South] += g.board[HOME_SOUTH]
	g.total[.North] += g.board[HOME_NORTH]
	d := g.board[HOME_SOUTH] - g.board[HOME_NORTH]
	if d > 0 {
		g.wins += 1
		// the medicine man keeps the games he loses
		if g.kind == .Medicine_Man && len(g.memory) < MEMORY_MAX {
			append(&g.memory, g.record)
			g.learned = true
		}
	} else if d < 0 {
		g.losses += 1
	} else {
		g.ties += 1
	}
}

pow6 :: proc(n: int) -> i64 {
	r := i64(1)
	for _ in 0 ..< n {r *= 6}
	return r
}

// The listing's estimate of the opponent's best reply (lines 820-840): for each of South's holes,
// where its last bean would fall, one for wrapping round, plus the beans opposite an empty hole.
reply_threat :: proc(b: Board) -> int {
	q := 0
	for i in 0 ..< 6 {
		if b[i] == 0 {continue}
		l := i
		r := 0
		for x := b[i]; x >= 1; x -= 1 {
			l += 1
			if x != 1 && (l == 13 || l == 6) {l += 1}
		}
		for l > 13 {
			l -= 14
			r = 1
		}
		if b[l] == 0 && l != 6 && l != 13 {r = b[12 - l] + r}
		if r > q {q = r}
	}
	return q
}

// The medicine man's move for North (lines 800-890): a pit 0-5.
medicine_man_move :: proc(g: ^Game) -> int {
	b := g.board
	if b[12] == 1 {return 5}
	if b[11] == 2 && b[12] == 0 {return 4}
	best := -1
	d := -99
	for j in 7 ..= 12 {
		if b[j] == 0 {continue}
		t := b
		sow(&t, j, HOME_NORTH)
		q := t[HOME_NORTH] - t[HOME_SOUTH] - reply_threat(t)
		if g.moves <= 8 {
			k := i64(j - 7)
			want := g.record * 6 + k
			for f in g.memory {
				// INT(F(I)/6^(7-C)): at the eighth move that is F(I)*6
				prefix := g.moves <= 7 ? f / pow6(7 - g.moves) : f * 6
				if want == prefix {
					q -= 2
					break
				}
			}
		}
		if q >= d {
			best = j - 7
			d = q
		}
	}
	return best
}

// ---- the Elder: a plain look-ahead (negamax over home difference, extra turns kept) ----

ELDER_DEPTH :: 7

eval :: proc(b: Board, s: Side) -> int {
	return b[home_of(s)] - b[home_of(other(s))]
}

search :: proc(b: Board, s: Side, depth: int, alpha, beta: int) -> int {
	if round_over(b) {
		t := b
		// whoever moved last is the other side here, unless an extra turn ended it; scoring the
		// leftovers against the side to move is close enough for the search
		settle(&t, other(s))
		return eval(t, s) * 4
	}
	if depth == 0 {return eval(b, s) * 4}
	a := alpha
	best := -100000
	f := first_of(s)
	for pit in 0 ..< 6 {
		if b[f + pit] == 0 {continue}
		t := b
		r := sow(&t, f + pit, home_of(s))
		v: int
		if r.again && !round_over(t) {
			v = search(t, s, depth - 1, a, beta)
		} else {
			v = -search(t, other(s), depth - 1, -beta, -a)
		}
		if v > best {best = v}
		if v > a {a = v}
		if a >= beta {break}
	}
	return best
}

elder_move :: proc(g: ^Game) -> int {
	b := g.board
	s := g.turn
	f := first_of(s)
	best := -1
	bv := -1000000
	for pit in 0 ..< 6 {
		if b[f + pit] == 0 {continue}
		t := b
		r := sow(&t, f + pit, home_of(s))
		v: int
		if r.again && !round_over(t) {
			v = search(t, s, ELDER_DEPTH - 1, -1000000, 1000000)
		} else {
			v = -search(t, other(s), ELDER_DEPTH - 1, -1000000, 1000000)
		}
		if v > bv {
			bv = v
			best = pit
		}
	}
	return best
}

computer_move :: proc(g: ^Game) -> int {
	if g.kind == .Elder {return elder_move(g)}
	return medicine_man_move(g)
}

is_computer_turn :: proc(g: ^Game) -> bool {
	return !g.over && g.kind != .Two_Players && g.turn == .North
}
