#+build !js
package game

import "core:testing"

@(test)
lines_as_printed :: proc(t: ^testing.T) {
	for sd in 1 ..= 10 {
		y := f32(3 * sd - 2)
		testing.expect_value(t, aim(1, y), f32(49 - 3 * sd))
		testing.expect_value(t, aim(2, y), f32(119 - 6 * sd))
		testing.expect_value(t, aim(3, y), 64)
		testing.expect_value(t, aim(4, y), f32(6 * sd + 8))
		testing.expect_value(t, aim(5, y), f32(3 * sd + 78))
	}
}

@(test)
every_duck_can_be_hit :: proc(t: ^testing.T) {
	for ground in Ground {
		for gun in 1 ..= 5 {
			for row in 1 ..= ROWS {
				for speed in SPEEDS {
					h := Hunt{ground = ground, gun = gun, row = row, speed = speed, q = entry(ground)}
					window := 0
					for !fly(&h, 1.0 / 60) {
						ahead := h
						if fly(&ahead, travel(&ahead)) {continue}
						if struck(&ahead) {window += 1}
					}
					testing.expectf(t, window >= 6, "%v gun %d row %d speed %v: %d frames", ground, gun, row, speed, window)
				}
			}
		}
	}
}

@(test)
twenty_five_shots :: proc(t: ^testing.T) {
	h: Hunt
	start(&h, .Pond, 9)
	for _ in 0 ..< SHOTS {testing.expect(t, fire(&h))}
	testing.expect(t, !fire(&h) && out_of_shots(&h))
}
