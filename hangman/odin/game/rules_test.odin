#+build !js
package hangman

import "core:testing"

@(test)
punctuation_shows_and_letters_hide :: proc(t: ^testing.T) {
	g: Game
	testing.expect(t, start(&g, "let's go!  "))
	buf: [MAX_LEN]u8
	testing.expect_value(t, masked(&g, buf[:]), "---'- --!")
	testing.expect_value(t, guess(&g, 'e'), Verdict.Hit)
	testing.expect_value(t, masked(&g, buf[:]), "-E-'- --!")
	testing.expect_value(t, guess(&g, 'E'), Verdict.Repeat)
	testing.expect_value(t, g.hits, 1)
	testing.expect(t, !start(&g, "1979"))
}

@(test)
seven_misses_hang :: proc(t: ^testing.T) {
	g: Game
	start(&g, "ZUCCHINI")
	for c in "ABDEFGJ" {
		testing.expect_value(t, guess(&g, u8(c)), Verdict.Miss)
	}
	testing.expect_value(t, g.state, State.Hung)
	testing.expect_value(t, guess(&g, 'Z'), Verdict.Ignored)
}

@(test)
solving_and_the_clock :: proc(t: ^testing.T) {
	g: Game
	start(&g, "SEE SPOT RUN")
	for c in "SEPOTRUN" {guess(&g, u8(c))}
	testing.expect_value(t, g.state, State.Won)
	start(&g, "GOLF")
	tick(&g, 119.5)
	testing.expect_value(t, g.state, State.Playing)
	tick(&g, 1)
	testing.expect_value(t, g.state, State.Out_Of_Time)
}

@(test)
the_deck_deals_every_phrase_once :: proc(t: ^testing.T) {
	d: Deck
	deck_init(&d, 7)
	seen: map[string]bool
	defer delete(seen)
	for _ in 0 ..< phrase_count() {
		p := draw_phrase(&d)
		testing.expect(t, !seen[p])
		seen[p] = true
		testing.expect(t, len(p) <= MAX_LEN)
	}
	testing.expect_value(t, d.left, 0)
	draw_phrase(&d)
	testing.expect_value(t, d.left, phrase_count() - 1)
}
