package cards

// Playing cards and poker hands, for the poker prototypes. A card is 0 to 51: rank = card % 13 (0 is the
// two, 12 the ace), suit = card / 13. Pure: no platform imports. Tested in stud-poker/odin/game.

import "core:fmt"

Card :: int

rank :: proc(c: Card) -> int {return c % 13}
suit :: proc(c: Card) -> int {return c / 13} // spades, hearts, diamonds, clubs

RANKS := [13]string{"2", "3", "4", "5", "6", "7", "8", "9", "10", "J", "Q", "K", "A"}
NAMES := [13]string{"TWO", "THREE", "FOUR", "FIVE", "SIX", "SEVEN", "EIGHT", "NINE", "TEN", "JACK", "QUEEN", "KING", "ACE"}

Kind :: enum {
	High,
	Pair,
	Two_Pair,
	Three,
	Straight,
	Flush,
	Full_House,
	Four,
	Straight_Flush,
}

// A small random source, so that rules can be replayed from a seed.
Rng :: u64

next :: proc(r: ^Rng, n: int) -> int {
	r^ += 0x9E3779B97F4A7C15
	z := r^
	z = (z ~ (z >> 30)) * 0xBF58476D1CE4E5B9
	z = (z ~ (z >> 27)) * 0x94D049BB133111EB
	z ~= z >> 31
	return int((z >> 11) % u64(n))
}

Deck :: struct {
	cards: [52]Card,
	left:  int,
}

shuffle :: proc(d: ^Deck, r: ^Rng) {
	for &c, i in d.cards {c = i}
	for i := 51; i > 0; i -= 1 {
		j := next(r, i + 1)
		d.cards[i], d.cards[j] = d.cards[j], d.cards[i]
	}
	d.left = 52
}

deal :: proc(d: ^Deck) -> Card {
	assert(d.left > 0)
	d.left -= 1
	return d.cards[d.left]
}

// The worth of one to five cards: a bigger number beats a smaller one, equal numbers tie. Straights and
// flushes count only with all five.
score :: proc(h: []Card) -> int {
	count: [13]u8
	suits: [4]u8
	bits: u32
	for c in h {
		count[rank(c)] += 1
		suits[suit(c)] += 1
		bits |= 1 << u32(rank(c))
	}
	kind := Kind.High
	key := 0
	used := 0
	most, second := 0, 0
	for n := 4; n >= 1; n -= 1 {
		for r := 12; r >= 0; r -= 1 {
			if int(count[r]) != n {continue}
			key = key * 16 + r + 1
			used += 1
			if most == 0 {most = n} else if second == 0 {second = n}
		}
	}
	for _ in used ..< 5 {key *= 16}
	switch {
	case most == 4:
		kind = .Four
	case most == 3 && second == 2:
		kind = .Full_House
	case most == 3:
		kind = .Three
	case most == 2 && second == 2:
		kind = .Two_Pair
	case most == 2:
		kind = .Pair
	}
	if len(h) == 5 && used == 5 {
		flush := suits[suit(h[0])] == 5
		low := u32(0)
		for low < 9 && bits & (1 << low) == 0 {low += 1}
		straight := bits == 0b11111 << low
		if bits == 1 << 12 | 0b1111 { // ace, two, three, four, five
			straight = true
			key = 4 * 16 * 16 * 16 * 16
		}
		kind = straight && flush ? .Straight_Flush : flush ? .Flush : straight ? .Straight : .High
	}
	return int(kind) << 20 | key
}

kind_of :: proc(score: int) -> Kind {return Kind(score >> 20)}

plural :: proc(r: int) -> string {return r == 4 ? "SIXES" : fmt.tprintf("%sS", NAMES[r])}

// What a score is called. Uses the temp allocator.
describe :: proc(score: int) -> string {
	a := (score >> 16 & 15) - 1
	b := (score >> 12 & 15) - 1
	if a < 0 {return ""}
	switch kind_of(score) {
	case .High:
		return fmt.tprintf("%s HIGH", NAMES[a])
	case .Pair:
		return fmt.tprintf("A PAIR OF %s", plural(a))
	case .Two_Pair:
		return fmt.tprintf("%s AND %s", plural(a), plural(b))
	case .Three:
		return fmt.tprintf("THREE %s", plural(a))
	case .Straight:
		return fmt.tprintf("A STRAIGHT TO THE %s", NAMES[a])
	case .Flush:
		return fmt.tprintf("A FLUSH, %s HIGH", NAMES[a])
	case .Full_House:
		return fmt.tprintf("A FULL HOUSE, %s OVER %s", plural(a), plural(b))
	case .Four:
		return fmt.tprintf("FOUR %s", plural(a))
	case .Straight_Flush:
		return a == 12 ? "A ROYAL FLUSH" : fmt.tprintf("A STRAIGHT FLUSH TO THE %s", NAMES[a])
	}
	return ""
}

// Shares out what everybody put in. A player who ran out of money can win from each other player only as
// much as they put in themself; ties split, an odd dollar going to the first seat.
settle :: proc(put: []int, live: []bool, scores: []int, won: []int) {
	for &w in won {w = 0}
	done := 0
	for {
		level := max(int)
		for p, i in put {if p > done && live[i] {level = min(level, p)}}
		if level == max(int) {break}
		// money above the last live player's level goes with that level
		more := false
		for p, i in put {if p > level && live[i] {more = true}}
		pot := 0
		for p in put {pot += (more ? min(p, level) : p) - min(p, done)}
		best, n := -1, 0
		for i in 0 ..< len(put) {
			if !live[i] || put[i] < level {continue}
			if scores[i] > best {best, n = scores[i], 1} else if scores[i] == best {n += 1}
		}
		odd := pot % n
		for i in 0 ..< len(put) {
			if !live[i] || put[i] < level || scores[i] != best {continue}
			won[i] += pot / n
			if odd > 0 {won[i] += 1; odd -= 1}
		}
		if !more {break}
		done = level
	}
}
