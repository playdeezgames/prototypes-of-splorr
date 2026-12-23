#+build !js
package stud_poker

import "core:fmt"
import "core:testing"
import "proto:cards"

@(private)
hand :: proc(s: string) -> (h: [5]Card) {
	for i in 0 ..< len(s) / 2 {
		r, k := 0, 0
		for c, j in "23456789TJQKA" {if u8(c) == s[i * 2] {r = j}}
		for c, j in "SHDC" {if u8(c) == s[i * 2 + 1] {k = j}}
		h[i] = k * 13 + r
	}
	return
}

@(test)
hands_in_order :: proc(t: ^testing.T) {
	order := [?]string {
		"2S3H4D5C7S", "2S3H4D6C7S", "AS3H4D5C7S", "2S2H4D5C7S", "2S2H4D5C8S", "KSKH4D5C7S", "KSKHQDQC7S", "ASAH2D2C5S", "ASAH2D2C6S",
		"2S2H2D5C7S", "AS2H3D4C5S", "2S3H4D5C6S", "TSJHQDKCAS", "2S3S4S5S7S", "2S2H2D3C3S", "3S3H3D2C2S", "2S2H2D2C3S",
		"ASAHADACKS", "AS2S3S4S5S", "2S3S4S5S6S", "THJHQHKHAH",
	}
	last := -1
	for s in order {
		h := hand(s)
		v := cards.score(h[:])
		testing.expectf(t, v > last, "%s", s)
		// the order the cards came in does not matter
		h[0], h[3], h[4] = h[4], h[0], h[3]
		testing.expect(t, cards.score(h[:]) == v)
		last = v
	}
	a, b := hand("2S3H4D5C7S"), hand("2D3C4S5H7D")
	testing.expect(t, cards.score(a[:]) == cards.score(b[:]))
	k := hand("KSKHQDQC7S")
	testing.expect(t, cards.describe(cards.score(k[:])) == "KINGS AND QUEENS")
	r := hand("THJHQHKHAH")
	testing.expect(t, cards.describe(cards.score(r[:])) == "A ROYAL FLUSH")
	testing.expect(t, cards.score(k[:2]) > cards.score(k[1:3]))
}

// All 2,598,960 hands, against the numbers every poker book gives.
@(test)
all_hands :: proc(t: ^testing.T) {
	n: [cards.Kind]int
	for a in 0 ..< 48 {
		for b in a + 1 ..< 49 {
			for c in b + 1 ..< 50 {
				for d in c + 1 ..< 51 {
					for e in d + 1 ..< 52 {
						h := [5]Card{a, b, c, d, e}
						n[cards.kind_of(cards.score(h[:]))] += 1
					}
				}
			}
		}
	}
	testing.expectf(t, n == {.High = 1302540, .Pair = 1098240, .Two_Pair = 123552, .Three = 54912, .Straight = 10200, .Flush = 5108, .Full_House = 3744, .Four = 624, .Straight_Flush = 40}, "%v", n)
}

@(test)
sharing_the_pot :: proc(t: ^testing.T) {
	won: [4]int
	cards.settle({50, 50, 20, 50}, {true, true, true, false}, {5, 7, 9, 0}, won[:])
	testing.expectf(t, won == {0, 90, 80, 0}, "%v", won) // the short stack takes 20 from each
	cards.settle({21, 21, 21, 5}, {true, true, false, false}, {5, 5, 0, 0}, won[:])
	testing.expectf(t, won == {34, 34, 0, 0}, "%v", won)
	cards.settle({10, 25, 0, 0}, {true, true, false, false}, {5, 4, 0, 0}, won[:])
	testing.expectf(t, won == {20, 15, 0, 0}, "%v", won) // what nobody matched goes back
	cards.settle({10, 25, 30, 0}, {true, false, false, false}, {5, 0, 0, 0}, won[:])
	testing.expect(t, won == {65, 0, 0, 0})
}

// Whole games: the money never leaks, everybody can win, and good judgement beats bad habits.
@(test)
whole_games :: proc(t: ^testing.T) {
	Habit :: enum {
		Plays, // as the others do
		Always_Sees,
		Always_Raises,
		Drops,
	}
	mean: [Habit]int
	for h in Habit {
		wins: [SEATS]int
		drops, acts, shown, deals := 0, 0, 0, 0
		for seed in 1 ..= 60 {
			g: Game
			start(&g, 1, u64(seed) * 7919)
			for g.phase != .Over {
				if g.phase == .Shown {
					total := 0
					for s in g.seats {total += s.money}
					testing.expect(t, total == SEATS * STAKE)
					deals += 1
					if !g.alone {shown += 1}
					next_deal(&g)
					continue
				}
				a, n := Act.See, 0
				if g.turn != 0 || h == .Plays {
					a, n = think(&g)
					acts += 1
					if a == .Drop {drops += 1}
				} else if h == .Always_Raises && can_raise(&g) > 0 {
					a, n = .Raise, can_raise(&g)
				} else if h == .Drops {a = .Drop}
				testing.expect(t, act(&g, a, n))
				seen: [52]bool // no card is in two places
				for &s in g.seats {for c in s.hand[:s.got] {testing.expect(t, !seen[c]); seen[c] = true}}
			}
			testing.expect(t, g.deal <= 20)
			mean[h] += g.seats[0].money
			for i in 0 ..< SEATS {if place(&g, i) == 1 {wins[i] += 1}}
		}
		mean[h] /= 60
		fmt.printfln("%v: seat one ends with $%d; first places %v; %d%% of choices are drops; %d%% of deals shown", h, mean[h], wins, drops * 100 / acts, shown * 100 / deals)
	}
	testing.expect(t, mean[.Plays] > mean[.Always_Raises] && mean[.Plays] > mean[.Drops])
}

// A computer player's choice does not depend on a card it cannot see.
@(test)
no_peeking :: proc(t: ^testing.T) {
	for seed in 1 ..= 40 {
		g: Game
		start(&g, 0, u64(seed) * 104729)
		for g.phase == .Betting {
			h := g
			other := (g.turn + 1) % SEATS
			spare := h.deck.cards[0]
			h.seats[other].hand[0], h.deck.cards[0] = spare, h.seats[other].hand[0]
			a, n := think(&g)
			b, m := think(&h)
			testing.expect(t, a == b && n == m)
			act(&g, a, n)
		}
	}
}
