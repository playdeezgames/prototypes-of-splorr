package golf

import "core:math"

// Mini Golf, after Mitch Voth (SoftSide, February 1981). Nine holes with the walls of the listing: aim, and hit from
// 1 to 9. A TRS-80 dot is twice as high as wide, so y is doubled here and every slanted wall lies at 45 degrees.

HOLES :: 9
WALLS :: 18
BALL :: f32(1.6)
CUP :: f32(3)
WALL :: f32(1) // half its thickness
UNIT :: f32(20) // how far a stroke of 1 rolls
MOST :: 10 // strokes on a hole, then pick it up

Wall :: struct {a, b: [2]f32}
Hole :: struct {
	par:  int,
	cup:  [2]f32,
	wall: [dynamic; WALLS]Wall,
}

PAR := [HOLES]int{2, 2, 2, 3, 2, 3, 3, 3, 4}
CUPS := [HOLES][2]f32{{65, 27}, {95, 27}, {37, 81}, {89, 45}, {39, 45}, {61, 45}, {45, 75}, {65, 51}, {65, 51}}

// Dots as the listing SETs them: V is a column two dots wide, H a row, D a slant.
hole :: proc(n: int) -> (h: Hole) {
	V :: proc(h: ^Hole, x, y0, y1: f32) {append(&h.wall, Wall{{x + 1, 2 * y0 + 1}, {x + 1, 2 * y1 + 1}})}
	H :: proc(h: ^Hole, x0, x1, y: f32) {append(&h.wall, Wall{{x0 + 1, 2 * y + 1}, {x1, 2 * y + 1}})}
	D :: proc(h: ^Hole, x0, y0, x1, y1: f32) {append(&h.wall, Wall{{x0 + 0.5, 2 * y0 + 1}, {x1 + 0.5, 2 * y1 + 1}})}
	h.par, h.cup = PAR[n], CUPS[n]
	p := &h
	H(p, n == 2 ? 22 : n == 6 ? 30 : 50, 79, 44)
	switch n {
	case 0:
		H(p, 50, 79, 9); V(p, 50, 9, 44); V(p, 78, 9, 44)
	case 1:
		H(p, 72, 101, 9); H(p, 78, 101, 18); V(p, 50, 20, 44); V(p, 78, 18, 44); V(p, 100, 9, 18); D(p, 51, 20, 72, 9.5)
	case 2:
		H(p, 44, 57, 9); V(p, 22, 20, 44); V(p, 50, 18, 44); V(p, 78, 20, 44); D(p, 23, 19.5, 44, 9); D(p, 57, 9.5, 78, 19.5)
	case 3:
		H(p, 66, 101, 9); H(p, 94, 101, 37); H(p, 79, 98, 17); V(p, 50, 17, 44); V(p, 78, 17, 44); V(p, 98, 17, 29); V(p, 116, 17, 29)
		D(p, 51, 16.5, 66, 9); D(p, 101, 9.5, 116, 16.5); D(p, 79, 29.5, 94, 37); D(p, 101, 36.5, 116, 29.5)
	case 4:
		H(p, 41, 60, 9); H(p, 41, 50, 32); V(p, 22, 19, 22); V(p, 50, 32, 44); V(p, 78, 19, 44)
		D(p, 60, 9, 79, 18.5); D(p, 22, 18.5, 41, 9); D(p, 22, 22.5, 41, 32); D(p, 58, 23, 78, 33)
	case 5:
		H(p, 50, 112, 9); H(p, 79, 95, 32); V(p, 50, 9, 44); V(p, 78, 32, 44); V(p, 112, 9, 24); V(p, 70, 18, 23.5); V(p, 90, 9, 17)
		D(p, 51, 33, 70, 23.5); D(p, 94, 32, 112, 23.5)
	case 6:
		H(p, 29, 51, 30); H(p, 29, 51, 9); V(p, 8, 20, 33); V(p, 50, 30, 44); V(p, 78, 23, 44)
		D(p, 9, 33.5, 30, 44); D(p, 9, 20, 30, 9.5); D(p, 50, 9, 79, 23.5); D(p, 50, 16, 67, 24.5); D(p, 50, 24, 59, 28.5)
	case 7:
		H(p, 49, 80, 9); V(p, 32, 17.5, 25); V(p, 96, 17.5, 25); V(p, 50, 32.5, 44); V(p, 78, 32.5, 44); V(p, 56, 19, 26); V(p, 72, 19, 26)
		D(p, 33, 24.5, 50, 33); D(p, 33, 18, 50, 9.5); D(p, 79, 33, 96, 24.5); D(p, 79, 9.5, 96, 18)
		D(p, 56, 26, 64, 30); D(p, 65, 30, 73, 26); D(p, 52, 16, 57, 18.5); D(p, 72, 18.5, 77, 16)
	case 8:
		H(p, 34, 95, 9); H(p, 34, 51, 33); H(p, 78, 95, 33); V(p, 50, 33, 44); V(p, 78, 33, 44); V(p, 34, 9, 33); V(p, 94, 9, 33)
		D(p, 48, 23, 63, 30.5); D(p, 66, 30.5, 81, 23); D(p, 56, 21.5, 61, 19); D(p, 68, 19, 73, 21.5)
	}
	return
}

PLAYERS :: 4
Phase :: enum u8 {Aim, Roll, Holed, Done}
Event :: enum u8 {None, Bounce, In, Stop, Up}

Game :: struct {
	players: int,
	turn:    int,
	n:       int, // the hole
	hole:    Hole,
	ball:    [2]f32,
	dir:     [2]f32,
	left:    f32, // still to roll
	strokes: int,
	card:    [PLAYERS][HOLES]int, // strokes, 0 not played
	phase:   Phase,
	rng:     u64,
}

rnd :: proc(g: ^Game, n: int) -> int {
	g.rng ~= g.rng << 13
	g.rng ~= g.rng >> 7
	g.rng ~= g.rng << 17
	return int((g.rng >> 11) % u64(n))
}

start :: proc(g: ^Game, players: int, seed: u64) {
	g^ = {players = clamp(players, 1, PLAYERS), rng = seed | 1}
	for _ in 0 ..< 8 {rnd(g, 2)}
	g.hole = hole(0)
	tee(g)
}

tee :: proc(g: ^Game) {
	g.ball = {f32(55 + 2 * rnd(g, 11)), 83}
	g.strokes, g.left, g.phase = 0, 0, .Aim
}

hit :: proc(g: ^Game, angle: f32, power: int) -> bool {
	if g.phase != .Aim || power < 1 || power > 9 {return false}
	g.dir = {math.cos(angle), math.sin(angle)}
	g.left = f32(power) * UNIT
	g.strokes += 1
	g.phase = .Roll
	return true
}

speed :: proc(left: f32) -> f32 {return 16 + left * 1.7}

step :: proc(g: ^Game, dt: f32) -> (e: Event) {
	if g.phase != .Roll {return .None}
	go := speed(g.left) * dt
	for go > 0 {
		s := min(go, 0.4)
		go -= s
		b, cup := roll(&g.hole, &g.ball, &g.dir, &g.left, s)
		if cup {
			g.card[g.turn][g.n] = g.strokes
			g.phase = .Holed
			return .In
		}
		if b {e = .Bounce}
		if g.left <= 0 {
			g.phase = .Aim
			if g.strokes >= MOST {
				g.card[g.turn][g.n] = g.strokes
				g.phase = .Holed
				return .Up
			}
			return .Stop
		}
	}
	return
}

// One short move. A bounce takes as much off the stroke as a tap of 1 puts in, but never the last little bit.
roll :: proc(h: ^Hole, ball, dir: ^[2]f32, left: ^f32, s: f32) -> (bounced, cup: bool) {
	ball^ += dir^ * s
	left^ -= s
	for w in h.wall {
		d := w.b - w.a
		k := clamp(dot(ball^ - w.a, d) / dot(d, d), 0, 1)
		n := ball^ - (w.a + d * k)
		l := math.sqrt(dot(n, n))
		if l >= BALL + WALL || l == 0 {continue}
		n /= l
		ball^ += n * (BALL + WALL - l)
		if v := dot(dir^, n); v < 0 {
			dir^ -= n * (2 * v)
			left^ = max(left^ - UNIT, min(left^, 4))
			bounced = true
		}
	}
	c := h.cup - ball^
	cup = dot(c, c) < CUP * CUP
	return
}

dot :: proc(a, b: [2]f32) -> f32 {return a.x * b.x + a.y * b.y}

// Where a stroke would end, without playing it.
foresee :: proc(h: ^Hole, from: [2]f32, angle: f32, power: int) -> (at: [2]f32, cup: bool) {
	at = from
	dir := [2]f32{math.cos(angle), math.sin(angle)}
	left := f32(power) * UNIT
	for left > 0 {
		_, c := roll(h, &at, &dir, &left, 0.4)
		if c {return at, true}
	}
	return
}

// The next player on this hole, then the next hole.
next :: proc(g: ^Game) {
	if g.phase != .Holed {return}
	g.turn += 1
	if g.turn == g.players {
		g.turn = 0
		g.n += 1
		if g.n == HOLES {g.n, g.phase = HOLES - 1, .Done; return}
		g.hole = hole(g.n)
	}
	tee(g)
}

total :: proc(g: ^Game, p: int) -> (n, over: int) {
	for s, i in g.card[p] {if s > 0 {n += s; over += s - PAR[i]}}
	return
}
