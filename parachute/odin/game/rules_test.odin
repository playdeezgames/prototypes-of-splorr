#+build !js
package game

import "core:fmt"
import "core:testing"

// Jump at x, pull at the row, and see what it is worth. Gives the event.
try :: proc(g: ^Game, x, row: int) -> Event {
	for {
		if g.stage == .Aboard && g.x == x {jump(g)}
		if g.stage == .Falling && g.row == row {pull(g)}
		if g.class == .Canopy && g.stage == .Open {
			want := flag(g) - feet(g) - g.wind[g.row]
			g.steer = want > 1 ? 1 : want < -1 ? -1 : 0
		}
		e := advance(g)
		if e != .None {return e}
	}
}

@(test)
every_flag_can_be_hit :: proc(t: ^testing.T) {
	for class in Class {
		worst := 99
		for seed in 1 ..= 400 {
			base: Game
			start(&base, class, u64(seed) * 7919)
			ways := 0
			for x in FIRST_X ..= LAST_X {
				for row in 1 ..= PULL_BY {
					g := base
					if try(&g, x, row) == .Landed && g.last == 25 {ways += 1}
				}
			}
			worst = min(worst, ways)
			testing.expectf(t, ways > 0, "%v seed %d: flag %d wind %v", class, seed, flag(&base), base.wind)
		}
		fmt.printfln("%v: at least %d ways to the flag", class, worst)
	}
}

@(test)
too_late_ends_it :: proc(t: ^testing.T) {
	g: Game
	start(&g, .Club, 5)
	testing.expect(t, !jump(&g)) // over the edge of the field
	testing.expect_value(t, try(&g, 20, 99), Event.Too_Late)
	testing.expect(t, g.over && g.points == 0)
}

@(test)
ten_jumps_and_scores :: proc(t: ^testing.T) {
	g: Game
	start(&g, .Club, 9)
	for n in 1 ..= JUMPS {
		testing.expect_value(t, g.jump, n)
		testing.expect_value(t, try(&g, 30, 4), Event.Landed)
		testing.expect(t, g.last == 1 || g.last == 10 || g.last == 25)
		if n < JUMPS {new_jump(&g)}
	}
	testing.expect(t, g.over)
	g.target = 20 // the flag at 23
	for c in ([6][2]int{{23, 25}, {22, 25}, {27, 10}, {28, 1}, {18, 10}, {17, 1}}) {
		g.col = c[0] - 2
		testing.expect_value(t, score(&g), c[1])
	}
}
