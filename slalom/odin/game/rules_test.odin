#+build !js
package slalom

import "core:container/priority_queue"
import "core:fmt"
import "core:testing"

@(test)
the_courses_are_as_printed :: proc(t: ^testing.T) {
	for c in Course {
		r: Run
		start(&r, c, 1)
		n := 0
		for x in r.x {if x != 0 {n += 1}}
		testing.expect_value(t, n, GATES_N[c] * 2)
		last := 0
		for i in 0 ..< GATES_N[c] {
			g := COURSES[c][i]
			testing.expect(t, g.a.row > last && g.b.row > g.a.row)
			last = g.b.row
		}
		testing.expect_value(t, last, 152)
	}
}

@(test)
speed_comes_from_pointing_downhill :: proc(t: ^testing.T) {
	r: Run
	start(&r, .Downhill, 1)
	testing.expect_value(t, speed(&r), 6)
	advance(&r)
	testing.expect_value(t, r.b, 378)
	testing.expect_value(t, r.t, 440)
	testing.expect_value(t, r.k, 1)
	r.b = 50
	turn(&r, 3)
	advance(&r) // hard right: slower, across, and off the row only when skidding
	testing.expect_value(t, r.heading, 7)
	testing.expect_value(t, r.b, 110)
	testing.expect_value(t, r.k, 1)
	testing.expect_value(t, r.a, 70)
	turn(&r, 5)
	testing.expect_value(t, r.aim, 7)
}

@(test)
poles_and_trees :: proc(t: ^testing.T) {
	r: Run
	start(&r, .Slalom, 7)
	r.k = 5
	r.a = 112 // over the first pole, column 56 on row 8
	advance(&r)
	testing.expect_value(t, r.phase, Phase.Crashed)
	testing.expect_value(t, r.hit, Thing.Pole)
	start(&r, .Slalom, 7)
	turn(&r, -3)
	for _ in 0 ..< 40 {advance(&r)}
	testing.expect_value(t, r.phase, Phase.Crashed)
	testing.expect_value(t, r.hit, Thing.Tree)
}

@(test)
a_missed_gate_costs_ten_seconds :: proc(t: ^testing.T) {
	r: Run
	start(&r, .Slalom, 7)
	for r.k < 9 && r.phase == .Skiing {advance(&r)} // straight down column 32, left of the gate
	testing.expect_value(t, r.phase, Phase.Skiing)
	testing.expect_value(t, r.missed, 1)
	testing.expect_value(t, total(&r), r.t + 2000)
}

// A quick clean run of each course, by searching the headings row by row, downhill first. (With the
// 90s below at 40 it takes 20 seconds and finds 61.3, 61.4 and 55.7 seconds.)
Key :: struct {
	k, a, b, h, gate: i16,
	through:          bool,
}

quick_run :: proc(c: Course) -> (int, bool) {
	r: Run
	start(&r, c, 1)
	q: priority_queue.Priority_Queue(Run)
	priority_queue.init(&q, proc(a, b: Run) -> bool {return a.t - a.k * 90 < b.t - b.k * 90}, priority_queue.default_swap_proc(Run))
	defer priority_queue.destroy(&q)
	seen: map[Key]bool
	defer delete(seen)
	priority_queue.push(&q, r)
	for priority_queue.len(q) > 0 {
		n := priority_queue.pop(&q)
		if n.phase == .Finished {return n.t, true}
		// near speeds count as the same, to keep the search small, so this is close to the best, not exact
		key := Key{i16(n.k), i16(n.a), i16(n.b / 25), i16(n.heading), i16(n.gate), n.through}
		if seen[key] {continue}
		seen[key] = true
		for h in 1 ..= 7 {
			m := n
			m.aim = h
			advance(&m)
			if m.phase == .Crashed || m.missed > 0 {continue}
			priority_queue.push(&q, m)
		}
	}
	return 0, false
}

@(test)
every_course_can_be_skied_clean :: proc(t: ^testing.T) {
	for c in Course {
		best, ok := quick_run(c)
		testing.expect(t, ok)
		testing.expect(t, best < 24000)
		fmt.printfln("%v: a clean run in %.1f s", c, f32(best) / 200)
	}
}

@(test)
ratings_follow_the_listing :: proc(t: ^testing.T) {
	r: Run
	start(&r, .Slalom, 1)
	r.t = 11999
	testing.expect_value(t, rating(&r), Rating.Professional)
	r.t = 17000
	testing.expect_value(t, rating(&r), Rating.A)
	r.missed = 1
	testing.expect_value(t, rating(&r), Rating.C) // 19000 is a B, less one
	r.missed = 9
	testing.expect_value(t, rating(&r), Rating.Amateur)
	r.course = .Downhill
	r.missed = 0
	r.t = 10500
	testing.expect_value(t, rating(&r), Rating.AA)
}

@(test)
skiing_straight_down_does_not_pay :: proc(t: ^testing.T) {
	for c in Course {
		r: Run
		start(&r, c, 3)
		for r.phase == .Skiing {advance(&r)}
		testing.expect(t, r.phase == .Crashed || rating(&r) == .Amateur)
	}
}
