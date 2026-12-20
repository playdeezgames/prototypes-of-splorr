package tug_of_war

// Tug of War. After "Tug O' War" by J. R. Duchek (SoftSide, October 1979). From the listing:
// the rope is SET along row 23 of the 128 by 48 grid with its centre mark a gap at W, starting
// at 63 (lines 40 and 60); dotted lines at x 9 and 118 (line 50). The left player has Q, W and
// E, the right P, O and I; one of each is shown at the top as the key to press (lines 70 to
// 200), and both are drawn again after every key pressed (line 340). The right key pulls the
// mark two points your way; a wrong one of your three gives the tug to your opponent (lines 300
// to 315). The mark at 9 or less wins for the left, at 118 or more for the right (lines 320 and
// 330); the tugs won are counted (line 600).
// New here: a computer puller for the right side at three speeds.
// Pure rules: no platform imports.

START :: 63
LEFT_LINE :: 9
RIGHT_LINE :: 118
PULL :: 2

LEFT_KEYS := [3]u8{'Q', 'W', 'E'}
RIGHT_KEYS := [3]u8{'P', 'O', 'I'}

Opponent :: enum {
	Friend,
	Puller, // slow
	Hauler,
	Champion, // fast
}

// Milliseconds between the computer's presses, and how often it hits a wrong key (in 100).
SPEED := [Opponent]f32 {
	.Friend   = 0,
	.Puller   = 420,
	.Hauler   = 300,
	.Champion = 210,
}
WRONG := [Opponent]int {
	.Friend   = 0,
	.Puller   = 12,
	.Hauler   = 8,
	.Champion = 5,
}

Tug :: struct {
	w:      int, // the centre mark
	key:    [2]u8, // B$ and C$
	winner: int, // -1 while the tug is on
	wins:   [2]int, // M and N
	rng:    u64,
}

next_random :: proc(t: ^Tug) -> f32 {
	x := t.rng
	x ~= x << 13
	x ~= x >> 7
	x ~= x << 17
	t.rng = x
	return f32(x >> 40) / f32(1 << 24)
}

rand_int :: proc(t: ^Tug, n: int) -> int {
	return min(n - 1, int(next_random(t) * f32(n)))
}

init :: proc(t: ^Tug, seed: u64) {
	t^ = {}
	t.rng = seed | 1
	for _ in 0 ..< 4 {next_random(t)}
	new_tug(t)
}

// Line 40 onwards: a fresh rope, the tally kept.
new_tug :: proc(t: ^Tug) {
	t.w = START
	t.winner = -1
	reroll(t)
}

// Lines 70 to 130.
reroll :: proc(t: ^Tug) {
	t.key[0] = LEFT_KEYS[rand_int(t, 3)]
	t.key[1] = RIGHT_KEYS[rand_int(t, 3)]
}

side_of :: proc(k: u8) -> int {
	for c in LEFT_KEYS {if c == k {return 0}}
	for c in RIGHT_KEYS {if c == k {return 1}}
	return -1
}

// One key (upper case). Lines 300 to 340: the mark moves, a win is checked, both keys are drawn
// again whatever was pressed. Returns the side the mark moved towards, or -1.
press :: proc(t: ^Tug, k: u8) -> int {
	if t.winner >= 0 {return -1}
	moved := -1
	s := side_of(k)
	if s >= 0 {
		right := k == t.key[s]
		// the left pulls the mark down, the right pulls it up; a wrong key pulls for the other
		towards := right ? s : 1 - s
		t.w += towards == 0 ? -PULL : PULL
		moved = towards
	}
	if t.w <= LEFT_LINE {
		t.winner = 0
		t.wins[0] += 1
	} else if t.w >= RIGHT_LINE {
		t.winner = 1
		t.wins[1] += 1
	}
	reroll(t)
	return moved
}

// The computer's key for its side: usually the one shown.
computer_key :: proc(t: ^Tug, o: Opponent, side: int) -> u8 {
	keys := side == 0 ? LEFT_KEYS : RIGHT_KEYS
	if rand_int(t, 100) < WRONG[o] {
		for {
			k := keys[rand_int(t, 3)]
			if k != t.key[side] {return k}
		}
	}
	return t.key[side]
}
