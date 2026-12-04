#+build !js
package treasuredungeon

import "core:testing"

@(test)
the_data_is_whole :: proc(t: ^testing.T) {
	monsters := 0
	for r in ROOMS {
		for p in r.ptr {
			testing.expect(t, p.to >= 0 && p.to <= NR)
			ok := false
			for k in "OWSDFPCT" {if u8(k) == p.key {ok = true}}
			testing.expect(t, ok)
		}
		if r.monster != 0 {monsters += 1}
		testing.expect(t, r.monster >= 0 && r.monster <= NM)
	}
	testing.expect_value(t, monsters, 15) // the orcs and the ogre live in two rooms each
	// every room can be reached from the entrance
	seen: [NR + 1]bool
	stack: [NR + 1]int
	n := 1
	stack[0] = 1
	seen[1] = true
	for n > 0 {
		n -= 1
		r := stack[n]
		for p in ROOMS[r - 1].ptr {
			if p.to >= 1 && !seen[p.to] {
				seen[p.to] = true
				stack[n] = p.to
				n += 1
			}
		}
	}
	for r in 1 ..= NR {testing.expect(t, seen[r])}
}

@(test)
walking_and_doors :: proc(t: ^testing.T) {
	g: Game
	init(&g, 3)
	press(&g, ' ')
	testing.expect_value(t, g.state, State.Command)
	press(&g, 'E') // a passage to 6
	testing.expect_value(t, g.ir, 6)
	testing.expect_value(t, g.pr, 1)
	press(&g, 'E') // a wall
	testing.expect_value(t, g.state, State.Search)
	press(&g, 'Y') // nothing to find
	testing.expect_value(t, g.state, State.Command)
	press(&g, 'W')
	testing.expect_value(t, g.ir, 1)
	press(&g, 'N') // a door to 2
	testing.expect_value(t, g.state, State.Door)
	for g.state == .Door {press(&g, 'O')}
	testing.expect_value(t, g.state, State.Enter)
	testing.expect_value(t, g.ptr[1][0].key, u8('O'))
	press(&g, 'Y')
	testing.expect_value(t, g.ir, 2)
	testing.expect(t, g.tm > 0)
}

@(test)
a_fight_to_the_end :: proc(t: ^testing.T) {
	g: Game
	init(&g, 21)
	g.ir = 20 // the ghouls
	arrive(&g)
	testing.expect_value(t, g.state, State.Monster)
	g.pd = 100 // a hero, so the test ends
	g.pa = 100
	for g.state == .Monster {press(&g, 'F')}
	testing.expect_value(t, g.state, State.Command)
	testing.expect_value(t, g.mk, 1)
	testing.expect_value(t, g.pt, 40)
	testing.expect_value(t, g.rm[20], 0)
	// the orcs live in rooms 3 and 4: beaten once, gone from both
	g.ir = 3
	arrive(&g)
	for g.state == .Monster {press(&g, 'F')}
	g.ir = 4
	arrive(&g)
	testing.expect_value(t, g.state, State.Command)
	testing.expect_value(t, g.mk, 2)
}

@(test)
status_and_rest :: proc(t: ^testing.T) {
	g: Game
	init(&g, 5)
	press(&g, ' ')
	g.pa, g.pd = 5, 5
	press(&g, 'Q')
	testing.expect_value(t, g.state, State.Rest)
	press(&g, '9')
	testing.expect(t, g.pa > 5 && g.pa <= 10)
	testing.expect_value(t, g.tm, 540)
	testing.expect_value(t, g.state, State.Quit_Ask) // at the entrance
	press(&g, 'Y')
	testing.expect_value(t, g.state, State.Quit)
	testing.expect_value(t, strength(3), "WEAK")
	testing.expect_value(t, wounds(7), "SLIGHTLY")
}
