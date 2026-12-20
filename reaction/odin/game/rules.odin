package reaction

// Reaction. After "Reaction Time" by Chris Freund (SoftSide, October 1979). From the listing:
// a timed reaction (line 10 waits RND(500)+500 turns of a FOR loop, a key pressed during the
// wait is "TOO EARLY"; line 25 shows GO!!, line 30 counts up to 10000 turns until a key, line 50
// prints the count times .005365 as ##.## SECONDS) or a competition (one player on Z, the
// other on /, the first key after GO!! wins, lines 241 to 244). The article calibrates a loop
// turn at about .005 seconds; here a turn is exactly 5.365 milliseconds of real time.
// New here: the best time and the average of the last five, kept; a running score for the
// competition; who jumped the gun is named.
// Pure rules: no platform imports.

LOOP_MS :: 5.365 // line 50's constant, in milliseconds a loop turn
WAIT_MIN :: 501 // line 10: FOR X=1 TO RND(500)+500
WAIT_MAX :: 1000
TIMEOUT :: 10000 // line 30

Mode :: enum {
	Timed,
	Race,
}

Rng :: struct {
	s: u64,
}

seed :: proc(r: ^Rng, s: u64) {
	r.s = s | 1
	for _ in 0 ..< 4 {next(r)}
}

next :: proc(r: ^Rng) -> f64 {
	x := r.s
	x ~= x << 13
	x ~= x >> 7
	x ~= x << 17
	r.s = x
	return f64(x >> 11) / f64(u64(1) << 53)
}

// The hidden wait before GO!!, in milliseconds.
wait_ms :: proc(r: ^Rng) -> f64 {
	turns := WAIT_MIN + min(WAIT_MAX - WAIT_MIN, int(next(r) * f64(WAIT_MAX - WAIT_MIN + 1)))
	return f64(turns) * LOOP_MS
}

// Milliseconds after GO!! to the loop count line 30 would have reached (capped at 10000).
turns_for :: proc(ms: f64) -> int {
	t := int(ms / LOOP_MS) + 1
	return clamp(t, 1, TIMEOUT)
}

// Line 50's figure, in hundredths of a second (USING "##.##" rounds).
hundredths :: proc(turns: int) -> int {
	return int(f64(turns) * LOOP_MS / 10 + 0.5)
}

timed_out :: proc(ms: f64) -> bool {
	return ms >= TIMEOUT * LOOP_MS
}

// "##.##" from hundredths.
format :: proc(h: int, buf: []u8) -> string {
	n := clamp(h, 0, 9999)
	whole := n / 100
	frac := n % 100
	i := 0
	if whole >= 10 {buf[i] = u8('0' + whole / 10)} else {buf[i] = ' '}
	i += 1
	buf[i] = u8('0' + whole % 10); i += 1
	buf[i] = '.'; i += 1
	buf[i] = u8('0' + frac / 10); i += 1
	buf[i] = u8('0' + frac % 10); i += 1
	return string(buf[:i])
}

// The last five timed results, and the best ever (hundredths; 0 = none).
History :: struct {
	last:  [5]int,
	count: int,
	best:  int,
}

record :: proc(h: ^History, hs: int) {
	for i := len(h.last) - 1; i > 0; i -= 1 {h.last[i] = h.last[i - 1]}
	h.last[0] = hs
	h.count = min(h.count + 1, len(h.last))
	if h.best == 0 || hs < h.best {h.best = hs}
}

average :: proc(h: ^History) -> int {
	if h.count == 0 {return 0}
	s := 0
	for i in 0 ..< h.count {s += h.last[i]}
	return (s + h.count / 2) / h.count
}

// Competition keys (lines 243 and 244): 0 the left player, 1 the right, -1 neither.
race_side :: proc(key: int) -> int {
	switch key {
	case 'Z':
		return 0
	case '/':
		return 1
	}
	return -1
}
