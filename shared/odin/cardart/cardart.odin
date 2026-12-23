#+build js
package cardart

// Draws the cards of proto:cards.

import "proto:cards"
import "proto:gfx"

FACE :: 0xf4f0e4
FACE_DIM :: 0x9a968a
EDGE :: 0x6a6458
RED :: 0xc8281e
INK :: 0x101418
BACK :: 0x8a2430
BACK_LIT :: 0xc85a5a

Size :: enum {
	Small, // 40 by 52
	Big, // 60 by 80
}
WIDE := [Size]int{.Small = 40, .Big = 60}
TALL := [Size]int{.Small = 52, .Big = 80}

@(private)
ART := [4][7]string { // spades, hearts, diamonds, clubs
	{"...#...", "..###..", ".#####.", "#######", "#######", "..#.#..", "..###.."},
	{".##.##.", "#######", "#######", ".#####.", "..###..", "...#...", "......."},
	{"...#...", "..###..", ".#####.", "#######", ".#####.", "..###..", "...#..."},
	{"..###..", "..###..", "#######", "#######", "#.#.#.#", "...#...", "..###.."},
}

pip :: proc(s, x, y, k: int, col: u32) {
	for row, j in ART[s] {
		for i in 0 ..< len(row) {if row[i] == '#' {gfx.rect(x + i * k, y + j * k, k, k, col)}}
	}
}

face :: proc(c: cards.Card, x, y: int, size := Size.Small, dim := false) {
	w, h := WIDE[size], TALL[size]
	s := cards.suit(c)
	col: u32 = s == 1 || s == 2 ? RED : INK
	gfx.rect(x, y, w, h, dim ? FACE_DIM : FACE)
	gfx.frame(x, y, w, h, EDGE)
	r := cards.RANKS[cards.rank(c)]
	if size == .Small {
		gfx.text(x + 4, y + 5, r, col, 2)
		pip(s, x + w - 19, y + h - 21, 2, col)
	} else {
		gfx.text(x + 5, y + 6, r, col, 3)
		pip(s, x + w - 33, y + h - 34, 4, col)
	}
}

back :: proc(x, y: int, size := Size.Small) {
	w, h := WIDE[size], TALL[size]
	gfx.rect(x, y, w, h, BACK)
	gfx.frame(x, y, w, h, FACE)
	for j := y + 4; j < y + h - 4; j += 4 {
		for i := x + 4 + (j / 4) % 2 * 2; i < x + w - 4; i += 4 {gfx.rect(i, j, 2, 2, BACK_LIT)}
	}
}
