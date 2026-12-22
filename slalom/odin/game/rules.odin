package slalom

// Slalom. After "Slalom" by Denslo Hamlin (SoftSide, December 1979; its title screen says "Ski
// Challenge"). From the listing: three set courses of sixteen or fifteen gates (lines 410 to 550), one
// pole a row at most; seven headings from hard left to hard right; B, the delay of a row, which
// falls when the skis point downhill and rises when they turn (lines 4000 to 4690); speed
// 2700/(B+40) mph; poles hit as lines 600 to 690 test them; running off the side is a tree (line
// 55); injuries by speed and luck (lines 6000 to 6270); the clock of 12000 to the minute and the
// ratings (lines 8005 to 8250).
// New here: gates are watched. The listing never notices a missed gate (line 8060 jokes about it);
// here each one missed adds ten seconds and
// takes a class off the rating, or skiing straight down would pay. Turns pressed during a row are all kept.
// Pure rules: no platform imports.

Course :: enum {
	Slalom,
	Giant,
	Downhill,
}

ROWS :: 153 // X(0) to X(152)
LAST_ROW :: 150
MAX_GATES :: 16
CLOCK :: 12000 // T, to the minute
MISS_SECONDS :: 10
MISS_T :: MISS_SECONDS * CLOCK / 60
FOOT :: 2 // the skier's feet are on text row 2
HEAD_STRAIGHT :: 4

Pole :: struct {
	row, col: int,
}

// A gate runs from the '\' pole (ski below it) to the up-arrow pole (ski above it).
Gate :: struct {
	a, b: Pole,
}

GATES_N := [Course]int{.Slalom = 16, .Giant = 15, .Downhill = 16}

COURSES := [Course][MAX_GATES]Gate {
	.Slalom = {
		{{8, 56}, {10, 43}}, {{20, 35}, {21, 23}}, {{29, 29}, {33, 23}}, {{40, 45}, {45, 45}},
		{{46, 45}, {52, 45}}, {{57, 34}, {59, 24}}, {{63, 37}, {69, 47}}, {{71, 39}, {76, 39}},
		{{78, 42}, {82, 41}}, {{90, 20}, {92, 34}}, {{100, 31}, {101, 43}}, {{107, 29}, {112, 33}},
		{{120, 36}, {126, 48}}, {{127, 49}, {134, 51}}, {{136, 51}, {145, 54}}, {{151, 37}, {152, 51}},
	},
	.Giant = {
		{{8, 10}, {10, 24}}, {{21, 31}, {22, 45}}, {{29, 28}, {32, 16}}, {{40, 43}, {42, 55}},
		{{47, 46}, {53, 48}}, {{54, 49}, {59, 49}}, {{67, 39}, {68, 25}}, {{74, 36}, {77, 46}},
		{{86, 27}, {87, 12}}, {{93, 23}, {94, 36}}, {{101, 15}, {106, 10}}, {{107, 10}, {113, 10}},
		{{122, 22}, {123, 38}}, {{134, 34}, {136, 47}}, {{151, 31}, {152, 17}}, {},
	},
	.Downhill = {
		{{11, 23}, {12, 37}}, {{22, 54}, {23, 36}}, {{29, 63}, {32, 54}}, {{38, 46}, {39, 58}},
		{{45, 28}, {47, 43}}, {{53, 26}, {54, 38}}, {{60, 16}, {62, 32}}, {{68, 21}, {69, 38}},
		{{75, 15}, {76, 29}}, {{85, 5}, {88, 22}}, {{93, 9}, {99, 7}}, {{100, 7}, {106, 12}},
		{{114, 15}, {115, 33}}, {{123, 25}, {124, 43}}, {{134, 50}, {137, 33}}, {{151, 22}, {152, 42}},
	},
}

Phase :: enum {
	Skiing,
	Crashed,
	Finished,
}

Thing :: enum {
	Pole,
	Tree,
}

Injury :: enum {
	None,
	Minor,
	Concussion,
	Leg,
	Legs,
	Skull,
	Neck,
	Deceased,
}

INJURY_TEXT := [Injury]string {
	.None       = "NONE",
	.Minor      = "MINOR INJURIES",
	.Concussion = "CONCUSSION",
	.Leg        = "BROKEN LEG",
	.Legs       = "MULTIPLE FRACTURES OF THE LEGS",
	.Skull      = "FRACTURED SKULL AND BROKEN LEG. CONDITION: SERIOUS",
	.Neck       = "BROKEN NECK AND LEG FRACTURES. CONDITION: CRITICAL",
	.Deceased   = "",
}

Run :: struct {
	course:   Course,
	phase:    Phase,
	x:        [ROWS + 16]i8, // the listing's X(): minus for '\', plus for the arrow
	a, k, b:  int, // A across (0 to 127), K down the hill, B the delay
	pa, pk:   int, // where the last row started, for drawing between rows
	heading:  int, // A1, 1 hard left to 7 hard right
	aim:      int, // the heading the next row will use
	t:        int, // T without the misses
	gate:     int, // the next gate
	through:  bool, // already through it, still beside it
	passed:   int,
	missed:   int,
	hit:      Thing,
	injury:   Injury,
	mph:      int,
	rng:      u64,
}

next_random :: proc(r: ^Run) -> f32 {
	x := r.rng
	x ~= x << 13
	x ~= x >> 7
	x ~= x << 17
	r.rng = x
	return f32(x >> 40) / f32(1 << 24)
}

start :: proc(r: ^Run, course: Course, seed: u64) {
	r^ = {
		course  = course,
		a       = 64,
		pa      = 64,
		b       = 400,
		heading = HEAD_STRAIGHT,
		aim     = HEAD_STRAIGHT,
		rng     = seed | 1,
	}
	for _ in 0 ..< 4 {next_random(r)}
	for i in 0 ..< GATES_N[course] {
		g := COURSES[course][i]
		r.x[g.a.row] = i8(-g.a.col)
		r.x[g.b.row] = i8(g.b.col)
	}
}

turn :: proc(r: ^Run, d: int) {
	r.aim = clamp(r.aim + d, 1, 7)
}

speed :: proc(r: ^Run) -> int {return 2700 / (r.b + 40)}
row_seconds :: proc(r: ^Run) -> f32 {return f32(r.b + 40) * 60 / CLOCK}
total :: proc(r: ^Run) -> int {return r.t + r.missed * MISS_T}

// The skier's lit points for a heading, as offsets from A across and rows down (lines 1000 to 2260).
Point :: [2]int
points :: proc(heading: int, buf: ^[32]Point) -> []Point {
	n := 0
	put :: proc(buf: ^[32]Point, n: ^int, x, y: int) {
		buf[n^] = {x, y}
		n^ += 1
	}
	m := heading > 4 ? -1 : 1 // the right-hand headings mirror the left
	switch heading {
	case 4:
		for i in 2 ..= 9 {put(buf, &n, 0, i)}
		for i in 1 ..= 3 {
			put(buf, &n, -1, i + 2); put(buf, &n, 1, i + 2)
			put(buf, &n, -1 - i, i + 2); put(buf, &n, 1 + i, i + 2)
		}
	case 3, 5:
		for i in -3 ..= 3 {put(buf, &n, m * i, 6 - i)}
		put(buf, &n, -m, 5); put(buf, &n, -2 * m, 4); put(buf, &n, 0, 2)
		for i in 1 ..= 3 {put(buf, &n, -3 * m, 1 + i); put(buf, &n, -m, i); put(buf, &n, -2 * m, i)}
	case 2, 6:
		for i in 0 ..= 5 {put(buf, &n, m * (5 - 2 * i), i + 3); put(buf, &n, m * (6 - 2 * i), i + 3)}
		put(buf, &n, 0, 6); put(buf, &n, -m, 6); put(buf, &n, -2 * m, 5); put(buf, &n, -3 * m, 5)
		put(buf, &n, -5 * m, 6); put(buf, &n, -5 * m, 5)
		for i in 1 ..= 6 {put(buf, &n, m * (-i - 1), 4)}
	case 1, 7:
		for i in 2 ..= 6 {put(buf, &n, 0, i)}
		for i in -5 ..= 6 {put(buf, &n, m * i, 6)}
		put(buf, &n, m, 5); put(buf, &n, m, 3); put(buf, &n, -m, 2); put(buf, &n, -m, 1); put(buf, &n, -m, 4)
	}
	return buf[:n]
}

@(private)
pole_at :: proc(r: ^Run, row, col: int) -> bool {
	if row < 0 || row >= ROWS {return false}
	return r.x[row] != 0 && abs(int(r.x[row])) == col
}

// Lines 600 to 690.
hits_pole :: proc(r: ^Run) -> bool {
	c := r.a / 2
	if pole_at(r, r.k + 2, c) {return true}
	switch r.heading {
	case 2:
		return pole_at(r, r.k + 2, c - 1)
	case 3:
		return pole_at(r, r.k + 3, c - 1)
	case 4:
		return pole_at(r, r.k + 3, c)
	case 5:
		return pole_at(r, r.k + 3, c + 1)
	case 6:
		return pole_at(r, r.k + 2, c + 1)
	}
	return false
}

@(private)
crash :: proc(r: ^Run, thing: Thing) {
	r.phase = .Crashed
	r.hit = thing
	m := 2700 / (r.b + 40)
	r.mph = m
	ax := next_random(r) * f32(m * m) * (thing == .Tree ? 5 : 1)
	switch {
	case ax > 3375:
		r.injury = .Deceased
	case ax < 250:
		r.injury = .None
	case ax < 600:
		r.injury = .Minor
	case ax < 800:
		r.injury = .Concussion
	case ax < 1200:
		r.injury = .Leg
	case ax < 2000:
		r.injury = .Legs
	case ax < 2500:
		r.injury = .Skull
	case:
		r.injury = .Neck
	}
}

// One row's end: the clock, the poles, then the next heading and the move it makes.
advance :: proc(r: ^Run) {
	if r.phase != .Skiing {return}
	r.t += r.b + 40
	if hits_pole(r) {crash(r, .Pole); return}
	if r.k > LAST_ROW {r.phase = .Finished; return}
	r.heading = r.aim
	r.pa = r.a
	r.pk = r.k
	b := r.b
	side := r.heading < 4 ? -1 : 1
	switch r.heading {
	case 4:
		b = b < 20 ? b * 10 / 18 : b > 100 ? b - 22 : b - 13
		r.k += 1
	case 3, 5:
		b = b < 20 ? 10 : b > 100 ? b - 20 : b - 9
		r.a += 2 * side
		r.k += 1
	case 2, 6:
		b = b < 40 ? b + 20 : b < 85 ? b + 12 : b - 5
		r.a += 4 * side
		r.k += 1
	case 1, 7:
		b = min(b * 14 / 10 + 40, 400)
		if b < 100 {r.k += 1; b += 20} // skidding on a row
		r.a += 6 * side
	}
	r.b = b
	watch_gates(r)
	buf: [32]Point
	for p in points(r.heading, &buf) {
		if r.a + p[0] < 0 || r.a + p[0] > 127 {crash(r, .Tree); return}
	}
}

@(private)
cross :: proc(o, a, b: [2]int) -> int {
	return (a[0] - o[0]) * (b[1] - o[1]) - (a[1] - o[1]) * (b[0] - o[0])
}

@(private)
segments_meet :: proc(p, q, a, b: [2]int) -> bool {
	d1, d2 := cross(a, b, p), cross(a, b, q)
	d3, d4 := cross(p, q, a), cross(p, q, b)
	if d1 == 0 && d2 == 0 {return false} // skiing along the line of the poles
	return (d1 <= 0) != (d2 <= 0) || d1 == 0 || d2 == 0 ? (min(d1, d2) <= 0 && max(d1, d2) >= 0 && min(d3, d4) <= 0 && max(d3, d4) >= 0) : false
}

// Did the feet cross the line between the next gate's poles? Below both without crossing is a miss.
@(private)
watch_gates :: proc(r: ^Run) {
	p := [2]int{r.pa, r.pk + FOOT}
	q := [2]int{r.a, r.k + FOOT}
	for r.gate < GATES_N[r.course] {
		g := COURSES[r.course][r.gate]
		if !r.through && segments_meet(p, q, {g.a.col * 2, g.a.row}, {g.b.col * 2, g.b.row}) {
			r.through = true
			r.passed += 1
		}
		if q[1] <= max(g.a.row, g.b.row) {return}
		if !r.through {r.missed += 1}
		r.through = false
		r.gate += 1
	}
}

Rating :: enum {
	Amateur,
	C,
	B,
	A,
	AA,
	Professional,
}

// Lines 8011 to 8250 on the time, with the misses added, then a class lower for each miss.
rating :: proc(r: ^Run) -> Rating {
	return Rating(max(0, int(time_rating(r)) - r.missed))
}

@(private)
time_rating :: proc(r: ^Run) -> Rating {
	t := total(r)
	if r.course == .Downhill {
		switch {
		case t < 9950:
			return .Professional
		case t < 11000:
			return .AA
		case t < 12000:
			return .A
		case t < 14000:
			return .B
		case t < 16000:
			return .C
		}
		return .Amateur
	}
	switch {
	case t < CLOCK:
		return .Professional
	case t <= CLOCK * 5 / 4:
		return .AA
	case t < CLOCK * 3 / 2:
		return .A
	case t < CLOCK * 2:
		return .B
	case t < CLOCK * 3:
		return .C
	}
	return .Amateur
}
