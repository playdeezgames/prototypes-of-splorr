package microdrafter

// Microdrafter, after Jon Voskuil's program for the Apple (SoftSide, July 1981). A sheet of dots and three ways to
// mark it: a compass, a straightedge and freehand, with the numbers shown so that a drawing can be exact. Lengths are
// dots, angles are degrees from the horizontal, and 0,0 is the bottom left corner, as in the listing. New here: a
// fill, a snap, undo, two more colours and four sheets that keep themselves.

import "core:math"

WIDE :: 252
HIGH :: 184
COLORS :: 8
UNDOS :: 24
SNAP_ANGLE :: 15
SNAP_LENGTH :: 5

Sheet :: [HIGH][WIDE]u8 // row 0 is the top
Spot :: struct {x, y: f32} // y upward from the bottom

Board :: struct {
	sheet: Sheet,
	old:   [UNDOS]Sheet,
	kept:  int, // how many undos there are
	top:   int, // where the next goes
}

// Call before a mark that can be undone.
keep :: proc(b: ^Board) {
	b.old[b.top] = b.sheet
	b.top = (b.top + 1) % UNDOS
	b.kept = min(b.kept + 1, UNDOS)
}

// Back to the last sheet that was any different.
undo :: proc(b: ^Board) -> bool {
	for b.kept > 0 {
		b.top = (b.top + UNDOS - 1) % UNDOS
		b.kept -= 1
		if b.sheet != b.old[b.top] {
			b.sheet = b.old[b.top]
			return true
		}
	}
	return false
}

dot :: proc(b: ^Board, x, y: int, c: u8) {
	if x < 0 || y < 0 || x >= WIDE || y >= HIGH {return}
	b.sheet[HIGH - 1 - y][x] = c
}

at :: proc(b: ^Board, x, y: int) -> u8 {
	if x < 0 || y < 0 || x >= WIDE || y >= HIGH {return 255}
	return b.sheet[HIGH - 1 - y][x]
}

near :: proc(v: f32) -> int {return int(math.floor(v + 0.5))}

line :: proc(b: ^Board, p, q: Spot, c: u8) {
	x, y, x1, y1 := near(p.x), near(p.y), near(q.x), near(q.y)
	dx, dy := abs(x1 - x), -abs(y1 - y)
	sx, sy := x < x1 ? 1 : -1, y < y1 ? 1 : -1
	err := dx + dy
	for {
		dot(b, x, y, c)
		if x == x1 && y == y1 {return}
		e := 2 * err
		if e >= dy {err += dy; x += sx}
		if e <= dx {err += dx; y += sy}
	}
}

// Degrees to a place on the compass's circle.
swung :: proc(center: Spot, r, a: f32) -> Spot {
	return {center.x + r * math.cos(a * math.PI / 180), center.y + r * math.sin(a * math.PI / 180)}
}

// The compass going from one setting to another the short way round: an arc, a spoke, or a piece of a spiral.
sweep :: proc(b: ^Board, center: Spot, r0, a0, r1, a1: f32, c: u8) {
	d := turn(a0, a1)
	n := max(int(abs(d) * max(r0, r1) / 90), int(abs(r1 - r0) / 2), 1)
	last := swung(center, r0, a0)
	for i in 1 ..= n {
		k := f32(i) / f32(n)
		next := swung(center, r0 + (r1 - r0) * k, a0 + d * k)
		line(b, last, next, c)
		last = next
	}
}

circle :: proc(b: ^Board, center: Spot, r: f32, c: u8) {
	n := max(int(r * 4), 8)
	last := swung(center, r, 0)
	for i in 1 ..= n {
		next := swung(center, r, 360 * f32(i) / f32(n))
		line(b, last, next, c)
		last = next
	}
}

// From one angle to another the short way, -180 to 180.
turn :: proc(a, b: f32) -> f32 {
	d := math.mod(b - a, 360)
	if d > 180 {d -= 360}
	if d <= -180 {d += 360}
	return d
}

// Length and angle from one spot to another; the angle is 0 up to 360.
measure :: proc(p, q: Spot) -> (length, angle: f32) {
	dx, dy := q.x - p.x, q.y - p.y
	length = math.sqrt(dx * dx + dy * dy)
	if length < 0.001 {return 0, 0}
	angle = math.atan2(dy, dx) * 180 / math.PI
	if angle < 0 {angle += 360}
	return
}

snapped :: proc(length, angle: f32) -> (l, a: f32) {
	l = math.floor(length / SNAP_LENGTH + 0.5) * SNAP_LENGTH
	a = math.mod(math.floor(angle / SNAP_ANGLE + 0.5) * SNAP_ANGLE, 360)
	return
}

// Pours a colour into everything joined to x, y that has its colour.
@(private)
stack: [WIDE * HIGH * 2]i32

fill :: proc(b: ^Board, x, y: int, c: u8) -> (dots: int) {
	was := at(b, x, y)
	if was == 255 || was == c {return 0}
	n := 1
	stack[0] = i32(y * WIDE + x)
	dot(b, x, y, c)
	for n > 0 {
		n -= 1
		px, py := int(stack[n]) % WIDE, int(stack[n]) / WIDE
		dots += 1
		for d in ([4][2]int{{1, 0}, {-1, 0}, {0, 1}, {0, -1}}) {
			qx, qy := px + d.x, py + d.y
			if at(b, qx, qy) == was {
				dot(b, qx, qy, c)
				stack[n] = i32(qy * WIDE + qx)
				n += 1
			}
		}
	}
	return
}

// A sheet as text for the browser to keep: a letter for the colour, then how many dots of it, row after row.
MOST :: WIDE * HIGH * 2

pack :: proc(s: ^Sheet, out: []u8) -> int {
	n, i := 0, 0
	all := WIDE * HIGH
	for i < all {
		c := s[i / WIDE][i % WIDE]
		run := 1
		for i + run < all && s[(i + run) / WIDE][(i + run) % WIDE] == c {run += 1}
		out[n] = 'A' + c
		n += 1
		if run > 1 {
			digits: [8]u8
			k := 0
			for r := run; r > 0; r /= 10 {digits[k] = '0' + u8(r % 10); k += 1}
			for k > 0 {k -= 1; out[n] = digits[k]; n += 1}
		}
		i += run
	}
	return n
}

unpack :: proc(s: ^Sheet, text: string) -> bool {
	i, p := 0, 0
	all := WIDE * HIGH
	for p < len(text) {
		c := text[p]
		if c < 'A' || c >= 'A' + COLORS {return false}
		p += 1
		run := 0
		for p < len(text) && text[p] >= '0' && text[p] <= '9' && run < all {run = run * 10 + int(text[p] - '0'); p += 1}
		if run == 0 {run = 1}
		if i + run > all {return false}
		for _ in 0 ..< run {s[i / WIDE][i % WIDE] = c - 'A'; i += 1}
	}
	return i == all
}
