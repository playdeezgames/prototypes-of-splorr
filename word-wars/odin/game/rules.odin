package word_wars

// Word Wars, after Rowland Archer's program for the S-80 (SoftSide, July 1981). Thirteen letters, three minutes, and
// as many words as you can make, but no more than five of any one length. The letters, the scoring, the double bonus
// and the tournament of five rounds are the listing's. New here: a word list does the arguing (in 1981 the other
// players and a dictionary did), a wrong word costs three seconds, and every roll is checked to have words in it.

WORDS :: #load("words.txt", string)
// words.txt is made by ../../tools/make_words.py from SCOWL; its licence is in ../../web/SCOWL-LICENSE.txt

BAG :: "AAAAAAAAABBCCDDDDEEEEEEEEEEEEFFGGGHHIIIIIIIIIJKLLLLMMNNNNNNOOOOOOOOPPQRRRRRRSSSSTTTTTTUUUUVVWWXYYZ"
ROUNDS :: 5
FEW :: 13
MANY :: 20 // in the last round
SECONDS :: 180
EXTRA :: 60
DOUBLE_AT :: 1750
LENGTHS :: 7 // 3 to 8, and 9 or more
EACH :: 5
LONGEST :: 15
PEOPLE :: 6
WRONG :: 3 // seconds
BONUS := [LENGTHS]int{0, 5, 10, 20, 40, 80, 160}

Word :: struct {
	n:   int,
	s:   [LONGEST]u8,
	won: int,
}

Seat :: struct {
	word:   [LENGTHS][EACH]Word,
	count:  [LENGTHS]int,
	score:  int, // this round
	total:  int, // the rounds before it
	double: bool,
}

Verdict :: enum {Good, Short, Unknown, Full, Had, No_Such_Letter, Too_Many}

Game :: struct {
	people: int,
	round:  int, // 1 to 5
	turn:   int,
	seat:   [PEOPLE]Seat,
	roll:   [MANY]u8,
	n:      int,
	clock:  f32,
	bad:    u8, // the letter a refused word tripped on
	rng:    u64,
}

rnd :: proc(g: ^Game, n: int) -> int {
	g.rng ~= g.rng << 13; g.rng ~= g.rng >> 7; g.rng ~= g.rng << 17
	return int((g.rng >> 11) % u64(n))
}

start :: proc(g: ^Game, seed: u64, people: int) {
	g^ = {rng = seed | 1, people = clamp(people, 1, PEOPLE), round = 1}
	for _ in 0 ..< 8 {rnd(g, 2)}
	deal(g)
}

// Rolls letters until there are words of every length up to seven to find, and something longer.
deal :: proc(g: ^Game) {
	bag := BAG
	g.n = g.round == ROUNDS ? MANY : FEW
	g.turn = 0
	g.clock = SECONDS
	for &s in g.seat {
		s.total += s.score
		s.word, s.count, s.score, s.double = {}, {}, 0, false
	}
	for _ in 0 ..< 200 {
		q := false
		for i in 0 ..< g.n {g.roll[i] = bag[rnd(g, len(bag))]; q |= g.roll[i] == 'Q'}
		if q {
			// the listing's own kindness: a Q brings a U
			k := rnd(g, g.n)
			for g.roll[k] == 'Q' {k = rnd(g, g.n)}
			g.roll[k] = 'U'
		}
		have := possible(g)
		ok := have[5] + have[6] >= 3
		for l in 0 ..< 5 {ok &&= have[l] >= EACH}
		if ok {return}
	}
}

// Every word in the list, one at a time; start with at = 0.
next_word :: proc(at: ^int) -> (w: string, ok: bool) {
	words := WORDS
	if at^ >= len(words) {return "", false}
	a := at^
	for words[at^] != '\n' {at^ += 1}
	w = words[a:at^]
	at^ += 1
	return w, true
}

letters :: proc(g: ^Game) -> (have: [26]int) {
	for c in g.roll[:g.n] {have[c - 'A'] += 1}
	return
}

fits :: proc(have: [26]int, w: string) -> bool {
	left := have
	for i in 0 ..< len(w) {
		k := (w[i] | 0x20) - 'a'
		left[k] -= 1
		if left[k] < 0 {return false}
	}
	return true
}

possible :: proc(g: ^Game) -> (count: [LENGTHS]int) {
	have := letters(g)
	at := 0
	for w in next_word(&at) {if fits(have, w) {count[min(len(w), 9) - 3] += 1}}
	return
}

known :: proc(w: string) -> bool {
	words := WORDS
	lo, hi := 0, len(words)
	for lo < hi {
		mid := (lo + hi) / 2
		a := mid
		for a > lo && words[a - 1] != '\n' {a -= 1}
		b := a
		for words[b] != '\n' {b += 1}
		// compare without regard to case
		c, i := 0, 0
		for c == 0 && (i < len(w) || a + i < b) {
			x := i < len(w) ? int(w[i] | 0x20) : 0
			y := a + i < b ? int(words[a + i]) : 0
			c = x - y
			i += 1
		}
		if c == 0 {return true}
		if c < 0 {hi = a} else {lo = b + 1}
	}
	return false
}

spelled :: proc(w: ^Word) -> string {return string(w.s[:w.n])}

has :: proc(s: ^Seat, w: string) -> bool {
	l := min(len(w), 9) - 3
	for i in 0 ..< s.count[l] {if same(spelled(&s.word[l][i]), w) {return true}}
	return false
}

same :: proc(a, b: string) -> bool {
	if len(a) != len(b) {return false}
	for i in 0 ..< len(a) {if a[i] | 0x20 != b[i] | 0x20 {return false}}
	return true
}

// Judges a word for whoever's turn it is, and pays for it. Only a word that is not a word costs time.
enter :: proc(g: ^Game, w: string) -> (v: Verdict, paid: int, doubled: bool) {
	s := &g.seat[g.turn]
	if len(w) < 3 {return .Short, 0, false}
	if len(w) > LONGEST {return .Unknown, 0, false}
	have := letters(g)
	left := have
	for i in 0 ..< len(w) {
		k := (w[i] | 0x20) - 'a'
		left[k] -= 1
		if left[k] < 0 {g.bad = k + 'A'; return have[k] == 0 ? .No_Such_Letter : .Too_Many, 0, false}
	}
	l := min(len(w), 9) - 3
	if has(s, w) {return .Had, 0, false}
	if s.count[l] == EACH {return .Full, 0, false}
	if !known(w) {g.clock -= WRONG; return .Unknown, 0, false}
	e := &s.word[l][s.count[l]]
	e.n = len(w)
	for i in 0 ..< len(w) {e.s[i] = w[i] & 0xdf}
	s.count[l] += 1
	bonus := BONUS[l] * s.count[l]
	if s.double {bonus *= 2}
	e.won = len(w) * 10 + bonus
	s.score += e.won
	if s.score > DOUBLE_AT && !s.double {s.double = true; g.clock += EXTRA; doubled = true}
	return .Good, e.won, doubled
}

// The best words this seat did not find, longest first.
missed :: proc(g: ^Game, seat: int, out: []string) -> (n: int) {
	have := letters(g)
	for want := LONGEST; want >= 5 && n < len(out); want -= 1 {
		at := 0
		for w in next_word(&at) {
			if len(w) != want || !fits(have, w) || has(&g.seat[seat], w) {continue}
			out[n] = w
			n += 1
			if n == len(out) {break}
		}
	}
	return
}

// On to the next player; true when everyone has had these letters.
pass :: proc(g: ^Game) -> bool {
	g.turn += 1
	g.clock = SECONDS
	return g.turn >= g.people
}

// On to the next round; false when the tournament is over.
advance :: proc(g: ^Game) -> bool {
	if g.round == ROUNDS {return false}
	g.round += 1
	deal(g)
	return true
}

// Seats from first to last, by this round's score or by the tournament's.
ranks :: proc(g: ^Game, whole: bool) -> (order: [PEOPLE]int) {
	worth :: proc(s: Seat, whole: bool) -> int {return s.score + (whole ? s.total : 0)}
	for i in 0 ..< g.people {order[i] = i}
	for i in 1 ..< g.people {
		for j := i; j > 0 && worth(g.seat[order[j]], whole) > worth(g.seat[order[j - 1]], whole); j -= 1 {
			order[j], order[j - 1] = order[j - 1], order[j]
		}
	}
	return
}
