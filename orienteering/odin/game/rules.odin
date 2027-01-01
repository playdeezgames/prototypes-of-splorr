package orienteering

// Orienteering, after Michael A. O'Keefe's "Orienteering at Jacque's Coulee" for the TRS-80 (SoftSide, May 1981).
// The listing's rules: a bearing, five speeds, 25 meters at a time, straying that grows with speed and fatigue, a
// pace for every kind of ground, and your exact place only beside something distinct. Its map was of a real park;
// every map here is made up from a number. Distances are meters, x to the east and y to the south.

import "core:math"

N :: 80 // cells a side
CELL :: 25
SIDE :: N * CELL
STRIDE :: 25
V :: [2]f32

Ground :: enum u8 {Woods, Meadow, Pine, Marsh, Thick, Boulders, Pond}
PACE := [Ground]f32{.Woods = 0.45, .Meadow = 0.4, .Pine = 0.5, .Marsh = 1, .Thick = 2.1, .Boulders = 0.55, .Pond = 4} // seconds a meter, flat out

Way :: enum u8 {Road, Path, Stream, Fence}
WAY_PACE := [Way]f32{.Road = 0.38, .Path = 0.4, .Stream = 0.5, .Fence = 0.45}

SLOW := [5]f32{1.8, 1.5, 1.29, 1.13, 1}
STRAY := [5]f32{2, 5, 12, 22, 35} // the most you can be off, in degrees, when fresh

Line :: struct {
	way: Way,
	pts: [56]V,
	n:   int,
}

Kind :: enum u8 {Building, Ruin, Boulder, Spring, Hilltop, Pond, Crossing}
Spot :: struct {
	kind: Kind,
	at:   V,
}

Control :: struct {
	at:     V,
	code:   [2]u8,
	listed: bool, // on your map; the rest belong to other people's courses
	got:    bool,
	value:  int,
}

Mode :: enum {Course, Score, Lost}
LIMIT :: 30 * 60 // seconds, for Score
PRAYER :: 180

Event :: enum {None, Fix, Control, Wrong, Crossed, Edge, Line_End, Planned, Done}

Game :: struct {
	mode:     Mode,
	number:   int, // the map's
	height:   [N + 1][N + 1]f32,
	ground:   [N][N]Ground,
	lines:    [8]Line,
	line_n:   int,
	spots:    [64]Spot,
	spot_n:   int,
	control:  [20]Control,
	control_n: int,
	listed:   int,
	start:    V,
	at:       V, // where you are
	mark:     V, // where you think you are
	known:    bool, // there is a mark at all
	bearing:  int,
	speed:    int, // 1 to 5
	plan:     f32, // meters left of the leg you measured; 0 for none
	sway:     f32, // how far off you are, -2 to 2
	tired:    f32,
	time:     f32,
	par:      f32,
	next:     int, // Course: the control to find
	score:    int,
	prayers:  int,
	follow:   int, // the line you run along, or -1
	along:    f32, // meters from its start
	heading:  f32, // 1 or -1 along it
	last_spot: int,
	last_control: int,
	crossed:  Way,
	over:     bool,
	trail:    [3000]V,
	trail_n:  int,
	rng:      u64,
}

roll :: proc(g: ^Game) -> f32 {
	g.rng ~= g.rng << 13; g.rng ~= g.rng >> 7; g.rng ~= g.rng << 17
	return f32((g.rng >> 11) % 1000003) / 1000003
}
between :: proc(g: ^Game, a, b: f32) -> f32 {return a + roll(g) * (b - a)}
pick :: proc(g: ^Game, n: int) -> int {return min(int(roll(g) * f32(n)), n - 1)}

dist :: proc(a, b: V) -> f32 {d := a - b; return math.sqrt(d.x * d.x + d.y * d.y)}
toward :: proc(bearing: f32) -> V {r := bearing * math.RAD_PER_DEG; return {math.sin(r), -math.cos(r)}}
bearing_of :: proc(d: V) -> f32 {
	b := math.atan2(d.x, -d.y) * math.DEG_PER_RAD
	return b < 0 ? b + 360 : b
}
turn :: proc(a, b: f32) -> f32 {d := abs(math.mod(a - b + 720, 360)); return min(d, 360 - d)}
inside :: proc(p: V, edge: f32 = 0) -> bool {return p.x >= edge && p.y >= edge && p.x <= SIDE - edge && p.y <= SIDE - edge}

altitude :: proc(g: ^Game, p: V) -> f32 {
	x, y := clamp(p.x / CELL, 0, N - 0.001), clamp(p.y / CELL, 0, N - 0.001)
	i, j := int(x), int(y)
	u, v := x - f32(i), y - f32(j)
	return (g.height[j][i] * (1 - u) + g.height[j][i + 1] * u) * (1 - v) + (g.height[j + 1][i] * (1 - u) + g.height[j + 1][i + 1] * u) * v
}

// Uphill, as rise over run.
slope :: proc(g: ^Game, p: V) -> V {
	D :: 20
	return {altitude(g, p + {D, 0}) - altitude(g, p - {D, 0}), altitude(g, p + {0, D}) - altitude(g, p - {0, D})} / (2 * D)
}
size :: proc(v: V) -> f32 {return math.sqrt(v.x * v.x + v.y * v.y)}

ground_at :: proc(g: ^Game, p: V) -> Ground {
	return g.ground[clamp(int(p.y / CELL), 0, N - 1)][clamp(int(p.x / CELL), 0, N - 1)]
}

// The line nearest to p: how far, which, and how far along it.
nearest :: proc(g: ^Game, p: V, only := -1) -> (d: f32, line: int, along: f32, way: V) {
	d, line = 1e9, -1
	for &l, k in g.lines[:g.line_n] {
		if only >= 0 && only != k {continue}
		run: f32
		for i in 0 ..< l.n - 1 {
			a, b := l.pts[i], l.pts[i + 1]
			s := b - a
			n := size(s)
			if n < 0.01 {continue}
			t := clamp(((p.x - a.x) * s.x + (p.y - a.y) * s.y) / (n * n), 0, 1)
			e := dist(p, a + s * t)
			if e < d {d, line, along, way = e, k, run + n * t, s / n}
			run += n
		}
	}
	return
}

point_on :: proc(l: ^Line, along: f32) -> (p: V, ended: bool) {
	left := along
	if left <= 0 {return l.pts[0], true}
	for i in 0 ..< l.n - 1 {
		n := dist(l.pts[i], l.pts[i + 1])
		if left <= n {return l.pts[i] + (l.pts[i + 1] - l.pts[i]) * (left / max(n, 0.01)), false}
		left -= n
	}
	return l.pts[l.n - 1], true
}

ON :: 13 // this near to a line is on it

// Seconds a meter at p, going along b, at full speed.
pace :: proc(g: ^Game, p: V, b: f32) -> f32 {
	d, k, _, _ := nearest(g, p)
	if d < ON {return WAY_PACE[g.lines[k].way]}
	s := PACE[ground_at(g, p)]
	up := slope(g, p)
	grade := size(up)
	if grade > 0.3 {return max(s, 0.8)}
	if grade > 0.08 && turn(b, bearing_of(up)) < 90 {s += 0.1 * (1 - turn(b, bearing_of(up)) / 90)}
	return s
}

// ---- making a map ----

meet :: proc(a, b, c, d: V) -> (p: V, t: f32, ok: bool) {
	r, s := b - a, d - c
	z := r.x * s.y - r.y * s.x
	if abs(z) < 1e-6 {return}
	q := c - a
	t = (q.x * s.y - q.y * s.x) / z
	u := (q.x * r.y - q.y * r.x) / z
	return a + r * t, t, t >= 0 && t <= 1 && u >= 0 && u <= 1
}

add_spot :: proc(g: ^Game, kind: Kind, at: V) {
	if g.spot_n >= len(g.spots) || !inside(at, 10) {return}
	for s in g.spots[:g.spot_n] {if dist(s.at, at) < 90 {return}}
	g.spots[g.spot_n] = {kind, at}
	g.spot_n += 1
}

patch :: proc(g: ^Game, kind: Ground, at: V, rx, ry: f32) {
	for j in 0 ..< N {
		for i in 0 ..< N {
			p := V{f32(i) + 0.5, f32(j) + 0.5} * CELL
			q := p - at
			edge := 1 + 0.25 * math.sin(q.x / 60) * math.cos(q.y / 47)
			if q.x * q.x / (rx * rx) + q.y * q.y / (ry * ry) < edge && g.ground[j][i] != .Pond {g.ground[j][i] = kind}
		}
	}
}

// From one place to another in a lazy curve.
lay :: proc(g: ^Game, way: Way, a, b: V, bend: f32, n := 14) {
	l := &g.lines[g.line_n]
	g.line_n += 1
	l^ = {way = way, n = n}
	d := b - a
	side := V{-d.y, d.x} / max(size(d), 1)
	f, k := between(g, 0.7, 1.6), between(g, -bend, bend)
	k2 := between(g, -bend, bend) * 0.4
	for i in 0 ..< n {
		t := f32(i) / f32(n - 1)
		l.pts[i] = a + d * t + side * (math.sin(t * math.PI * f) * k * (1 - t) * 1.6 + math.sin(t * math.PI * 4) * k2 * t * (1 - t) * 3)
		l.pts[i].x = clamp(l.pts[i].x, 0, SIDE)
		l.pts[i].y = clamp(l.pts[i].y, 0, SIDE)
	}
}

make_map :: proc(g: ^Game) {
	hills: [9][4]f32
	for &h, i in hills {h = {between(g, 100, SIDE - 100), between(g, 100, SIDE - 100), i < 7 ? between(g, 25, 75) : between(g, -35, -15), between(g, 170, 420)}}
	tilt := V{between(g, -12, 12), between(g, -12, 12)}
	for j in 0 ..= N {
		for i in 0 ..= N {
			x, y := f32(i * CELL), f32(j * CELL)
			z := 60 + tilt.x * x / 1000 + tilt.y * y / 1000 + 2.5 * math.sin(x / 90 + tilt.x) * math.sin(y / 110 + tilt.y)
			for h in hills {z += h[2] * math.exp(-((x - h[0]) * (x - h[0]) + (y - h[1]) * (y - h[1])) / (2 * h[3] * h[3] * 0.5))}
			g.height[j][i] = z
		}
	}
	patch(g, .Meadow, {between(g, 200, 1800), between(g, 200, 1800)}, between(g, 150, 300), between(g, 100, 220))
	patch(g, .Meadow, {between(g, 200, 1800), between(g, 200, 1800)}, between(g, 100, 200), between(g, 100, 200))
	for _ in 0 ..< 3 {patch(g, .Pine, {between(g, 100, 1900), between(g, 100, 1900)}, between(g, 120, 280), between(g, 90, 200))}
	for _ in 0 ..< 3 {patch(g, .Thick, {between(g, 100, 1900), between(g, 100, 1900)}, between(g, 70, 200), between(g, 45, 90))}
	for _ in 0 ..< 3 {patch(g, .Boulders, {between(g, 100, 1900), between(g, 100, 1900)}, between(g, 50, 110), between(g, 50, 90))}
	// streams run downhill until the ground stops falling, and make a pond there
	for s in 0 ..< 3 {
		h := hills[s]
		p := V{h[0], h[1]} + toward(between(g, 0, 360)) * h[3] * 0.4
		if !inside(p, 150) {continue}
		l := &g.lines[g.line_n]
		l^ = {way = .Stream}
		flow: V
		for l.n < len(l.pts) {
			l.pts[l.n] = p
			l.n += 1
			down := -slope(g, p)
			if size(down) < 0.008 && l.n > 3 {break}
			flow = flow * 0.5 + down / max(size(down), 0.001) * 0.5
			p += flow / max(size(flow), 0.001) * 40
			if !inside(p) {
				p = {clamp(p.x, 0, SIDE), clamp(p.y, 0, SIDE)}
				if l.n < len(l.pts) {l.pts[l.n] = p; l.n += 1}
				break
			}
			if l.n > 6 && dist(p, l.pts[l.n - 4]) < 50 {break}
		}
		if l.n < 7 {continue}
		g.line_n += 1
		add_spot(g, .Spring, l.pts[0])
		if inside(p, 60) {
			patch(g, .Marsh, p + {30, 20}, 110, 80)
			patch(g, .Pond, p, 48, 40)
			add_spot(g, .Pond, p)
		}
	}
	// a road from side to side, and two paths off it
	across := roll(g) < 0.5
	a, b := V{0, between(g, 500, 1500)}, V{SIDE, between(g, 500, 1500)}
	if across {a, b = {a.y, 0}, {b.y, SIDE}}
	road := g.line_n
	lay(g, .Road, a, b, 260)
	for k in 0 ..< 2 {
		from := g.lines[road].pts[k == 0 ? 4 : 9]
		to := k == 0 ? V{between(g, 200, 1800), 0} : V{between(g, 200, 1800), SIDE}
		if across {to = {to.y, to.x}}
		add_spot(g, .Crossing, from)
		lay(g, .Path, from, to, 160)
	}
	f := V{between(g, 300, 1400), between(g, 300, 1700)}
	lay(g, .Fence, f, f + toward(roll(g) < 0.5 ? 80 : 170) * between(g, 250, 420), 0, 2)
	for i in 0 ..< g.line_n {
		for j in i + 1 ..< g.line_n {
			for p in 0 ..< g.lines[i].n - 1 {
				for q in 0 ..< g.lines[j].n - 1 {
					if x, _, ok := meet(g.lines[i].pts[p], g.lines[i].pts[p + 1], g.lines[j].pts[q], g.lines[j].pts[q + 1]); ok {add_spot(g, .Crossing, x)}
				}
			}
		}
	}
	for h in hills[:7] {
		p := V{h[0], h[1]}
		for _ in 0 ..< 60 {u := slope(g, p); if size(u) < 0.004 {break}; p += u / size(u) * 8}
		if inside(p, 30) && size(slope(g, p)) < 0.03 {add_spot(g, .Hilltop, p)}
	}
	w := g.lines[road].pts[pick(g, 3) + 5]
	add_spot(g, .Building, w + {35, 30})
	for _ in 0 ..< 2 {add_spot(g, .Ruin, {between(g, 150, 1850), between(g, 150, 1850)})}
	for _ in 0 ..< 14 {
		p := V{between(g, 80, 1920), between(g, 80, 1920)}
		if ground_at(g, p) != .Pond {add_spot(g, .Boulder, p)}
	}
}

fair :: proc(g: ^Game, p: V) -> bool {
	if !inside(p, 90) || ground_at(g, p) == .Pond || ground_at(g, p) == .Thick || dist(p, g.start) < 250 {return false}
	for c in g.control[:g.control_n] {if dist(c.at, p) < 220 {return false}}
	return true
}

add_control :: proc(g: ^Game, p: V, listed: bool) {
	c := Control{at = p, listed = listed}
	for {
		c.code = {u8('A' + pick(g, 26)), u8('A' + pick(g, 26))}
		same := false
		for o in g.control[:g.control_n] {same |= o.code == c.code}
		if !same {break}
	}
	c.value = clamp(int(dist(p, g.start) / 200), 1, 8) * 10
	g.control[g.control_n] = c
	g.control_n += 1
	g.listed += int(listed)
}

// A place somebody might hang a marker: a little way off from something on the map.
likely :: proc(g: ^Game) -> V {return g.spots[pick(g, g.spot_n)].at + toward(between(g, 0, 360)) * between(g, 30, 130)}

LENGTH :: 5

start :: proc(g: ^Game, mode: Mode, number: int, luck: u64) {
	g^ = {mode = mode, number = number, speed = 2, follow = -1, last_spot = -1, last_control = -1}
	g.rng = u64(number) * 0x9E3779B97F4A7C15 ~ 0x5DEECE66D
	for _ in 0 ..< 12 {roll(g)}
	make_map(g)
	for g.start = {1000, 1000}; true; {
		s := g.spots[pick(g, g.spot_n)]
		if inside(s.at, 200) && s.kind != .Pond {g.start = s.at; break}
		if roll(g) < 0.02 {break}
	}
	want := mode == .Course ? LENGTH : mode == .Score ? 10 : 1
	from := g.start
	for tries in 0 ..< 6000 {
		if g.control_n == want {break}
		p := likely(g)
		if tries > 3000 {p = {between(g, 100, 1900), between(g, 100, 1900)}}
		leg := dist(p, from)
		if !fair(g, p) || mode != .Score && (leg < 350 || leg > 950) {continue}
		add_control(g, p, true)
		if mode == .Course {from = p}
	}
	for _ in 0 ..< 300 {
		if g.control_n >= want + 6 {break}
		if p := likely(g); fair(g, p) {add_control(g, p, false)}
	}
	at := g.start
	survey(g)
	switch mode {
	case .Course:
		from = at
		for c in g.control[:g.listed] {g.par += quickest(g, from, c.at) * SLOW[2] * 1.2 + 15; from = c.at}
	case .Lost:
		for _ in 0 ..< 500 {
			p := V{between(g, 250, 1750), between(g, 250, 1750)}
			d := dist(p, g.control[0].at)
			if d > 500 && d < 1100 && ground_at(g, p) != .Pond {at = p; break}
		}
		g.par = quickest(g, at, g.control[0].at) * SLOW[2] * 1.2 + 240
	case .Score:
		g.par = LIMIT
	}
	g.start, g.at, g.mark, g.known = at, at, at, mode != .Lost
	g.trail[0] = at
	g.trail_n = 1
	g.rng ~= luck | 1 // the map comes from its number; the straying does not
	if g.rng == 0 {g.rng = 1}
	g.sway = between(g, -1, 1)
}

// The seconds the best way takes flat out, by Dijkstra over the cells.
@(private)
best: [N * N]f32
@(private)
heap: [N * N * 8][2]f32

@(private)
cost: [N * N]f32

survey :: proc(g: ^Game) {
	for j in 0 ..< N {
		for i in 0 ..< N {
			p := V{f32(i) + 0.5, f32(j) + 0.5} * CELL
			s := PACE[g.ground[j][i]]
			if size(slope(g, p)) > 0.3 {s = max(s, 0.8)}
			if d, k, _, _ := nearest(g, p); d < 16 {s = WAY_PACE[g.lines[k].way]}
			cost[j * N + i] = s
		}
	}
}

quickest :: proc(g: ^Game, a, b: V) -> f32 {
	for &x in best {x = 1e9}
	cell :: proc(p: V) -> int {return clamp(int(p.y / CELL), 0, N - 1) * N + clamp(int(p.x / CELL), 0, N - 1)}
	goal := cell(b)
	n := 1
	heap[0] = {0, f32(cell(a))}
	best[cell(a)] = 0
	for n > 0 {
		top := heap[0]
		n -= 1
		last := heap[n]
		i := 0
		for {
			c := i * 2 + 1
			if c >= n {break}
			if c + 1 < n && heap[c + 1][0] < heap[c][0] {c += 1}
			if last[0] <= heap[c][0] {break}
			heap[i] = heap[c]
			i = c
		}
		heap[i] = last
		k := int(top[1])
		if k == goal {return top[0]}
		if top[0] > best[k] {continue}
		x, y := k % N, k / N
		for dy in -1 ..= 1 {
			for dx in -1 ..= 1 {
				if dx == 0 && dy == 0 || x + dx < 0 || y + dy < 0 || x + dx >= N || y + dy >= N {continue}
				o := (y + dy) * N + x + dx
				t := top[0] + (cost[k] + cost[o]) / 2 * CELL * (dx != 0 && dy != 0 ? 1.4142 : 1)
				if t >= best[o] || n >= len(heap) {continue}
				best[o] = t
				i = n
				n += 1
				for i > 0 && heap[(i - 1) / 2][0] > t {heap[i] = heap[(i - 1) / 2]; i = (i - 1) / 2}
				heap[i] = {t, f32(o)}
			}
		}
	}
	return 1e9
}

// ---- running ----

// The most you may be off just now, in degrees.
stray :: proc(g: ^Game) -> f32 {return STRAY[g.speed - 1] + g.tired}

// Measure a leg from your mark to p: the bearing and how far.
measure :: proc(g: ^Game, p: V) -> (b: int, d: f32) {
	return int(bearing_of(p - g.mark) + 0.5) % 360, dist(p, g.mark)
}

spend :: proc(g: ^Game, seconds: f32) {
	g.time += seconds
	g.tired += f32(g.speed * g.speed) * seconds / 7000
	if g.mode == .Score && g.time >= LIMIT {g.over = true}
}

// Set off: along a road, path, stream or fence if you are on one and it goes your way.
set_off :: proc(g: ^Game) {
	g.follow = -1
	d, k, along, way := nearest(g, g.at)
	if d > ON {return}
	b := bearing_of(way)
	if turn(b, f32(g.bearing)) < 20 {g.heading = 1} else if turn(b + 180, f32(g.bearing)) < 20 {g.heading = -1} else {return}
	// at the very end of it there is nothing left to follow
	if p, ended := point_on(&g.lines[k], along + g.heading * STRIDE); ended && dist(p, g.at) < 8 {return}
	g.follow, g.along = k, along
}

// One stride of 25 meters. Anything but .None is a reason to stop and look.
stride :: proc(g: ^Game) -> Event {
	if g.over {return .Done}
	from := g.at
	way := toward(f32(g.bearing))
	to: V
	ended := false
	e := Event.None
	if g.follow >= 0 {
		g.along += g.heading * STRIDE
		to, ended = point_on(&g.lines[g.follow], g.along)
		g.mark += to - from
	} else {
		g.sway = clamp(g.sway * 0.93 + (roll(g) + roll(g) + roll(g) - 1.5) * 0.72, -2, 2)
		to = from + toward(f32(g.bearing) + g.sway / 2 * stray(g)) * STRIDE
		first: f32 = 2
		for &l in g.lines[:g.line_n] {
			for i in 0 ..< l.n - 1 {
				if _, t, ok := meet(from, to, l.pts[i], l.pts[i + 1]); ok && t > 0.06 && t < first {first = t; g.crossed = l.way}
			}
		}
		if first <= 1 {
			to = from + (to - from) * first
			e = .Crossed
		}
		g.mark += way * dist(from, to)
	}
	b := bearing_of(to - from)
	spend(g, dist(from, to) * SLOW[g.speed - 1] * pace(g, (from + to) / 2, b))
	g.at = to
	if !inside(to) {
		g.at = {clamp(to.x, 1, SIDE - 1), clamp(to.y, 1, SIDE - 1)}
		e = .Edge
	}
	if ended && e == .None {e = .Line_End}
	if g.plan > 0 {
		g.plan -= dist(from, to)
		if g.plan <= 1 && e == .None {e = .Planned}
		if g.plan <= 1 {g.plan = 0}
	}
	if g.trail_n < len(g.trail) {g.trail[g.trail_n] = g.at; g.trail_n += 1}
	// something distinct tells you exactly where you are
	if g.last_spot >= 0 && dist(g.at, g.spots[g.last_spot].at) > 60 {g.last_spot = -1}
	for s, i in g.spots[:g.spot_n] {
		if i != g.last_spot && dist(s.at, g.at) < (s.kind == .Pond ? 70 : 34) {
			g.last_spot = i
			g.mark, g.known = g.at, true
			e = .Fix
			break
		}
	}
	if g.last_control >= 0 && dist(g.at, g.control[g.last_control].at) > 70 {g.last_control = -1}
	for &c, i in g.control[:g.control_n] {
		if i == g.last_control || c.got || dist(c.at, g.at) > 45 {continue}
		spend(g, dist(c.at, g.at) * SLOW[g.speed - 1] * pace(g, c.at, 0) + 3)
		g.at, g.last_control, g.follow = c.at, i, -1
		if g.trail_n < len(g.trail) {g.trail[g.trail_n] = g.at; g.trail_n += 1}
		if !c.listed || g.mode == .Course && i != g.next {
			if c.listed {g.mark, g.known = g.at, true}
			return .Wrong
		}
		if g.mode == .Score && g.over {return .Done}
		c.got = true
		g.mark, g.known, g.plan = g.at, true, 0
		g.next += 1
		g.score += c.value
		if g.next == g.listed {g.over = true}
		return .Control
	}
	return g.over ? .Done : e
}

// A voice from nowhere says where you are. It takes its time.
pray :: proc(g: ^Game) {
	if g.over {return}
	g.time += PRAYER
	g.prayers += 1
	g.mark, g.known, g.plan = g.at, true, 0
	if g.mode == .Score && g.time >= LIMIT {g.over = true}
}
