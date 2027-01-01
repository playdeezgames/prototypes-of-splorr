#+build !js
package word_wars

import "core:log"
import "core:testing"

@(test)
list :: proc(t: ^testing.T) {
	at, n := 0, 0
	last := ""
	for w in next_word(&at) {
		n += 1
		testing.expect(t, w > last && len(w) >= 3 && len(w) <= LONGEST)
		if n % 37 == 0 {testing.expectf(t, known(w), "%s", w)}
		last = w
	}
	testing.expect(t, n > 60000)
	for w in ([?]string{"zebra", "AARDVARK", "Quilt", "zoom", "colour"}) {testing.expectf(t, known(w), "%s", w)}
	for w in ([?]string{"zzz", "aaa", "quilty", "ab", "xylophon", "zebr", "zebraa"}) {testing.expectf(t, !known(w), "%s", w)}
}

set :: proc(g: ^Game, s: string) {
	g.n = len(s)
	for i in 0 ..< len(s) {g.roll[i] = s[i]}
}

@(test)
scoring :: proc(t: ^testing.T) {
	g: Game
	start(&g, 3, 2)
	set(&g, "STRAINEDCOMPL")
	try :: proc(t: ^testing.T, g: ^Game, w: string, want: Verdict, pays: int, loc := #caller_location) {
		v, p, _ := enter(g, w)
		testing.expectf(t, v == want && p == pays, "%s: %v %d", w, v, p, loc = loc)
	}
	try(t, &g, "AT", .Short, 0)
	try(t, &g, "cat", .Good, 30)
	try(t, &g, "CAT", .Had, 0)
	try(t, &g, "RAIN", .Good, 45)
	try(t, &g, "ROAD", .Good, 50)
	try(t, &g, "ZOO", .No_Such_Letter, 0)
	try(t, &g, "TREE", .Too_Many, 0)
	c := g.clock
	try(t, &g, "ROIN", .Unknown, 0)
	testing.expect(t, g.clock == c - WRONG)
	for w in ([?]string{"RAT", "SAT", "TAR", "TIN"}) {try(t, &g, w, .Good, 30)}
	try(t, &g, "TEN", .Full, 0)
	try(t, &g, "STRAINED", .Good, 160)
	try(t, &g, "COMPLAINTS", .Good, 260)
	testing.expect(t, g.seat[0].score == 30 * 5 + 95 + 160 + 260)
	// past 1,750 the next bonus doubles, and a minute is added, once
	g.seat[0].score = 1740
	c = g.clock
	_, _, d := enter(&g, "TRAIN")
	testing.expect(t, d && g.clock == c + EXTRA)
	try(t, &g, "PLAIN", .Good, 50 + 2 * 2 * 10)
	// the second player gets the same letters and a clean sheet
	testing.expect(t, !pass(&g) && g.turn == 1 && g.clock == SECONDS)
	try(t, &g, "TEN", .Good, 30)
	testing.expect(t, pass(&g))
	o := ranks(&g, false)
	testing.expect(t, o[0] == 0 && o[1] == 1)
	miss: [6]string
	n := missed(&g, 0, miss[:])
	testing.expect(t, n == 6 && len(miss[0]) >= len(miss[5]))
	for w in miss {testing.expect(t, known(w) && !has(&g.seat[0], w))}
}

@(test)
rolls :: proc(t: ^testing.T) {
	least, sum, N := 1 << 30, 0, 60
	for s in 1 ..= N {
		g: Game
		start(&g, u64(s * 104729), 1)
		for {
			have := possible(&g)
			all := 0
			for h, l in have {all += h; if l < 5 {testing.expect(t, h >= EACH)}}
			least = min(least, all); sum += all
			u, q := 0, 0
			for c in g.roll[:g.n] {u += int(c == 'U'); q += int(c == 'Q')}
			testing.expect(t, q == 0 || u > 0)
			g.seat[0].score = 100
			if !advance(&g) {break}
		}
		testing.expect(t, g.round == ROUNDS && g.n == MANY && g.seat[0].total + g.seat[0].score == 500)
	}
	log.info("fewest words in a roll", least, "on average", sum / N / ROUNDS)
}
