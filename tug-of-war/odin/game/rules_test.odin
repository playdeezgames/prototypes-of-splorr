#+build !js
package tug_of_war

import "core:testing"

@(test)
right_keys_pull_wrong_keys_give :: proc(t: ^testing.T) {
	g: Tug
	init(&g, 5)
	g.key = {'W', 'O'}
	testing.expect_value(t, press(&g, 'W'), 0)
	testing.expect_value(t, g.w, START - 2)
	g.key = {'W', 'O'}
	testing.expect_value(t, press(&g, 'Q'), 1) // a wrong left key gives the tug away
	testing.expect_value(t, g.w, START)
	g.key = {'W', 'O'}
	testing.expect_value(t, press(&g, 'O'), 1)
	testing.expect_value(t, g.w, START + 2)
	g.key = {'W', 'O'}
	testing.expect_value(t, press(&g, 'I'), 0)
	testing.expect_value(t, g.w, START)
	testing.expect_value(t, press(&g, 'X'), -1)
	testing.expect_value(t, g.w, START)
}

@(test)
the_line_wins :: proc(t: ^testing.T) {
	g: Tug
	init(&g, 11)
	n := 0
	for g.winner < 0 {
		press(&g, g.key[0])
		n += 1
	}
	testing.expect_value(t, g.winner, 0)
	testing.expect_value(t, g.wins[0], 1)
	testing.expect_value(t, n, 27) // 63 down to 9 by twos
	testing.expect(t, g.w <= LEFT_LINE)
	new_tug(&g)
	for g.winner < 0 {press(&g, g.key[1])}
	testing.expect_value(t, g.winner, 1)
	testing.expect_value(t, g.wins, [2]int{1, 1})
}

@(test)
keys_are_drawn_each_press :: proc(t: ^testing.T) {
	g: Tug
	init(&g, 3)
	seen: [2][3]bool
	for _ in 0 ..< 200 {
		for c, i in LEFT_KEYS {if g.key[0] == c {seen[0][i] = true}}
		for c, i in RIGHT_KEYS {if g.key[1] == c {seen[1][i] = true}}
		press(&g, 'Z')
	}
	for s in 0 ..< 2 {for i in 0 ..< 3 {testing.expect(t, seen[s][i])}}
}

@(test)
the_computer_mostly_presses_right :: proc(t: ^testing.T) {
	g: Tug
	init(&g, 7)
	right := 0
	for _ in 0 ..< 1000 {
		if computer_key(&g, .Champion, 1) == g.key[1] {right += 1}
	}
	testing.expect(t, right > 900 && right < 1000)
}
