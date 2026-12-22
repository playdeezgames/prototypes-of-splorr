#+build !js
package oil_baron

import "core:fmt"
import "core:testing"

@(test)
the_opening_is_as_printed :: proc(t: ^testing.T) {
	g: Game
	start(&g, {.Human, .Human}, 1)
	testing.expect_value(t, g.co[0].cash, 800000)
	testing.expect_value(t, g.co[1].own[.Class_B], 10)
	testing.expect_value(t, g.price[.Colectro], 17.5)
	testing.expect(t, g.term >= 16 && g.term <= 20)
	new_half(&g)
	begin_turn(&g, 0)
	testing.expect(t, g.offer.need > 60000 && g.offer.need < 97000)
	testing.expect(t, g.offer.domestic_price >= 5 && g.offer.domestic_price <= 7)
	testing.expect(t, g.offer.foreign_price >= 12 && g.offer.foreign_price <= 19)
}

@(test)
oil_is_bought_released_and_sold :: proc(t: ^testing.T) {
	g: Game
	start(&g, {.Human}, 1)
	new_half(&g)
	begin_turn(&g, 0)
	g.offer = {need = 80000, domestic = 40000, imported = 40000, domestic_price = 5, foreign_price = 12, smog_price = 8000}
	g.retail = 0.4
	testing.expect(t, !trade_oil(&g, 0, 50000, 0, 0))
	testing.expect(t, !trade_oil(&g, 0, 40000, 0, 70000)) // only 60,000 to release
	testing.expect(t, trade_oil(&g, 0, 40000, 0, 60000))
	testing.expect_value(t, g.co[0].cash, 800000 - 200000 + 0.4 * 60000 * 50 * 0.6)
	testing.expect_value(t, g.co[0].oil, 0)
	testing.expect(t, !sell_wholesale(&g, 0, 1))
}

@(test)
a_split_halves_its_own_stock :: proc(t: ^testing.T) {
	g: Game
	start(&g, {.Human, .Human}, 1)
	g.price[.Colectro] = 140
	g.co[1].shares[.Colectro] = 300
	before := g.price[.Amertex]
	new_half(&g)
	testing.expect(t, .Colectro in g.split)
	testing.expect_value(t, g.co[1].shares[.Colectro], 600)
	testing.expect(t, g.price[.Colectro] <= 105)
	testing.expect(t, abs(g.price[.Amertex] - before) < before * 0.2)
}

@(test)
debt_sells_the_company :: proc(t: ^testing.T) {
	g: Game
	start(&g, {.Human}, 1)
	c := &g.co[0]
	c.smog = 10
	c.own[.Domestic_Lobby] = 60 // nobody checks
	c.cash = -300000
	r := end_turn(&g, 0)
	testing.expect(t, r.crisis && !r.bankrupt)
	testing.expect_value(t, r.interest, 150000)
	testing.expect_value(t, r.sold_a, 3) // 195,000
	testing.expect_value(t, r.sold_b, 7) // and 280,000 to cover 450,000
	testing.expect_value(t, c.cash, 0)
	c.cash = -3_000_000
	r = end_turn(&g, 0)
	testing.expect(t, r.bankrupt && c.out)
}

@(test)
the_targets_make_a_baron :: proc(t: ^testing.T) {
	g: Game
	start(&g, {.Human}, 1)
	c := &g.co[0]
	c.own = {.Class_A = 31, .Class_B = 41, .Refinery = 62, .Well = 41, .Foreign_Lobby = 16, .Domestic_Lobby = 40}
	c.yield = 0.91
	c.smog = 62
	c.cash = 11_000_000
	testing.expect(t, is_baron(&g, 0))
	c.cash = 9_000_000
	testing.expect(t, !is_baron(&g, 0))
	c.cash = 11_000_000
	c.own[.Well] = 10
	testing.expect(t, !is_baron(&g, 0))
}

@(test)
rivals_play_whole_games :: proc(t: ^testing.T) {
	N :: 400
	wins, bust: [Kind]int
	worths: [Kind]f64
	barons, when_baron := 0, 0
	for s in 1 ..= N {
		g: Game
		start(&g, {.Cautious, .Tycoon, .Wildcatter}, u64(s * 104729))
		won := -1
		game: for g.half < g.term && left(&g) > 1 {
			new_half(&g)
			for i in 0 ..< g.n {
				if g.co[i].out {continue}
				begin_turn(&g, i)
				computer_turn(&g, i)
				r := end_turn(&g, i)
				if r.baron {won = i; barons += 1; when_baron += g.half; break game}
			}
		}
		if won < 0 {won = richest(&g)}
		if won >= 0 {wins[g.co[won].kind] += 1}
		for i in 0 ..< g.n {
			worths[g.co[i].kind] += worth(&g, i) / N
			if g.co[i].out {bust[g.co[i].kind] += 1}
		}
	}
	fmt.println("wins", wins, "bankrupt", bust)
	fmt.printfln("average worth %.0f, barons %d in %d games, on average in half year %.1f", worths, barons, N, barons > 0 ? f64(when_baron) / f64(barons) : 0)
	testing.expect(t, wins[.Cautious] > 0 && wins[.Tycoon] > 0 && wins[.Wildcatter] > 0)
}

@(test)
each_rival_can_reach_the_targets :: proc(t: ^testing.T) {
	when_: [Kind]f64
	for k in Kind {
		if k == .Human {continue}
		done := 0
		for s in 1 ..= 200 {
			g: Game
			start(&g, {k}, u64(s * 7919))
			g.term = 20
			for g.half < g.term && !g.co[0].out {
				new_half(&g)
				begin_turn(&g, 0)
				computer_turn(&g, 0)
				if end_turn(&g, 0).baron {done += 1; when_[k] += f64(g.half); break}
			}
		}
		when_[k] /= f64(max(done, 1))
		fmt.printfln("%v: baron in %d of 200, on average in half year %.1f", k, done, when_[k])
		testing.expect(t, done > 20)
	}
	testing.expect(t, when_[.Tycoon] < when_[.Wildcatter] && when_[.Wildcatter] < when_[.Cautious])
}
