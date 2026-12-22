#+build !js
package game

import "core:testing"

one :: proc(pts: ..Point) -> Grid {
	g: Grid
	for p in pts {g[p.x][p.y] = true}
	return g
}

go :: proc(g: Grid, port: int) -> Ray {
	b := g
	r, _ := trace(&b, port)
	return r
}

@(test)
the_lessons :: proc(t: ^testing.T) {
	testing.expect_value(t, go({}, 4), Ray{.Out, 21}) // nothing in the way
	testing.expect_value(t, go(one({5, 4}), 4), Ray{.Hit, 0})
	testing.expect_value(t, go(one({5, 5}), 4), Ray{.Out, 29}) // ball below: bent up at column 4
	testing.expect_value(t, go(one({5, 3}), 4), Ray{.Out, 12}) // ball above: bent down
	testing.expect_value(t, go(one({5, 3}, {5, 5}), 4), Ray{.Reflected, 0}) // one each side
	testing.expect_value(t, go(one({1, 5}), 4), Ray{.Reflected, 0}) // beside the door
	testing.expect_value(t, go(one({1, 4}, {1, 5}), 4), Ray{.Hit, 0}) // unless one is dead ahead
}

@(test)
rays_run_both_ways :: proc(t: ^testing.T) {
	for seed in 1 ..= 3000 {
		b: Box
		start(&b, 3 + seed % 3, u64(seed) * 7919)
		testing.expect_value(t, count(&b.balls), 3 + seed % 3)
		for p in 1 ..= PORTS {
			r, _ := trace(&b.balls, p)
			testing.expect(t, r.outcome != .None)
			if r.outcome == .Out {
				back, _ := trace(&b.balls, r.exit)
				testing.expect_value(t, back, Ray{.Out, p})
			}
		}
	}
}

@(test)
scoring_and_marks :: proc(t: ^testing.T) {
	b: Box
	start(&b, 3, 5)
	b.balls = one({2, 2}, {5, 5}, {7, 3})
	testing.expect_value(t, send(&b, 2).outcome, Outcome.Hit)
	testing.expect_value(t, b.score, 1)
	testing.expect_value(t, send(&b, 1), Ray{.Out, 32}) // bent away by the first ball
	s := b.score
	testing.expect_value(t, send(&b, 2), Ray{}) // used
	testing.expect_value(t, b.score, s)
	testing.expect(t, !finish(&b))
	testing.expect(t, mark(&b, 2, 2) && mark(&b, 5, 5) && mark(&b, 8, 8))
	testing.expect(t, !mark(&b, 1, 1)) // no more marks than balls
	testing.expect(t, finish(&b))
	testing.expect_value(t, b.missed, 1)
	testing.expect_value(t, b.score, s + 5)
}

@(test)
the_right_answer_fits :: proc(t: ^testing.T) {
	for seed in 1 ..= 200 {
		b: Box
		start(&b, 4, u64(seed) * 104729)
		for p in 1 ..= PORTS {send(&b, p)}
		b.marks = b.balls
		testing.expect(t, fits(&b))
		testing.expect(t, finish(&b))
		testing.expect_value(t, b.missed, 0)
		testing.expect(t, b.score <= PORTS)
	}
}
