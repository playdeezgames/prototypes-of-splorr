#+build !js
package micro_millionaire

import "core:fmt"
import "core:testing"

Style :: enum {
	Careful, // looks well, tests, prices as told, spends what it can afford
	Careless, // publishes anything, untested, on borrowed money
	Timid, // one good program at a time, small ads
}

// Plays one month as a player might, seeing only what a player sees.
play_month :: proc(g: ^Game, how: Style) {
	keep := how == .Timid ? 2 : 6
	set_week(g, how == .Careless || g.cash > 15000 ? 60 : g.cash > 8000 ? 40 : 20)
	for o, i in g.offers {
		if len(g.list) >= keep {break}
		if how == .Careless {
			publish(g, i, 20, 0)
			continue
		}
		if !look(g, i) || g.offers[i].rating < 65 {continue}
		if !look(g, i) || g.offers[i].rating < 72 {continue}
		publish(g, i, g.offers[i].worth, g.minutes > 1500 ? 14 : 6)
		_ = o
	}
	if how != .Careless {
		for i := len(g.list) - 1; i >= 0; i -= 1 {
			p := g.list[i]
			if p.total > 0 && p.standing < 45 && len(g.list) > 2 {drop(g, i)}
		}
		for i in 0 ..< len(g.list) {for g.list[i].clean < 720 && g.minutes > SITTING + 600 {debug(g, i)}}
	}
	if how == .Careful {
		out := 0
		for p in g.list {out += p.due[1]}
		if out > hands(g) && g.cash > 5000 {hire(g, false)}
		if g.cash > 25000 && g.coders < 1 {hire(g, true)}
		if g.cash > 60000 {set_lines(g, 3)}
		if can_mail(g) && g.mailed >= 3 && g.cash > mail_cost(g) * 3 {set_mailing(g, true)}
	}
	for i in 0 ..< len(g.list) {
		p := g.list[i]
		need := p.due[0] + p.due[1] / 2 - p.stock
		if need > 0 {copies(g, i, need + need / 10 + 10)}
	}
	// ads: a share of the cash, to what the magazines will bear
	fixed := payroll(g) + rent(g) + living(g)
	budget := how == .Careless ? g.cash : how == .Careful ? max((g.cash - fixed) * 6 / 10, 0) : max(min((g.cash - fixed) / 4, 1500), 0)
	n := max(len(g.list), 1)
	for i in 0 ..< len(g.list) {
		left := budget / n
		for m in ([4]Mag{.Pennywise, .Inventive, .Octet, .Solder}) {
			if m == .Solder && how != .Careless {continue}
			a := min(left, CEILING[m] / n)
			set_ads(g, i, m, a)
			left -= a
		}
	}
}

@(test)
houses :: proc(t: ^testing.T) {
	rate: [Goal][Style]int
	for goal in Goal {
		for how in Style {
			ends: [End]int
			months, best := 0, 0
			N :: 300
			for s in 0 ..< N {
				g: Game
				begin(&g, goal, u64(s) * 77 + 5)
				for g.end == .Going && g.month < 180 {
					play_month(&g, how)
					end_month(&g)
					best = max(best, g.cash)
				}
				ends[g.end] += 1
				if g.end == .Won {months += g.month}
			}
			rate[goal][how] = ends[.Won] * 100 / N
			fmt.printfln("%v %v: won %d%%, in %.1f months; closed %d, taxed out %d, still going %d; richest %d", goal, how, rate[goal][how], f64(months) / f64(max(ends[.Won], 1)), ends[.Closed], ends[.Taxed_Out], ends[.Going], best)
		}
	}
	testing.expect(t, rate[.Comfortable][.Careful] > 70, "care pays")
	testing.expect(t, rate[.Millionaire][.Careful] > 50, "care pays")
	testing.expect(t, rate[.Comfortable][.Careless] < 15, "carelessness does not")
	testing.expect(t, rate[.Millionaire][.Timid] < rate[.Millionaire][.Careful], "timidity neither")
}

@(test)
one_game :: proc(t: ^testing.T) {
	g: Game
	begin(&g, .Millionaire, 5 * 77 + 5)
	for g.end == .Going && g.month < 72 {
		play_month(&g, .Careful)
		ads, on := all_ads(&g), len(g.list)
		end_month(&g)
		fmt.printfln("%2d cash %d sales %d ads %d on sale %d names %d staff %d+%d", g.month, g.cash, g.last.sales, ads, on, g.names, g.takers, g.coders)
	}
}

@(test)
the_books_balance :: proc(t: ^testing.T) {
	for s in 0 ..< 100 {
		g: Game
		begin(&g, .Millionaire, u64(s) + 900)
		testing.expect(t, g.cash >= 4000 && g.cash <= 13000)
		for g.end == .Going && g.month < 60 {
			play_month(&g, Style(s % 3))
			was, due := g.cash, to_pay(&g)
			end_month(&g)
			l := g.last
			testing.expect_value(t, g.cash, was - due + l.sales - l.refunds - l.royalties - l.postage - l.interest - l.tax)
			for p in g.list {testing.expect(t, p.stock >= 0 && p.due[0] >= 0 && p.due[1] >= 0 && p.returned <= p.shipped && p.standing >= 10)}
			testing.expect(t, g.minutes >= 0)
		}
	}
}

@(test)
looking_and_testing :: proc(t: ^testing.T) {
	g: Game
	begin(&g, .Millionaire, 3)
	off := [2]int{}
	for s in 0 ..< 2000 {
		begin(&g, .Millionaire, u64(s))
		q := g.offers[0].quality
		m := g.minutes
		testing.expect(t, look(&g, 0))
		off[0] += abs(g.offers[0].rating - q)
		testing.expect(t, look(&g, 0) && !look(&g, 0))
		off[1] += abs(g.offers[0].rating - q)
		testing.expect(t, g.minutes == m - SCREEN - TEST && g.offers[0].worth > 0)
	}
	testing.expect(t, off[1] * 2 < off[0], "a longer look comes closer")
	begin(&g, .Millionaire, 3)
	testing.expect(t, publish(&g, 0, 20, 4) && len(g.list) == 1 && !publish(&g, 0, 20, 4))
	g.list[0].bugs = 0
	r, ok := debug(&g, 0)
	testing.expect(t, ok)
	for x in r {testing.expect(t, x == .Fine)}
	for g.minutes >= SITTING {debug(&g, 0)}
	_, ok = debug(&g, 0)
	testing.expect(t, !ok, "no time left")
	testing.expect(t, !copies(&g, 0, 1000000))
}

@(test)
keeping :: proc(t: ^testing.T) {
	for s in 0 ..< 60 {
		g, h: Game
		begin(&g, Goal(s % 2), u64(s) + 40)
		g.rng &= ~u64(1)
		for _ in 0 ..< s % 30 {if g.end == .Going {play_month(&g, .Careful); end_month(&g)}}
		if g.end != .Going {continue}
		a := save(&g, context.temp_allocator)
		testing.expect(t, len(a) < 4000)
		testing.expect(t, load(&h, a))
		testing.expect_value(t, save(&h, context.temp_allocator), a)
		testing.expect(t, !load(&h, a[:len(a) / 2]))
	}
	g: Game
	testing.expect(t, !load(&g, "") && !load(&g, "1 2 3") && !load(&g, "x"))
}
