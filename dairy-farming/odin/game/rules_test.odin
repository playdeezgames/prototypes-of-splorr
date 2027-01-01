#+build !js
package dairy_farming

import "core:log"
import "core:testing"

Plan :: enum {Idle, Barns, Timid, Steady, Sharp, Debtor}

manage :: proc(g: ^Game, p: Plan) {
	if p == .Idle {buy_hay(g, rations(g)); return}
	if p == .Barns {for build(g, &g.barns, COST_BARN) {}; return}
	m := calendar(g)
	// hay: for next month always, and for the winter when it is cheap
	want := rations(g) * 2
	if p >= .Steady && m >= 6 && m <= 9 {want = rations(g) * 6}
	buffer := 3000 + rations(g) * 60
	if p >= .Steady && m >= 6 && m <= 8 && g.silos * SILO < want && g.cash > COST_SILO + buffer {build(g, &g.silos, COST_SILO)}
	if p >= .Steady || g.grass / 100 < rations(g) * 2 {buy_hay(g, want - g.hay)}
	if gallons(g) > g.coolers * COOLER {build(g, &g.coolers, COST_COOLER)}
	if p == .Debtor && g.month < 12 {for borrow(g) {}}
	if p == .Debtor && g.month > 18 {for g.cash > buffer + LOAN && repay(g) {}}
	sure := p == .Timid ? 90 : 70
	for b in Breed {
		l := g.lot[b]
		bid := BASE[b] + l.crowd * 14 + 3 * sure
		if p == .Sharp && l.crowd > 30 {continue}
		if p == .Timid && count(g) > 90 {break}
		if l.head > room(g) && g.cash > COST_BARN + bid * l.head + buffer {build(g, &g.barns, COST_BARN)}
		if g.cash - bid * l.head > buffer {offer(g, b, bid)}
	}
	if p == .Sharp && g.land_price < 1000 && g.cash > 60000 {buy_land(g)}
}

@(test)
plans :: proc(t: ^testing.T) {
	for p in Plan {
		for k in 0 ..< 4 {
			f, goal := k % 3, GOALS[k < 3 ? 1 : 0]
			if p < .Steady && f != 1 && k < 3 {continue}
			months, cows, lost, low, high := 0, 0, 0, 999, 0
			for s in 1 ..= 200 {
				g: Game
				start(&g, f, goal, u64(s * 9176))
				for !g.won && !g.lost && g.month < 300 {
					manage(&g, p)
					end_month(&g)
					for c in g.cows {testing.expect(t, c >= 0)}
					testing.expect(t, g.cash >= 0 && g.hay >= 0 && g.grass >= 0 && g.hay <= g.silos * SILO)
				}
				months += g.month; cows += count(&g); lost += int(g.lost)
				low, high = min(low, g.month), max(high, g.month)
			}
			log.info(p, "to", goal, "farm", f + 1, "months", f32(months) / 200, "from", low, "to", high, "cows", cows / 200, "lost", lost)
		}
	}
}

@(test)
hunger :: proc(t: ^testing.T) {
	g: Game
	start(&g, 0, GOALS[1], 11)
	g.cows = {}
	g.cows[.Holstein], g.grass, g.hay, g.acres = 20, 0, 0, 0
	end_month(&g)
	testing.expect(t, g.last.died > 0 && g.last.short == 20 && g.last.gallons < 180)
	// an empty barn earns nothing
	a := total(worth(&g))
	g.barns += 10
	testing.expect_value(t, total(worth(&g)), a)
}
