package draw_poker

// Draw Poker. After "Five Card Draw" by Lee Blumenthal and Joel Willard (SoftSide, April 1980; dated April
// 1979). You and the computer, $1,000 each, a $5 ante, bets of up to $100 before and after the draw. You may
// change three cards, or four if you keep an ace. Play until one of you is broke.
// From the listing: the stakes, the ante and the limit, three ways of playing that the computer picks between
// for each hand (line 20), what it keeps and its false draws (lines 5170 to 5320), and its owning up to a bluff
// now and then (line 652).
// Readings: nobody can bet money they or the other have not got (the listing never looks); a call is paid as a
// call (line 955 takes your raise instead); equal hands share the pot (the listing gives them to you).
// New here: who speaks first changes every hand, three raises a round at most, a shorter $300 table, and the
// computer judges its chances by dealing the unseen cards to itself. It never looks at yours.
// Pure rules: no platform imports.

import "proto:cards"

ANTE :: 5
LIMIT :: 100
RAISES :: 3
YOU :: 0
TRS :: 1

Card :: cards.Card

Phase :: enum {
	First, // betting
	Draw,
	Second, // betting
	Shown, // the hand is over
	Over, // somebody is broke
}

Act :: enum {
	See, // or check
	Raise, // or bet
	Fold,
}

Style :: enum {
	Careful,
	Even,
	Bold,
}

Game :: struct {
	money:  [2]int,
	put:    [2]int,
	hand:   [2][5]Card,
	fresh:  [2][5]bool, // cards that came in the draw
	drew:   [2]int, // -1 not yet
	phase:  Phase,
	first:  int,
	turn:   int,
	spoken: int, // choices made this round
	raises: int,
	style:  Style,
	folded: int, // -1 nobody
	won:    [2]int,
	bluff:  bool, // the computer had nothing much, and says so
	hands:  int,
	deck:   cards.Deck,
	rng:    cards.Rng,
	belief: f32, // what the computer made of its chances, for its own later use
}

start :: proc(g: ^Game, stake: int, seed: u64) {
	g^ = {money = {stake, stake}, rng = seed, first = TRS}
	next_hand(g)
}

next_hand :: proc(g: ^Game) {
	if g.money[0] <= 0 || g.money[1] <= 0 {
		g.phase = .Over
		return
	}
	g.hands += 1
	g.first = 1 - g.first
	cards.shuffle(&g.deck, &g.rng)
	g.put, g.won, g.fresh = {}, {}, {}
	g.drew, g.folded, g.bluff = {-1, -1}, -1, false
	ante := min(ANTE, g.money[0], g.money[1])
	for p in 0 ..< 2 {
		pay(g, p, ante)
		for &c in g.hand[p] {c = cards.deal(&g.deck)}
		sort_hand(&g.hand[p])
	}
	g.style = Style(cards.next(&g.rng, 3))
	g.phase = .First
	open_round(g)
}

// Highest first, as the listing lays them out.
@(private)
sort_hand :: proc(h: ^[5]Card) {
	for i in 0 ..< 4 {
		for j in i + 1 ..< 5 {
			if cards.rank(h[j]) > cards.rank(h[i]) {h[i], h[j] = h[j], h[i]}
		}
	}
}

@(private)
pay :: proc(g: ^Game, p, n: int) {
	g.money[p] -= n
	g.put[p] += n
}

pot :: proc(g: ^Game) -> int {return g.put[0] + g.put[1]}

owes :: proc(g: ^Game, p: int) -> int {return max(g.put[1 - p] - g.put[p], 0)}

betting :: proc(g: ^Game) -> bool {return g.phase == .First || g.phase == .Second}

// The most that the one to speak may bet or raise.
can_raise :: proc(g: ^Game) -> int {
	if !betting(g) || g.raises == RAISES {return 0}
	p := g.turn
	return max(min(LIMIT, g.money[p] - owes(g, p), g.money[1 - p]), 0)
}

@(private)
open_round :: proc(g: ^Game) {
	g.turn, g.spoken, g.raises = g.first, 0, 0
	if g.money[0] == 0 || g.money[1] == 0 {end_round(g)} // nothing left to bet
}

@(private)
end_round :: proc(g: ^Game) {
	if g.phase == .First {
		g.phase = .Draw
		g.turn = g.first
	} else {
		finish(g)
	}
}

act :: proc(g: ^Game, a: Act, n := 0) -> bool {
	if !betting(g) {return false}
	p := g.turn
	switch a {
	case .See:
		pay(g, p, owes(g, p))
	case .Raise:
		if n < 1 || n > can_raise(g) {return false}
		pay(g, p, owes(g, p) + n)
		g.raises += 1
	case .Fold:
		g.folded = p
		finish(g)
		return true
	}
	g.spoken += 1
	if a == .See && g.spoken >= 2 {
		end_round(g)
		return true
	}
	g.turn = 1 - p
	return true
}

// How many of these may be changed.
may_change :: proc(h: [5]Card, keep: [5]bool) -> bool {
	n, ace := 0, false
	for k, i in keep {if !k {n += 1} else if cards.rank(h[i]) == 12 {ace = true}}
	return n <= 3 || n == 4 && ace
}

change :: proc(g: ^Game, keep: [5]bool) -> bool {
	p := g.turn
	if g.phase != .Draw || !may_change(g.hand[p], keep) {return false}
	n := 0
	for k, i in keep {
		if k {continue}
		g.hand[p][i] = cards.deal(&g.deck)
		g.fresh[p][i] = true
		n += 1
	}
	g.drew[p] = n
	if g.drew[1 - p] >= 0 {
		g.phase = .Second
		open_round(g)
	} else {
		g.turn = 1 - p
	}
	return true
}

score :: proc(g: ^Game, p: int) -> int {return cards.score(g.hand[p][:])}

@(private)
finish :: proc(g: ^Game) {
	live := [2]bool{g.folded != 0, g.folded != 1}
	scores := [2]int{score(g, 0), score(g, 1)}
	cards.settle(g.put[:], live[:], scores[:], g.won[:])
	for p in 0 ..< 2 {g.money[p] += g.won[p]}
	if g.folded == YOU && g.belief < 0.4 {g.bluff = cards.next(&g.rng, 10) < 4}
	g.phase = .Shown
}

// ---- the computer ----

// What to keep: anything made; four to a flush or a straight; a pair; an ace; else the two highest.
keeping :: proc(h: [5]Card) -> (keep: [5]bool) {
	h := h
	kind := cards.kind_of(cards.score(h[:]))
	#partial switch kind {
	case .Straight, .Flush, .Full_House, .Four, .Straight_Flush:
		return true
	}
	if kind == .High {
		for out in 0 ..< 5 { // four to a flush, or to a straight open at both ends
			suited, lo, hi, bits := true, 12, 0, 0
			s := cards.suit(h[out == 0 ? 1 : 0])
			for c, i in h {
				if i == out {continue}
				if cards.suit(c) != s {suited = false}
				lo, hi = min(lo, cards.rank(c)), max(hi, cards.rank(c))
				bits |= 1 << uint(cards.rank(c))
			}
			run := hi - lo == 3 && hi < 12 && bits == 0b1111 << uint(lo)
			if suited || run {
				keep = true
				keep[out] = false
				return
			}
		}
	}
	if kind == .High {
		best, second := 0, -1
		for c, i in h {if cards.rank(c) > cards.rank(h[best]) {best = i}}
		for c, i in h {if i != best && (second < 0 || cards.rank(c) > cards.rank(h[second])) {second = i}}
		keep[best] = true
		if cards.rank(h[best]) != 12 {keep[second] = true}
		return
	}
	for c, i in h {
		for d, j in h {if i != j && cards.rank(c) == cards.rank(d) {keep[i] = true}}
	}
	return
}

think_change :: proc(g: ^Game) -> (keep: [5]bool) {
	h := g.hand[g.turn]
	keep = keeping(h)
	n := 0
	for k in keep {if k {n += 1}}
	// lines 5230 and 5280: now and then a high card kept with a pair or three, to look like more
	kind := cards.kind_of(cards.score(h[:]))
	if (kind == .Pair && n == 2 || kind == .Three && n == 3) && cards.next(&g.rng, 100) < 15 {
		for k, i in keep {if !k {keep[i] = true; break}}
	}
	return
}

// The computer's share of the pot, from its own cards and how many the other changed.
chance :: proc(g: ^Game, p: int, want := 300) -> f32 {
	rest: [52]Card
	n := 0
	for c in 0 ..< 52 {
		mine := false
		for k in g.hand[p] {if k == c {mine = true}}
		if !mine {rest[n] = c; n += 1}
	}
	total: f32
	got := 0
	known := g.drew[1 - p]
	for _ in 0 ..< want * 20 {
		if got == want {break}
		at := 0
		for at < 10 {
			j := at + cards.next(&g.rng, n - at)
			rest[at], rest[j] = rest[j], rest[at]
			at += 1
		}
		theirs, mine: [5]Card
		copy(theirs[:], rest[:5])
		keep := keeping(theirs)
		out := 0
		for k in keep {if !k {out += 1}}
		if known >= 0 && out != known {continue}
		at = 5
		for k, i in keep {if !k {theirs[i] = rest[at]; at += 1}}
		mine = g.hand[p]
		if g.drew[p] < 0 {
			for k, i in keeping(mine) {
				if k {continue}
				if at == 10 { // the two of them can want eight cards
					rest[at], rest[n - 1] = rest[n - 1], rest[at]
				}
				mine[i] = rest[at]
				at += 1
			}
		}
		a, b := cards.score(mine[:]), cards.score(theirs[:])
		if a > b {total += 1} else if a == b {total += 0.5}
		got += 1
	}
	return got == 0 ? 0.3 : total / f32(got)
}

// How much it backs off when bet into, when it bets, how often it bluffs (out of a hundred).
MANNER := [Style][3]f32{.Careful = {0.22, 0.62, 5}, .Even = {0.15, 0.57, 12}, .Bold = {0.08, 0.52, 24}}

think :: proc(g: ^Game) -> (a: Act, n: int) {
	p := g.turn
	m := MANNER[g.style]
	owe := f32(owes(g, p))
	raw := chance(g, p)
	g.belief = raw
	// a bet means something, the more so the bigger it is
	e := raw - m[0] * (owe / LIMIT + 0.4 * f32(max(g.raises - 1, 0)))
	most := can_raise(g)
	luck := f32(cards.next(&g.rng, 1000)) / 10
	switch {
	case most > 0 && e > m[1] && luck < 85:
		return .Raise, clamp(int((e - 0.5) * 170) + cards.next(&g.rng, 21), min(5, most), most)
	case most > 0 && g.raises < 2 && raw < 0.42 && luck < m[2]:
		return .Raise, clamp(20 + cards.next(&g.rng, 66), min(5, most), most)
	case owe > 0 && e < owe / (f32(pot(g)) + owe):
		return .Fold, 0
	}
	return .See, 0
}
