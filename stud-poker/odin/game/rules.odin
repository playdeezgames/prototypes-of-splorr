package stud_poker

// Stud Poker. After "Five Card Stud" by David Bohlke (SoftSide, April 1980). Five seats, any of them people,
// the computer in the rest. $200 each and a $10 ante; one card down and one up, then a bet, and another card
// up and another bet until everyone has five. The best hand showing speaks first. A raise is $1 to $9; once
// round the table with raises, once more to see them or drop (lines 320 to 400). Fifteen to twenty deals, and
// the most money wins.
// Readings, where the listing slips: a straight flush counts as one; two pairs go by the higher pair; an even
// pair is decided by the other cards and a true tie shares the pot (the listing gave it to the first seat);
// ace to five is a straight.
// Changed: as printed the computer's players look at everybody's down card before the last bet (lines 315 and
// 4010 to 4390). Here they know only what somebody in their seat could see. As printed your money can go below
// nothing; here a player with no more stays in for what they have put in.
// Pure rules: no platform imports.

import "proto:cards"

SEATS :: 5
STAKE :: 200
ANTE :: 10
MAX_RAISE :: 9

Card :: cards.Card

Seat :: struct {
	human:  bool,
	money:  int,
	hand:   [5]Card,
	got:    int, // cards of this deal in it: one who drops gets no more
	put:    int, // into this pot
	folded: bool,
	out:    bool, // no money to ante with
}

Phase :: enum {
	Betting,
	Shown, // the hand is over
	Over, // the game is
}

Act :: enum {
	See, // or check
	Raise,
	Drop,
}

Game :: struct {
	seats:  [SEATS]Seat,
	phase:  Phase,
	deck:   cards.Deck,
	dealt:  int, // cards each, 2 to 5
	deal:   int, // this is deal number
	deals:  int,
	level:  int, // what each has to have put in to stay
	turn:   int,
	first:  int,
	step:   int, // seats passed this time round
	again:  bool, // the second time round: no raises
	won:    [SEATS]int,
	alone:  bool, // everyone else dropped
	rng:    cards.Rng,
}

start :: proc(g: ^Game, humans: int, seed: u64) {
	g^ = {rng = seed}
	for &s, i in g.seats {s = {money = STAKE, human = i < humans}}
	g.deals = 15 + cards.next(&g.rng, 6)
	next_deal(g)
}

next_deal :: proc(g: ^Game) {
	able, people, able_people := 0, 0, 0
	for &s in g.seats {
		s.out = s.money <= 0
		if !s.out {able += 1}
		if s.human {people += 1; if !s.out {able_people += 1}}
	}
	if g.deal == g.deals || able < 2 || people > 0 && able_people == 0 {
		g.phase = .Over
		return
	}
	g.deal += 1
	cards.shuffle(&g.deck, &g.rng)
	g.level, g.alone, g.won = ANTE, false, {}
	for &s in g.seats {
		s.put, s.folded, s.got = 0, s.out, 0
		if s.out {continue}
		pay(&s, ANTE)
		s.hand[0] = cards.deal(&g.deck)
		s.hand[1] = cards.deal(&g.deck)
		s.got = 2
	}
	g.dealt = 2
	g.phase = .Betting
	open_round(g)
}

@(private)
pay :: proc(s: ^Seat, n: int) {
	k := min(n, s.money)
	s.money -= k
	s.put += k
}

pot :: proc(g: ^Game) -> (n: int) {
	for s in g.seats {n += s.put}
	return
}

in_hand :: proc(g: ^Game) -> (n: int) {
	for s in g.seats {if !s.folded {n += 1}}
	return
}

owes :: proc(g: ^Game, p: int) -> int {return min(g.level - g.seats[p].put, g.seats[p].money)}

can_raise :: proc(g: ^Game) -> int {
	if g.phase != .Betting || g.again {return 0}
	s := &g.seats[g.turn]
	return clamp(s.money - (g.level - s.put), 0, MAX_RAISE)
}

// The best hand showing, the first of equals.
showing :: proc(g: ^Game) -> int {
	best, at := -1, 0
	for &s, i in g.seats {
		if s.folded {continue}
		if v := cards.score(s.hand[1:g.dealt]); v > best {best, at = v, i}
	}
	return at
}

@(private)
open_round :: proc(g: ^Game) {
	g.first = showing(g)
	g.turn, g.step, g.again = g.first, 0, false
	find_turn(g)
}

// Moves on to whoever has something to decide: the next seat, the second time round, the next card, the end.
@(private)
find_turn :: proc(g: ^Game) {
	for {
		if in_hand(g) == 1 {
			g.alone = true
			finish(g)
			return
		}
		rich := 0
		for s in g.seats {if !s.folded && s.money > 0 {rich += 1}}
		for g.step < SEATS {
			g.turn = (g.first + g.step) % SEATS
			s := &g.seats[g.turn]
			if !s.folded && s.money > 0 && (s.put < g.level || !g.again && rich > 1) {return}
			g.step += 1
		}
		if !g.again {
			g.again, g.step = true, 0
			continue
		}
		if g.dealt == 5 {
			finish(g)
			return
		}
		for &s in g.seats {if !s.folded {s.hand[g.dealt] = cards.deal(&g.deck); s.got += 1}}
		g.dealt += 1
		g.first = showing(g)
		g.step, g.again = 0, false
	}
}

act :: proc(g: ^Game, a: Act, n := 0) -> bool {
	if g.phase != .Betting {return false}
	s := &g.seats[g.turn]
	switch a {
	case .See:
		pay(s, g.level - s.put)
	case .Raise:
		if n < 1 || n > can_raise(g) {return false}
		g.level += n
		pay(s, g.level - s.put)
	case .Drop:
		s.folded = true
	}
	g.step += 1
	find_turn(g)
	return true
}

hand_score :: proc(g: ^Game, p: int) -> int {return cards.score(g.seats[p].hand[:g.dealt])}

@(private)
finish :: proc(g: ^Game) {
	put, scores: [SEATS]int
	live: [SEATS]bool
	for &s, i in g.seats {
		put[i], live[i] = s.put, !s.folded
		if live[i] {scores[i] = hand_score(g, i)}
	}
	cards.settle(put[:], live[:], scores[:], g.won[:])
	for &s, i in g.seats {s.money += g.won[i]}
	g.phase = .Shown
}

// 1 the richest.
place :: proc(g: ^Game, p: int) -> (n: int) {
	n = 1
	for s in g.seats {if s.money > g.seats[p].money {n += 1}}
	return
}

// ---- the computer's players ----

Style :: struct {
	care:  f32, // drops this much sooner than the odds say
	push:  f32, // raises at this many times an even chance
	bluff: int, // out of a hundred
}

// TRS, KID, DOC, BALK and LAST: the listing's names, with a manner each.
STYLES := [SEATS]Style{{2.2, 1.3, 4}, {1.2, 1.05, 22}, {1.7, 1.2, 10}, {3.0, 1.6, 2}, {1.5, 1.4, 14}}

// The share of the pot seat p can expect, judging by its own hand and the cards that show.
chance :: proc(g: ^Game, p: int, tries: int) -> f32 {
	seen: [52]bool
	for &s, i in g.seats {
		for c, k in s.hand[:s.got] {if k > 0 || i == p {seen[c] = true}}
	}
	rest: [52]Card
	n := 0
	for c in 0 ..< 52 {if !seen[c] {rest[n] = c; n += 1}}
	total: f32
	for _ in 0 ..< tries {
		at := 0
		draw :: proc(g: ^Game, rest: []Card, at: ^int) -> Card {
			j := at^ + cards.next(&g.rng, len(rest) - at^)
			rest[at^], rest[j] = rest[j], rest[at^]
			at^ += 1
			return rest[at^ - 1]
		}
		mine, best, same := 0, -1, 0
		for &s, i in g.seats {
			if s.folded {continue}
			h := s.hand
			if i != p {h[0] = draw(g, rest[:n], &at)}
			for k in g.dealt ..< 5 {h[k] = draw(g, rest[:n], &at)}
			v := cards.score(h[:])
			if i == p {mine = v} else if v > best {best = v; same = 1} else if v == best {same += 1}
		}
		if mine > best {total += 1} else if mine == best {total += 1 / f32(same + 1)}
	}
	return total / f32(tries)
}

think :: proc(g: ^Game) -> (a: Act, n: int) {
	p := g.turn
	st := STYLES[p]
	owe := f32(owes(g, p))
	e := chance(g, p, 240)
	even := e * f32(in_hand(g))
	most := can_raise(g)
	luck := cards.next(&g.rng, 100)
	switch {
	case owe > 0 && e < owe / (f32(pot(g)) + owe) * st.care:
		return .Drop, 0
	case most > 0 && even > st.push:
		return .Raise, clamp(int((even - st.push) * 8) + 2 + cards.next(&g.rng, 3), 1, most)
	case most > 0 && luck < st.bluff:
		return .Raise, clamp(3 + cards.next(&g.rng, 7), 1, most)
	}
	return .See, 0
}
