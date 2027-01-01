#+build !js
package bridges

import "core:log"
import "core:testing"

@(test)
careers :: proc(t: ^testing.T) {
	for n in 1 ..= 4 {
		bust, chair, turns, longest: int
		for s in 1 ..= 2000 {
			g: Game
			seat: [4]Seat
			for i in 0 ..< n {seat[i] = .Computer}
			start(&g, seat, u64(s * 7919))
			for k := 0; !g.over; k += 1 {
				if !testing.expect(t, k < 4000) {return}
				act(&g)
				f := &g.firm[g.turn]
				testing.expect(t, f.crews >= 0 && f.stuff >= 0)
				switch end_turn(&g) {
				case .Chairman:
					chair += 1; turns += f.turns; longest = max(longest, f.turns)
				case .Bust:
					bust += 1; next(&g)
				case .Same, .Promoted:
					next(&g)
				}
			}
		}
		log.info(n, "firms: bust", bust, "chairman", chair, "turns", f32(turns) / f32(max(chair, 1)), "longest", longest)
	}
}

@(test)
bids :: proc(t: ^testing.T) {
	again, lost, won: int
	for s in 1 ..= 3000 {
		g: Game
		start(&g, {.Player, .Nobody, .Nobody, .Nobody}, u64(s * 104729))
		for &o in g.offer {
			testing.expect(t, o.feet >= 1 && o.feet <= LONGEST[o.kind])
			testing.expect(t, o.top >= price(&o, 9 * o.lo) && o.top <= price(&o, 9 * o.hi))
		}
		testing.expect_value(t, bid(&g, 0, 1), Result.No_Crews)
		outfit(&g, 0)
		cash := g.firm[0].cash
		o := &g.offer[0]
		#partial switch bid(&g, 0, price(o, 9 * (o.lo + 2))) {
		case .Won:
			won += 1
			testing.expect_value(t, g.firm[0].cash, cash + price(o, 9 * (o.lo + 2)) - our_cost(&g.firm[0], o))
			testing.expect_value(t, bid(&g, 1, 1), Result.None)
		case .Again:
			again += 1
			testing.expect_value(t, bid(&g, 0, o.top), Result.Won)
		case .Lost:
			lost += 1
			testing.expect_value(t, bid(&g, 0, 1), Result.None)
		case:
			testing.expect(t, false)
		}
	}
	log.info("middle bids: won", won, "again", again, "lost", lost)
	testing.expect_value(t, ruin(0), 0)
	testing.expect_value(t, ruin(-20 * MILLION), 29)
	// the longest bridge at the highest bid: more than 32 bits on the way there
	o := Offer{kind = .Suspension, feet = 6000}
	testing.expect_value(t, price(&o, 120), Money(718560000))
	testing.expect_value(t, need_stuff(&o), Money(30 * MILLION))
}
