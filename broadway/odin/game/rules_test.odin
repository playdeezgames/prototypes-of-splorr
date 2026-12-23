#+build !js
package game

import "core:fmt"
import "core:slice"
import "core:testing"

raise :: proc(s: ^Show) {
	for s.stage == .Money {
		if raised_enough(s) || s.asked == ASKS {stop_asking(s); continue}
		left := ASKS - s.asked
		short := NEED - s.money
		ask(s, short > left * 130_000 ? .Angel : s.track >= 60 ? .Patron : short > left * 90_000 && s.money + left * 70_000 > ENOUGH ? .Angel : .Friend)
	}
}

// The cheapest company that is still first rate: start with the best and save where it hurts least.
smart :: proc(s: ^Show, weeks: int) -> (picks: [17]int) {
	product :: proc(s: ^Show, picks: [17]int, from, to: int) -> f32 {
		q: f32 = 1
		for i in from ..< to {q *= quality(s, i, picks[i])}
		return q
	}
	for from in ([]int{0, JOBS}) {
		to, need := from == 0 ? JOBS : 17, f32(from == 0 ? 500_000 : 7)
		for {
			best, at, pick := f32(0), -1, 0
			now := product(s, picks, from, to)
			for i in from ..< to {
				for k in 0 ..< 3 {
					try := picks
					try[i] = k
					q := product(s, try, from, to)
					p := PARTS[i]
					saved := p.fee[picks[i]] - p.fee[k] + weeks * (p.week[picks[i]] - p.week[k])
					if saved <= 0 || q <= need {continue}
					v := f32(saved) / max(now / q, 1.01)
					if v > best {best, at, pick = v, i, k}
				}
			}
			if at < 0 {break}
			picks[at] = pick
		}
	}
	return
}

run :: proc(s: ^Show, picks: [17]int, theatre: int, manage: bool) {
	s.picks = picks
	s.theatre = theatre
	sign(s)
	for s.stage == .Rehearsal {rehearse(s)}
	for s.stage == .Extra {answer(s, s.money > s.payroll * 3)}
	bad := 0
	for s.stage == .Reviews || s.stage == .Running {
		ad := 0
		if manage {
			ad = clamp(s.money + s.profit - 60_000, 0, 30_000) / AD_STEP * AD_STEP
			// the best price for these points, and buy points with all that can be spared
			best, at := f32(-1), s.price
			for p in 4 ..= 40 {
				pts := s.points + s.hype + f32(ad) / 10_000 - f32(p - s.price) * 2
				v := min(s.pull * max(pts, 1) / FULL, 1) * f32(p)
				if v > best {best, at = v, p}
			}
			set_price(s, at)
		}
		play_week(s, ad)
		bad = s.week.net < 0 ? bad + 1 : 0
		if bad >= 3 && s.week.n > 4 || s.week.n > 1000 {close(s)}
	}
}

@(test)
money_can_be_raised :: proc(t: ^testing.T) {
	for track in ([]int{20, 35, 50, 80, 100}) {
		ok := 0
		for seed in 1 ..= 1000 {
			s: Show
			start(&s, track, u64(seed) * 7919)
			raise(&s)
			if s.stage == .Hiring {ok += 1; testing.expect(t, s.money <= NEED && s.money >= ENOUGH && s.raised == s.money)}
		}
		fmt.printfln("track %d: raised in %d of 1000", track, ok)
		testing.expect(t, ok > 500)
	}
}

@(test)
how_shows_do :: proc(t: ^testing.T) {
	Way :: struct {
		name:   string,
		picks:  [17]int,
		house:  int,
		manage: bool,
	}
	all: [3][17]int
	for k in 0 ..< 3 {for &p in all[k] {p = k}}
	med: [5]int
	for w, i in ([]Way{{"lavish", all[0], 2, true}, {"middling", all[1], 1, true}, {"cheap", all[2], 0, true}, {"smart", {}, 1, true}, {"smart, idle", {}, 1, false}}) {
		pc: [dynamic]int
		defer delete(pc)
		bust, weeks, longest := 0, 0, 0
		for seed in 1 ..= 1000 {
			s: Show
			start(&s, 60, u64(seed) * 7919)
			s.money = NEED
			stop_asking(&s)
			run(&s, i >= 3 ? smart(&s, 20) : w.picks, w.house, w.manage)
			if s.stage == .Bust {bust += 1}
			weeks += s.week.n
			longest = max(longest, s.week.n)
			append(&pc, percent(&s))
			testing.expect(t, s.week.n < 1000)
		}
		slice.sort(pc[:])
		med[i] = pc[500]
		fmt.printfln("%s: return %d%% / %d%% / %d%% (worst tenth, middle, best tenth), %d%% bust, %d weeks, longest %d", w.name, pc[100], pc[500], pc[900], bust / 10, weeks / 1000, longest)
	}
	testing.expect(t, med[3] > med[2] && med[3] > med[4] && med[3] > 0)
}

@(test)
sums :: proc(t: ^testing.T) {
	s: Show
	start(&s, 50, 3)
	s.tips = {}
	s.tips[0].pick = 9 // no tips
	for k in 1 ..< TIPS {s.tips[k].pick = 9}
	s.money = 1_234_567
	testing.expect(t, stop_asking(&s) == 234_567 && s.stage == .Hiring && s.raised == NEED)
	for &p in s.picks {p = 0}
	b := bill(&s)
	testing.expectf(t, b.fees == 85_500 + 115_000 + 296_000 && b.rehearsal_week == 37_950 + 40_500, "%v", b)
	for &p in s.picks {p = 2}
	b = bill(&s)
	testing.expect(t, b.rehearsal_week == 37_950 + 2500 + 2000 + 100 + 50 * 3 + 25 + 75 + 150 * 3 + 100) // the listing pays the second's wage
	sign(&s)
	testing.expect(t, s.cast_q == .5 && s.look_q == .8)
	for s.stage == .Rehearsal {rehearse(&s)}
	for s.stage == .Extra {answer(&s, false)}
	testing.expect(t, s.stage == .Reviews && s.pull == 1.1)
	for r in s.reviews {testing.expect(t, r == 1)}
	// up and down again is worth nothing
	before := s.points
	set_price(&s, 60)
	set_price(&s, 16)
	testing.expect(t, s.points == before)
	close(&s)
	testing.expect(t, percent(&s) < 0 && percent(&s) > -80 && new_track(&s) < 50)
}

@(test)
tips_are_true :: proc(t: ^testing.T) {
	for seed in 1 ..= 200 {
		s: Show
		start(&s, 50, u64(seed) * 104729)
		seen: bit_set[0 ..< 17]
		for tip in s.tips {
			testing.expect(t, tip.part not_in seen && tip.part < JOBS)
			seen += {tip.part}
			q := PARTS[tip.part].q
			testing.expect(t, tip.good ? quality(&s, tip.part, tip.pick) > q[tip.pick] : quality(&s, tip.part, tip.pick) < q[tip.pick])
		}
	}
}
