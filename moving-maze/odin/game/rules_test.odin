#+build !js
package game

import "core:fmt"
import "core:testing"

@(test)
pieces_are_sixteen_wide :: proc(t: ^testing.T) {
	for k in 1 ..= 9 {
		p := piece(k)
		for c in p {testing.expect(t, c >= 128 && c <= 191)}
	}
	p := piece(9)
	testing.expect(t, p[0] == 191 && p[15] == 191)
}

@(test)
rows_slide_by_turns_and_wrap :: proc(t: ^testing.T) {
	m: Maze
	start(&m, 2, 99)
	was := m.rows
	slide(&m)
	for i in 0 ..< COLS {
		testing.expect_value(t, m.rows[0][0][(i + 1) % COLS], was[0][0][i])
		testing.expect_value(t, m.rows[1][1][i], was[1][1][(i + 1) % COLS])
	}
	for _ in 0 ..< COLS - 1 {slide(&m)}
	testing.expect(t, m.rows == was)
}

@(test)
a_bump_starts_the_band_again :: proc(t: ^testing.T) {
	m: Maze
	start(&m, 3, 4)
	bumps := 0
	for _ in 0 ..< 400 {
		if advance(&m, .Down) == .Bump {
			bumps += 1
			testing.expect_value(t, m.oopses, bumps)
			begin_band(&m)
			testing.expect_value(t, m.y, STARTS[m.band])
			testing.expect(t, m.rows == m.first)
		}
	}
	testing.expect(t, bumps > 5)
	testing.expect(t, points(&m, 10) == (34000 - 100 - 5 * bumps) * 3)
}

// A search over position and time within a band: is there always a way through?
way :: proc(m: Maze) -> (ticks: int, ok: bool) {
	SPAN :: 256 // the rows are back where they began after 64 slides
	key :: proc(m: ^Maze) -> int {return (m.y * W + m.x) * SPAN + m.tick % SPAN}
	goal := m.band < BANDS - 1 ? STARTS[m.band + 1] - 1 : LAST_Y + 1
	grids := new([64][BANDS][4][COLS]u8)
	defer free(grids)
	{
		g := m
		for i in 0 ..< 64 {
			grids[i] = g.rows
			slide(&g)
		}
	}
	seen := make([]bool, H * W * SPAN)
	defer delete(seen)
	Node :: struct {
		x, y, t: int,
	}
	q: [dynamic]Node
	defer delete(q)
	append(&q, Node{m.x, m.y, 0})
	for i := 0; i < len(q); i += 1 {
		n := q[i]
		for d in Dir {
			s := m
			s.x = n.x
			s.y = n.y
			s.tick = n.t
			s.rows = grids[(n.t / 4) % 64]
			e := advance(&s, d)
			if e == .Bump {continue}
			if e == .Out || s.y >= goal {return s.tick, true}
			k := key(&s)
			if seen[k] {continue}
			seen[k] = true
			append(&q, Node{s.x, s.y, s.tick})
		}
	}
	return 0, false
}

@(test)
there_is_always_a_way_through :: proc(t: ^testing.T) {
	for level in 1 ..= 3 {
		total, worst := 0, 0
		N :: 6
		for seed in 1 ..= N {
			m: Maze
			start(&m, level, u64(seed) * 6700417)
			sum := 0
			for b in 0 ..< BANDS {
				m.band = b
				begin_band(&m)
				n, ok := way(m)
				testing.expectf(t, ok, "level %d seed %d band %d", level, seed, b)
				sum += n
			}
			total += sum
			worst = max(worst, sum)
		}
		fmt.printfln("level %d: quickest way %.1f s on average, %.1f at worst", level, f32(total) / N / 12, f32(worst) / 12)
	}
}
