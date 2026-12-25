#+build !js
package protour_80

import "core:math"
import "core:math/linalg"
import "core:testing"
import "core:log"

@(test)
holes_are_sound :: proc(t: ^testing.T) {
	g: Game
	seen: [6]int
	start(&g, 1, .Meter, 7)
	for _ in 0 ..< 4000 {
		h := make_hole(&g)
		seen[h.par] += 1
		testing.expect(t, inside(&h, h.path[0]) && inside(&h, h.pin))
		testing.expect(t, inside(&h, h.green + h.round) && inside(&h, h.green - h.round))
		testing.expect(t, abs(linalg.distance(h.path[0], h.green) - f32(h.yards)) < 26)
		testing.expect(t, lie_at(&h, h.pin) == .Green)
		if h.par > 3 {testing.expect(t, lie_at(&h, h.path[1]) != .Rough)}
	}
	testing.expect(t, seen[4] > seen[3] * 3 && seen[4] > seen[5] * 3 && seen[3] > 400 && seen[5] > 400)
}

@(test)
directions_are_the_listings :: proc(t: ^testing.T) {
	testing.expect_value(t, direction(0), 20)
	testing.expect_value(t, math.round(direction(math.PI / 2)), 30)
	testing.expect_value(t, math.round(direction(-math.PI / 2)), 10)
	testing.expect_value(t, math.round(direction(math.PI)), 40)
	testing.expect_value(t, math.round(direction(-math.PI / 4)), 15)
}

land_now :: proc(g: ^Game) {for g.phase == .Flight {step(g, 0.05)}}

@(test)
off_the_ground_is_stroke_and_distance :: proc(t: ^testing.T) {
	g: Game
	start(&g, 1, .Meter, 11)
	g.aim = math.PI
	tee := g.ball
	strike(&g, 1, 0)
	land_now(&g)
	testing.expect_value(t, g.strokes, 2)
	testing.expect_value(t, g.ball, tee)
	testing.expect(t, .Out in g.events && g.phase == .Shot && g.lie == .Tee)
	for _ in 0 ..< 10 {
		if g.phase != .Shot {break}
		g.aim = math.PI
		strike(&g, 1, 0)
		land_now(&g)
	}
	testing.expect_value(t, g.phase, Phase.Card)
	testing.expect_value(t, g.card[0][0], PICK_UP)
}

@(test)
the_meter_takes_three_presses :: proc(t: ^testing.T) {
	g: Game
	start(&g, 1, .Meter, 5)
	press(&g)
	step(&g, 0.5)
	testing.expect(t, g.meter.stage == .Power && g.meter.pos > 0.3)
	for _ in 0 ..< 200 {step(&g, 0.02)}
	testing.expect(t, g.meter.stage == .Idle && g.strokes == 0, "a swing that is let go costs nothing")
	press(&g)
	for g.meter.pos < 0.8 {step(&g, 0.01)}
	press(&g)
	testing.expect(t, abs(g.meter.power - 0.8) < 0.02)
	for g.meter.pos > 0 {step(&g, 0.005)}
	aim := g.aim
	press(&g)
	testing.expect_value(t, g.strokes, 1)
	d := g.to - g.from
	testing.expect(t, abs(math.atan2(d.y, d.x) - aim) < 0.03)
	testing.expect(t, abs(g.last - 0.8 * CARRY[g.club]) < 9)
	// never meeting the ball pulls it to the left
	land_now(&g)
	if g.phase == .Shot {
		n := g.strokes
		press(&g)
		step(&g, 0.4)
		press(&g)
		for _ in 0 ..< 100 {if g.phase == .Shot {step(&g, 0.02)}}
		testing.expect(t, g.strokes > n)
	}
}

@(test)
slopes_change_a_putt :: proc(t: ^testing.T) {
	run :: proc(tilt: f32, feet: int) -> f32 {
		g: Game
		start(&g, 1, .Meter, 3)
		for i in 0 ..= GREEN_FT {g.rise[i] = f32(i) * tilt}
		g.h.cup = 100
		g.at = 20
		g.phase = .Putt
		set_putt(&g, feet)
		stroke_putt(&g)
		for g.phase == .Rolling {step(&g, 0.02)}
		return g.at - 20
	}
	flat, up, down := run(0, 40), run(0.2, 40), run(-0.2, 40)
	testing.expect(t, abs(flat - 40) < 1.5)
	testing.expect(t, up < 31 && down > 60)
}

suggest :: proc(g: ^Game, want: f32) -> int {
	if want <= CARRY[WEDGE] {return WEDGE}
	first := g.lie == .Tee || g.lie == .Fairway ? 0 : 4
	best := first
	for c in first ..< WEDGE {
		if abs(CARRY[c] - want) < abs(CARRY[best] - want) {best = c}
	}
	return best
}

// A player who aims well enough, but reads the slopes of the green poorly.
bot :: proc(g: ^Game, skill: f32) {
	for g.phase != .Over {
		#partial switch g.phase {
		case .Shot:
			want := g.h.pin
			if g.lie == .Tee && g.h.par > 3 {
				// down the fairway, as far as the bend or a little past it
				best: f32 = 1e9
				for c in 0 ..< WEDGE {for k in -20 ..= 20 {
					a := f32(k) * 0.02
					p := g.ball + V{math.cos(a), math.sin(a)} * CARRY[c]
					if lie_at(&g.h, p) == .Fairway && linalg.distance(p, g.h.pin) < best {
						best = linalg.distance(p, g.h.pin)
						want = p
					}
				}}
			}
			aim_at(g, want)
			d := linalg.distance(want, g.ball) / from_lie(8, g.lie)
			pick(g, suggest(g, d))
			if g.mode == .Printed {
				press(g)
			} else {
				if CARRY[g.club] < d && g.club > 0 && g.club != 4 {pick(g, g.club - 1)}
				strike(g, clamp(d / CARRY[g.club] + between(g, -skill, skill), 0.1, 1.05), between(g, -skill, skill))
			}
		case .Putt:
			need := to_cup(g) + SLOPE * (height(g, f32(g.h.cup)) - height(g, g.at)) * between(g, 0.3, 1.7) + 1
			set_putt(g, int(need * between(g, 0.88, 1.12)))
			stroke_putt(g)
		case .Card:
			go_on(g)
		case:
			step(g, 0.05)
		}
	}
}

@(test)
rounds_are_played_out :: proc(t: ^testing.T) {
	for mode in Mode {
		sum, par, putts_ok := 0, 0, true
		for s in 1 ..= 150 {
			g: Game
			start(&g, 2, mode, u64(s) * 7919)
			bot(&g, 0.05)
			for w in 0 ..< 2 {
				for c in g.card[w] {if c < 1 || c > PICK_UP {putts_ok = false}}
				sum += total(&g, w)
				testing.expect_value(t, over(&g, w), total(&g, w) - pars_of(&g))
			}
			par += pars_of(&g) * 2
		}
		testing.expect(t, putts_ok)
		avg := f32(sum - par) / 300
		log.infof("%v: %.1f over par for nine", mode, avg)
		testing.expect(t, avg > -8 && avg < 10)
	}
}

pars_of :: proc(g: ^Game) -> (n: int) {for p in g.pars {n += p}; return}

@(test)
order_of_play :: proc(t: ^testing.T) {
	g: Game
	start(&g, 3, .Meter, 99)
	g.card[0][0], g.card[1][0], g.card[2][0] = 5, 3, 4
	g.phase = .Card
	go_on(&g)
	testing.expect_value(t, g.order[0], 1)
	testing.expect_value(t, g.order[1], 2)
	testing.expect_value(t, g.order[2], 0)
	// on the green the longest putt goes first
	for d in ([3]f32{3, 12, 7}) {
		g.ball = g.h.pin - {d, 0}
		g.strokes = 2
		done_tee(&g, false)
	}
	testing.expect_value(t, g.phase, Phase.Putt)
	testing.expect_value(t, g.order[0], 2)
	testing.expect_value(t, g.order[1], 0)
	testing.expect_value(t, g.order[2], 1)
	testing.expect(t, abs(to_cup(&g) - 36) < 0.1)
}
