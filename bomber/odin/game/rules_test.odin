#+build !js
package game

import "core:fmt"
import "core:testing"

@(test)
canyons :: proc(t: ^testing.T) {
	for c in 0 ..< 4 {
		g: Game
		start(&g, c, 3)
		fmt.println("canyon", c + 1, "blocks", g.total)
		for r in TOP ..< ROWS {
			line: [COLS]u8
			for x in 0 ..< COLS {
				line[x] = g.rock[r][x] ? '#' : '.'
				k := (x - 1) / 3
				if r < TOP + DEPTH && k >= 1 && k <= STACKS && x >= 1 && (x - 1) % 3 < 2 && g.debris[r - TOP][k] {line[x] = g.rock[r][x] ? '!' : 'o'}
			}
			fmt.println(string(line[:]))
		}
		testing.expect_value(t, left_over(&g), g.total)
		testing.expect(t, !settle(&g))
	}
}

// Plays out a drop at the n-th step of this run and says what it breaks.
try :: proc(g: Game, n: int) -> int {
	c := g
	for _ in 0 ..< n {if advance(&c) != .None {return -1}}
	if !drop(&c) {return -1}
	for !c.ended {advance(&c)}
	return c.run
}

best :: proc(g: Game) -> (at, n: int) {
	for i in 0 ..< 130 {
		v := try(g, i)
		if v > n {at, n = i, v}
	}
	return
}

@(test)
a_perfect_bombardier_clears_canyons :: proc(t: ^testing.T) {
	for c in 0 ..< 4 {
		runs, stuck, worst_left := 0, 0, 0
		for seed in 1 ..= 20 {
			g: Game
			start(&g, c, u64(seed) * 7919)
			dry := 0
			for left_over(&g) > 0 && dry < 60 {
				at, n := best(g)
				if n == 0 {new_run(&g); dry += 1; continue}
				dry = 0
				for _ in 0 ..< at {advance(&g)}
				drop(&g)
				for !g.ended {advance(&g)}
				testing.expect_value(t, g.run, n)
				for settle(&g) {}
				runs += 1
				if left_over(&g) > 0 {after(&g)}
			}
			if left_over(&g) > 0 {stuck += 1; worst_left = max(worst_left, left_over(&g))}
		}
		fmt.printfln("canyon %d: %.1f runs on average, stuck %d of 20, at worst %d left", c + 1, f32(runs) / 20, stuck, worst_left)
	}
}

@(test)
three_misses_end_it :: proc(t: ^testing.T) {
	g: Game
	start(&g, 0, 11)
	misses := 0
	for !g.over {
		if advance(&g) == .Miss {
			misses += 1
			testing.expect(t, !after(&g))
		}
	}
	testing.expect_value(t, misses, 3)
	testing.expect(t, !drop(&g))
}

@(test)
one_bomb_a_run :: proc(t: ^testing.T) {
	g: Game
	start(&g, 1, 5)
	testing.expect(t, drop(&g))
	testing.expect(t, !drop(&g))
}
