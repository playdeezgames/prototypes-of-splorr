#+build !js
package math_decathlon

import "core:log"
import "core:testing"

bin :: proc(n: int) -> (v: int) {
	place := 1
	for d := n; d > 0; d /= 10 {if d % 10 > 1 {return -1}; v += d % 10 * place; place *= 2}
	return
}

@(test)
problems :: proc(t: ^testing.T) {
	g: Game
	start(&g, {{}}, 5)
	most, least: [Event]int
	for lv in 0 ..< 3 {
		most, least = {}, {}
		for i in 0 ..< 6000 {
			for ev in Event {
				p := make_problem(&g, ev, lv, i % 3)
				most[ev], least[ev] = max(most[ev], p.want[0]), min(least[ev], p.want[0])
				switch ev {
				case .Missing:
					testing.expect(t, p.n[p.hole[0]] == p.want[0] && p.hole[0] < 6 && (lv > 0 || p.hole[0] == 5))
				case .Guess: testing.expect(t, p.want[0] >= 1 && p.want[0] <= p.top)
				case .Speed: testing.expect(t, p.want[0] >= 0 && p.b > 0)
				case .Stars: testing.expect(t, p.count > 20 && p.count < 400)
				case .Denominator:
					for d in p.n[:p.count] {testing.expect(t, d > 1 && p.want[0] % d == 0)}
					for n in 1 ..< p.want[0] {all := true; for d in p.n[:p.count] {all &= n % d == 0}; testing.expect(t, !all)}
				case .Magic:
					n := p.n
					line := 3 * n[4]
					for k in 0 ..< 3 {testing.expect(t, n[k * 3] + n[k * 3 + 1] + n[k * 3 + 2] == line && n[k] + n[k + 3] + n[k + 6] == line)}
					testing.expect(t, n[0] + n[8] == n[2] + n[6] && n[0] + n[8] + n[4] == line && p.fields == lv + 1)
				case .Clock:
					h, m := p.h, p.m
					for _ in 0 ..< p.later {m += 1; if m == p.top {m = 0; h = h % 12 + 1}}
					testing.expect(t, h == p.want[0] && m == p.want[1] && p.later > 0)
				case .Mental:
					v := p.step[0].n * p.step[1].n - p.step[2].n
					testing.expect(t, v % 2 == 0)
				case .Penny: testing.expect(t, p.left % (p.most + 1) != 1)
				case .Binary:
					switch p.ask {
					case .To_Decimal: testing.expect(t, bin(p.a) == p.want[0])
					case .To_Binary: testing.expect(t, bin(p.want[0]) == p.a)
					case .Add: testing.expect(t, bin(p.a) + bin(p.b) == bin(p.want[0]) && lv > 0)
					}
				}
			}
		}
		log.info("level", lv, "highest answers", most, "lowest", least)
	}
}

// Everything right all through is 300, or near it for the clock; a pair of rivals gets a winner and a board.
@(test)
whole_games :: proc(t: ^testing.T) {
	for lv in 0 ..< 3 {
		pens := 0
		for s in 1 ..= 100 {
			g: Game
			start(&g, {{level = lv}, {country = .France, level = lv}}, u64(s * 7919))
			lo, hi := 1, 0
			for k := 0; g.phase != .End; k += 1 {
				testing.expect(t, k < 5000)
				if k > 5000 {return}
				#partial switch g.phase {
				case .Show: tick(&g, 0.5)
				case .Ask:
					if g.who == 1 {if !submit(&g, {1, 1, 1}) {submit(&g, {0, 0, 0})}; continue}
					#partial switch g.event {
					case .Guess:
						if g.p.tries == 0 {lo, hi = 1, g.p.top}
						if g.p.hint < 0 {lo = g.p.last + 1}
						if g.p.hint > 0 {hi = g.p.last - 1}
						submit(&g, {(lo + hi) / 2, 0, 0})
					case .Penny:
						n := (g.p.left - 1) % (g.p.most + 1)
						testing.expect(t, n > 0)
						submit(&g, {n, 0, 0})
					case: submit(&g, g.p.want)
					}
				case: next(&g)
				}
			}
			a, b := total(&g.player[0]), total(&g.player[1])
			testing.expect(t, a > 250 && a <= 300 && a > b && winner(&g, true) == 0)
			testing.expect_value(t, g.player[0].score[.Penny], 30)
			pens += g.player[1].score[.Penny]
		}
		log.info("level", lv, "taking one penny every time scores", pens / 100)
	}
}

@(test)
out_of_time :: proc(t: ^testing.T) {
	g: Game
	start_one(&g, {{level = 1}}, .Speed, 3)
	next(&g)
	testing.expect(t, g.phase == .Ask && !tick(&g, 5) && tick(&g, 9) && g.phase == .Told && g.points == 0)
	skip(&g)
	for _ in 0 ..< 2 {next(&g); testing.expect(t, submit(&g, g.p.want) && g.points == 10)}
	next(&g)
	testing.expect(t, g.phase == .Board && g.player[0].score[.Speed] == 20)
	next(&g)
	testing.expect(t, g.phase == .End)
}
