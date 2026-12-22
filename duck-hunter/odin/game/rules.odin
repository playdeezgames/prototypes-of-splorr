package game

// Duck Hunter, after Dan Lubarsky's listing (SoftSide, January 1980): ducks fly over from the
// right at one of ten heights, and the gun is set down for you in one of five places, each with
// its own slant. The only thing to choose is when to fire. Twenty-five shots.
//
// The Pond is the listing: the shot is judged the moment it is fired. Two harder grounds are
// added: ducks at different speeds (the Marsh), and shot that takes time to get there, so that you
// must lead the duck (Open Sky). As printed a duck let go by costs nothing.

import "core:math"

SHOTS :: 25
ROWS :: 10 // duck heights
FLIGHT :: 58 // steps across
STEPS_A_SECOND :: 16.0
SHOT_SPEED :: 110.0 // pixels up a second, Open Sky

Ground :: enum {
	Pond,
	Marsh,
	Open_Sky,
}

Hunt :: struct {
	ground: Ground,
	gun:    int, // 1 to 5
	row:    int, // the duck's line, 1 to 10
	q:      f32, // how far it has flown, in characters
	speed:  f32, // times the listing's
	shots:  int,
	hits:   int,
	rng:    u64,
}

next :: proc(h: ^Hunt) -> u64 {
	h.rng ~= h.rng << 13
	h.rng ~= h.rng >> 7
	h.rng ~= h.rng << 17
	return h.rng >> 11
}

start :: proc(h: ^Hunt, ground: Ground, seed: u64) {
	h^ = {ground = ground, rng = seed | 1}
	for _ in 0 ..< 8 {next(h)}
	new_duck(h)
}

// The added grounds bring their ducks in from off the screen, so that there is time to lead them.
entry :: proc(g: Ground) -> f32 {return g == .Pond ? 0 : -14}

SPEEDS := [5]f32{0.7, 0.85, 1, 1.3, 1.7}

new_duck :: proc(h: ^Hunt) {
	h.gun = int(next(h) % 5) + 1
	h.row = int(next(h) % ROWS) + 1
	h.q = entry(h.ground)
	h.speed = h.ground == .Pond ? 1 : SPEEDS[next(h) % 5]
}

// Where each gun's line crosses a height, in pixels (128 by 48): the remarks in lines 1115 to 1635.
aim :: proc(gun: int, y: f32) -> f32 {
	switch gun {
	case 1:
		return 47 - y
	case 2:
		return 115 - 2 * y
	case 3:
		return 64
	case 4:
		return 2 * y + 12
	}
	return y + 80
}

duck_y :: proc(h: ^Hunt) -> f32 {return f32(3 * h.row - 2)}

// The duck's left edge in pixels, a character at a time.
duck_x :: proc(h: ^Hunt) -> int {return (58 - int(math.floor(h.q))) * 2}

flap :: proc(h: ^Hunt) -> bool {return int(math.floor(h.q)) & 1 == 1}

// The pixels lit through the middle of the two wing beats (lines 9030 and 9040).
BODY := [2][12]u8{{1, 0, 1, 1, 1, 1, 1, 1, 1, 0, 1, 0}, {0, 1, 0, 1, 1, 1, 1, 1, 1, 1, 0, 1}}

struck :: proc(h: ^Hunt) -> bool {
	i := int(aim(h.gun, duck_y(h))) - duck_x(h)
	return i >= 0 && i < 12 && BODY[flap(h) ? 1 : 0][i] != 0
}

// Flies on. True when it has gone.
fly :: proc(h: ^Hunt, seconds: f32) -> bool {
	h.q += seconds * STEPS_A_SECOND * h.speed
	return h.q >= FLIGHT
}

// Seconds for the shot to reach the duck's height; nothing on the first two grounds.
travel :: proc(h: ^Hunt) -> f32 {return h.ground == .Open_Sky ? (47 - duck_y(h)) / SHOT_SPEED : 0}

out_of_shots :: proc(h: ^Hunt) -> bool {return h.shots >= SHOTS}

fire :: proc(h: ^Hunt) -> bool {
	if out_of_shots(h) {return false}
	h.shots += 1
	return true
}
