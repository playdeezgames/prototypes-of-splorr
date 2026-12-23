#+build !js
package game

import "core:fmt"
import "core:testing"

Hand :: enum {
	Auto, // the autopilot
	Listener, // does what FIDO and GUIDO say
	Pilot, // the same, but holds the nose up in the flare until the speed is off, then sinks at a tenth of the height
	Idle, // hands off
}

land :: proc(f: ^Flight, hand: Hand) -> (steps: int) {
	for f.ending == .None && steps < 2000 {
		if hand == .Listener || hand == .Pilot {
			if hand == .Pilot && flaring(f) {nose(f, f.vi > 215 || f.hd < -0.1 * f.h)} else if f.fido != 0 {nose(f, f.fido > 0)}
			switch f.guido {
			case -1:
				bank(f, -15)
			case 1:
				bank(f, 15)
			case 2:
				f.r = 0
			}
		}
		turn(f)
		steps += 1
	}
	return
}

@(test)
the_autopilot_and_the_advice :: proc(t: ^testing.T) {
	N :: 400
	rate: [Hand][Start]int
	for hand in Hand {
		for at in Start {
			why: [Wreck]int
			steps, mins, bail, points := 0, f32(0), 0, 0
			for seed in 1 ..= N {
				f: Flight
				start(&f, hand == .Auto ? .Chimp : .Rookie, at, u64(seed) * 6700417)
				steps += land(&f, hand)
				mins += f.time / 60
				points += score(&f)
				if f.ending == .Bail_Out {bail += 1; continue}
				w := wrecks(&f)
				if w == {} {rate[hand][at] += 1}
				for k in w {why[k] += 1}
			}
			fmt.printfln("%v %v: %d of %d safe, %d steps, %.1f minutes, %d points; bailed %d, %v", hand, at, rate[hand][at], N, steps / N, mins / N, points / N, bail, why)
		}
	}
	for at in Start {
		testing.expect(t, rate[.Auto][at] > N * 3 / 4)
		testing.expect(t, rate[.Listener][at] > N * 3 / 4)
		testing.expect(t, rate[.Idle][at] < N / 20)
	}
}

@(test)
faults_and_the_autopilot :: proc(t: ^testing.T) {
	f: Flight
	start(&f, .Astropilot, .Reentry, 11)
	testing.expect(t, switch_auto(&f) && f.auto && f.autos == 1)
	seen: bit_set[Fault]
	for _ in 0 ..< 90 {
		turn(&f)
		seen += {f.fault}
	}
	testing.expect(t, card(seen) > 1)
	testing.expect(t, switch_auto(&f) && !f.auto && f.skill == .Astropilot && f.autos == 1)
	start(&f, .Ace, .Landing, 11)
	testing.expect(t, !switch_auto(&f) && !heard(&f))
	start(&f, .Chimp, .Landing, 11)
	testing.expect(t, f.auto && !switch_auto(&f))
}

// Straight and level over the runway at height: the listing stopped here with an error.
@(test)
flying_over_the_runway :: proc(t: ^testing.T) {
	f: Flight
	start(&f, .Rookie, .Landing, 3)
	f.br, f.r, f.dr = 0, 0, 1
	f.h = 30000
	over := false
	for _ in 0 ..< 12 {
		f.a = 8
		turn(&f)
		over = over || over_runway(&f)
		testing.expect(t, f.dr >= 0 && f.dr < 50 && abs(f.br) < 4)
	}
	testing.expect(t, over && abs(bearing(&f)) > 90) // and it is behind
}
