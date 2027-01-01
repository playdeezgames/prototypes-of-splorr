#+build !js
package microdrafter

import "core:testing"

board: Board
other: Sheet
text: [MOST]u8

count :: proc(c: u8) -> (n: int) {
	for row in board.sheet {for d in row {n += int(d == c)}}
	return
}

@(test)
marks :: proc(t: ^testing.T) {
	board = {}
	line(&board, {0, 0}, {9, 0}, 1)
	testing.expect(t, count(1) == 10 && at(&board, 0, 0) == 1 && board.sheet[HIGH - 1][9] == 1)
	line(&board, {-50, -50}, {400, 400}, 2) // off the sheet is not an error
	testing.expect(t, at(&board, 100, 100) == 2)
	// a circle is closed: filling inside does not leak
	board = {}
	for r in 2 ..= 80 {
		board = {}
		circle(&board, {126, 92}, f32(r), 3)
		inside := fill(&board, 126, 92, 4)
		ideal := 3.1416 * f32(r * r)
		testing.expectf(t, f32(inside) < ideal * 1.15 + 8 && f32(inside) > ideal * 0.5 - 8, "radius %d holds %d", r, inside)
		testing.expect(t, at(&board, 0, 0) == 0)
	}
	// and so is one swung round by hand in steps
	board = {}
	for a := 0; a < 360; a += 30 {sweep(&board, {126, 92}, 50, f32(a), 50, f32(a + 30), 3)}
	testing.expect(t, fill(&board, 126, 92, 4) < 7900 && at(&board, 0, 0) == 0)
}

@(test)
measures :: proc(t: ^testing.T) {
	close :: proc(a, b: f32) -> bool {return abs(a - b) < 0.01}
	l, a := measure({10, 10}, {13, 14})
	testing.expect(t, close(l, 5) && close(a, 53.13))
	_, a = measure({10, 10}, {10, 5})
	testing.expect(t, close(a, 270))
	testing.expect(t, close(turn(350, 10), 20) && close(turn(10, 350), -20))
	l, a = snapped(23, 358)
	testing.expect(t, l == 25 && a == 0)
	p := swung({100, 50}, 20, 90)
	testing.expect(t, close(p.x, 100) && close(p.y, 70))
}

@(test)
keeping :: proc(t: ^testing.T) {
	board = {}
	testing.expect(t, !undo(&board))
	for i in 0 ..< 30 {keep(&board); line(&board, {0, f32(i)}, {20, f32(i)}, u8(1 + i % 7))}
	n := 0
	for undo(&board) {n += 1}
	testing.expect(t, n == UNDOS && at(&board, 5, 5) != 0 && at(&board, 5, 6) == 0)
	// packed and back, for an empty sheet, a drawing and the worst case
	for k in 0 ..< 3 {
		board = {}
		if k == 1 {circle(&board, {60, 60}, 40, 2); fill(&board, 60, 60, 5); line(&board, {0, 0}, {251, 183}, 7)}
		if k == 2 {for y in 0 ..< HIGH {for x in 0 ..< WIDE {dot(&board, x, y, u8((x * 7 + y * 3) % 8))}}}
		m := pack(&board.sheet, text[:])
		testing.expect(t, unpack(&other, string(text[:m])) && other == board.sheet)
		if k == 0 {testing.expect(t, string(text[:m]) == "A46368")}
	}
	testing.expect(t, !unpack(&other, "A5") && !unpack(&other, "Z46368") && !unpack(&other, "A46369") && !unpack(&other, ""))
}
