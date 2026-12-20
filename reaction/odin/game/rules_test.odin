#+build !js
package reaction

import "core:testing"

@(test)
waits_are_the_listings :: proc(t: ^testing.T) {
	r: Rng
	seed(&r, 9)
	lo, hi: f64 = 1e9, 0
	for _ in 0 ..< 5000 {
		w := wait_ms(&r)
		lo = min(lo, w)
		hi = max(hi, w)
	}
	testing.expect(t, lo >= WAIT_MIN * LOOP_MS - 0.01)
	testing.expect(t, hi <= WAIT_MAX * LOOP_MS + 0.01)
	testing.expect(t, hi - lo > 2000)
}

@(test)
times_print_as_the_listing :: proc(t: ^testing.T) {
	buf: [8]u8
	testing.expect_value(t, format(hundredths(turns_for(250)), buf[:]), " 0.25")
	testing.expect_value(t, format(hundredths(TIMEOUT), buf[:]), "53.65")
	testing.expect_value(t, turns_for(1e9), TIMEOUT)
	testing.expect(t, timed_out(TIMEOUT * LOOP_MS))
}

@(test)
history_keeps_best_and_average :: proc(t: ^testing.T) {
	h: History
	for v in ([]int{30, 20, 40, 25, 35, 50}) {record(&h, v)}
	testing.expect_value(t, h.best, 20)
	testing.expect_value(t, h.count, 5)
	testing.expect_value(t, average(&h), 34) // 50 35 25 40 20
}

@(test)
race_keys :: proc(t: ^testing.T) {
	testing.expect_value(t, race_side('Z'), 0)
	testing.expect_value(t, race_side('/'), 1)
	testing.expect_value(t, race_side('A'), -1)
}
