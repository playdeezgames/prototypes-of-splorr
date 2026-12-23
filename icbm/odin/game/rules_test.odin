#+build !js
package icbm

import "core:fmt"
import "core:math"
import "core:testing"

set_course :: proc(g: ^Game, at: Vec) {
	d := at - g.sam
	e, n := g.east ? d.x : -d.x, g.north ? d.y : -d.y
	b := int(math.round(math.to_degrees(math.atan2(e, n)))) + 360
	c := int(math.round(math.to_degrees(math.atan2(d.z, math.sqrt(e * e + n * n)))))
	steer(g, b % 360 - g.bearing, c - g.climb)
}

Pilot :: enum {
	Asleep, // never touches the first course
	Points_At_It,
	Slow, // points at it, every sixth scan
	Leads, // works out where they will meet from the last two scans
}

watch :: proc(class: Class, how: Pilot, seed: u64) -> (stopped, points, scans: int) {
	g: Game
	start(&g, class, seed)
	old := g.foe
	vel: Vec
	for {
		switch g.state {
		case .Ready, .Flying:
			if how != .Asleep && (how != .Slow || g.scans % 6 == 0) {
				at := g.foe
				if how == .Leads && g.scans > 1 {
					for _ in 0 ..< 8 {
						k := range_of(at - g.sam) / sam_speed(&g)
						at = g.foe + vel * k
					}
				}
				set_course(&g, at)
			}
			if !g.up {launch(&g)}
			old = g.foe
			scan(&g)
			vel = g.foe - old
			scans += 1
		case .Hit, .Dud:
			carry_on(&g)
			vel = {}
		case .Lost, .Done:
			return g.stopped, g.points, scans
		}
	}
}

@(test)
how_watches_go :: proc(t: ^testing.T) {
	for class in Class {
		got: [Pilot]f64
		for how in Pilot {
			st, pt, sc := 0, 0, 0
			for seed in 1 ..= 300 {
				a, b, c := watch(class, how, u64(seed) * 7919)
				st, pt, sc = st + a, pt + b, sc + c
			}
			got[how] = f64(st) / 300
			fmt.printfln("%v, %v: %.1f stopped, %d points, %d scans a missile", class, how, got[how], pt / 300, sc / max(st, 1))
		}
		testing.expect(t, got[.Asleep] < 1 && got[.Leads] > 6)
	}
}

@(test)
flying :: proc(t: ^testing.T) {
	g: Game
	for seed in 1 ..= 200 {
		start(&g, .Base, u64(seed))
		testing.expect(t, g.foe.x >= 71 && g.foe.x < 90 && g.foe.y >= 67 && g.foe.y < 86 && g.speed >= 3 && g.speed < 4)
		h := heading(&g)
		testing.expect(t, h.x > 0 && h.y > 0) // yours is turned to the right corner
		scan(&g)
		testing.expect(t, g.scans == 0) // as printed, it waits for your first course
		testing.expect(t, launch(&g) && !launch(&g))
		for g.state == .Flying && g.scans < 5 {scan(&g)}
		p := percent(&g)
		testing.expect(t, p[0] > 0 && p[0] < 100)
		testing.expect(t, give_up(&g) && !g.up && launch(&g) && g.used == 2)
		for g.state == .Flying {
			steer(&g, 0, 90)
			scan(&g)
		}
		testing.expect(t, g.state == .Lost && g.foe == {} && g.scans > 25)
	}
}
