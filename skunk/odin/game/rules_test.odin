#+build !js
package skunk

import "core:log"
import "core:testing"

game :: proc(t: ^testing.T, seat: [4]Seat, goal: int, seed: u64) -> (g: Game, turns: int) {
	start(&g, seat, goal, seed)
	for n := 0; !g.over; n += 1 {
		if !testing.expect(t, n < 100000) {return}
		if again(&g) {if r := roll(&g); r != .Good {turns += 1; next(&g)}} else {turns += 1; testing.expect(t, stop(&g))}
	}
	return
}

@(test)
games :: proc(t: ^testing.T) {
	for goal in ([?]int{50, 100, 200}) {
		won: [4]int
		turns := 0
		for s in 1 ..= 4000 {
			seat := s % 2 == 0 ? [4]Seat{.Apple, .Nobody, .Careful, .Nobody} : [4]Seat{.Careful, .Nobody, .Apple, .Nobody}
			g, n := game(t, seat, goal, u64(s * 7919))
			turns += n
			testing.expect(t, g.score[g.winner] >= goal)
			for x in g.score {testing.expect(t, x <= g.score[g.winner])}
			won[int(g.seat[g.winner])] += 1
		}
		testing.expect(t, won[int(Seat.Careful)] > won[int(Seat.Apple)])
		log.info("to", goal, "the Apple won", won[int(Seat.Apple)], "the careful one", won[int(Seat.Careful)], "turns", turns / 4000)
	}
}

@(test)
skunks :: proc(t: ^testing.T) {
	g: Game
	start(&g, {.Player, .Player, .Nobody, .Nobody}, 50, 5)
	seen: [Roll]int
	for _ in 0 ..< 36000 {
		g.turn, g.score[0], g.pot, g.over = 0, 30, 9, false
		r := roll(&g)
		seen[r] += 1
		#partial switch r {
		case .Good:
			testing.expect(t, g.pot >= 9 + 4 && g.score[0] == 30)
		case .Skunk:
			testing.expect(t, g.pot == 0 && g.score[0] == 30 && g.lost == 9)
		case .Double:
			testing.expect(t, g.pot == 0 && g.score[0] == 0 && g.lost == 39)
		}
	}
	testing.expect(t, abs(seen[.Double] - 1000) < 150 && abs(seen[.Skunk] - 10000) < 500)
	// everyone gets a last turn
	start(&g, {.Player, .Player, .Player, .Nobody}, 50, 5)
	g.pot = 55; stop(&g)
	testing.expect(t, !g.over && g.turn == 1 && mark(&g) == 55)
	g.pot = 60; stop(&g)
	testing.expect(t, !g.over && mark(&g) == 60)
	g.pot = 5; stop(&g)
	testing.expect(t, g.over && g.winner == 1)
}
