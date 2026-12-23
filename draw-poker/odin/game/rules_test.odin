#+build !js
package draw_poker

import "core:fmt"
import "core:testing"
import "proto:cards"

@(test)
a_hand :: proc(t: ^testing.T) {
	g: Game
	start(&g, 1000, 5)
	testing.expect(t, g.phase == .First && g.turn == YOU && pot(&g) == 10 && can_raise(&g) == 100)
	testing.expect(t, !act(&g, .Raise, 101) && act(&g, .Raise, 40) && g.turn == TRS && owes(&g, TRS) == 40)
	testing.expect(t, act(&g, .Raise, 10) && owes(&g, YOU) == 10 && act(&g, .See) && g.phase == .Draw)
	testing.expect(t, pot(&g) == 110 && g.turn == YOU)
	g.hand[YOU] = {11, 9, 7, 5, 3} // no ace
	testing.expect(t, !change(&g, {}) && !change(&g, {true, false, false, false, false}) && change(&g, {true, true, false, false, false}))
	testing.expect(t, g.drew[YOU] == 3 && g.hand[YOU][0] == 11 && g.fresh[YOU] == {false, false, true, true, true})
	testing.expect(t, change(&g, true) && g.phase == .Second && g.turn == YOU)
	testing.expect(t, act(&g, .See) && g.phase == .Second && act(&g, .See) && g.phase == .Shown)
	testing.expect(t, g.money[0] + g.money[1] == 2000)
	next_hand(&g)
	testing.expect(t, g.turn == TRS && g.hands == 2)
	g.money = {30, 995}
	testing.expect(t, can_raise(&g) == 30)
	testing.expect(t, may_change({12, 1, 2, 3, 5}, {true, false, false, false, false}))
}

@(test)
what_it_keeps :: proc(t: ^testing.T) {
	testing.expect(t, keeping({12, 25, 3, 4, 5}) == {true, true, false, false, false})
	testing.expect(t, keeping({0, 2, 4, 6, 13 + 9}) == {true, true, true, true, false})
	testing.expect(t, keeping({3, 13 + 4, 5, 13 + 6, 11}) == {true, true, true, true, false})
	testing.expect(t, keeping({12, 13 + 9, 5, 13 + 6, 2}) == {true, false, false, false, false})
	testing.expect(t, keeping({3, 4, 5, 13 + 6, 7}) == true)
}

Habit :: enum {
	Same, // plays as the computer does
	Always_Sees,
	Always_Bets, // $50 whenever it can
	Honest, // bets on two pair or better, sees with a pair, else folds to a bet
	Timid, // folds to any bet
}

@(test)
long_games :: proc(t: ^testing.T) {
	for h in Habit {
		gain, hands, shown, folds, bluffs := 0, 0, 0, [2]int{}, 0
		for seed in 1 ..= 40 {
			g: Game
			start(&g, 1000, u64(seed) * 7919)
			for g.phase != .Over && g.hands <= 60 {
				a, n := Act.See, 0
				switch g.phase {
				case .First, .Second:
					if g.turn == TRS || h == .Same {
						a, n = think(&g)
					} else {
						kind := cards.kind_of(score(&g, YOU))
						owe := owes(&g, YOU)
						most := can_raise(&g)
						#partial switch h {
						case .Always_Bets:
							if most > 0 {a, n = .Raise, min(50, most)}
						case .Honest:
							if kind >= .Two_Pair && most > 0 {a, n = .Raise, min(50, most)} else if owe > 0 && kind == .High {a = .Fold}
						case .Timid:
							if owe > 0 {a = .Fold}
						}
					}
					testing.expect(t, act(&g, a, n))
				case .Draw:
					testing.expect(t, change(&g, think_change(&g)))
				case .Shown:
					testing.expect(t, g.money[0] + g.money[1] == 2000 && g.money[0] >= 0 && g.money[1] >= 0)
					hands += 1
					if g.folded >= 0 {folds[g.folded] += 1} else {shown += 1}
					if g.bluff {bluffs += 1}
					next_hand(&g)
				case .Over:
				}
			}
			gain += g.money[TRS] - 1000
		}
		fmt.printfln("%v: the computer gains $%.1f a hand over %d hands; %d%% shown, you fold %d%%, it folds %d%%, owns up to %d bluffs", h, f64(gain) / f64(hands), hands, shown * 100 / hands, folds[0] * 100 / hands, folds[1] * 100 / hands, bluffs)
		if h != .Same {testing.expect(t, gain > 0)}
	}
}
