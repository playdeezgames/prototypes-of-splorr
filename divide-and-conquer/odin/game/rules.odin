package divide_and_conquer

// Divide and Conquer, after Phillip C. Soine's program for the S-80 (SoftSide, June 1981). Your ship hangs at the top;
// things drift up from below, and each one you hit comes apart into two smaller ones, three times over, until the last
// size goes for good. All rise at one speed, set by the size you hit last. What leaves the top comes back at the
// bottom, and each size has only so many passes before it lands on Earth, which costs points. A ship more every
// 10,000; 100,000 wins; less than nothing loses. New here: dust bunnies, and no Superman.

W :: 512
TOP :: 30
LOOP :: 420 // the height of the sky, and a pass
SHIP_Y :: 62
GOAL :: 100_000
EXTRA :: 10_000
R := [4]f32{28, 18, 11, 7}
POINTS := [4]int{10, 25, 50, 100}
FINE := [4]int{1000, 500, 250, 100}
APART := [4]f32{32, 21, 13, 0}
SPEED := [4]f32{24, 31, 41, 54}
V :: [2]f32

Event :: enum {Fired, Split, Gone, Hit, Landed, Warning, Wave, Extra, Won, Over}
Events :: bit_set[Event]

Bunny :: struct {
	on:   bool,
	kind: int,
	at:   V,
	goal: f32, // where across it is drifting to
}
Shot :: struct {
	on: bool,
	at: V,
}

Game :: struct {
	level:  int, // 0 to 2
	quick:  bool, // may fire again while a shot is out
	bunny:  [128]Bunny,
	shot:   [4]Shot,
	x:      f32,
	cool:   f32,
	safe:   f32, // seconds a new ship cannot be hit
	last:   int, // the size that was hit last
	passes: f32, // made by this wave
	stage:  int, // sizes below this have had their time
	warned: int,
	wave:   int,
	big:    int, // large ones the wave began with
	rest:   f32,
	ships:  int,
	score:  int,
	given:  int, // ships given
	fined:  int, // by the last landing
	landed: int,
	hits, fired: int,
	t:      f32,
	over, won: bool,
	rng:    u64,
}

roll :: proc(g: ^Game) -> f32 {
	g.rng ~= g.rng << 13; g.rng ~= g.rng >> 7; g.rng ~= g.rng << 17
	return f32((g.rng >> 11) % 1000003) / 1000003
}

start :: proc(g: ^Game, level: int, quick: bool, seed: u64) {
	g^ = {level = level, quick = quick, rng = seed | 1, ships = 3, x = W / 2}
	for _ in 0 ..< 8 {roll(g)}
	begin(g)
}

begin :: proc(g: ^Game) {
	g.wave += 1
	g.big = min(4 * g.wave, 16)
	g.bunny, g.shot = {}, {}
	g.last, g.passes, g.stage, g.warned = 0, 0, 0, -1
	lane := 0
	for i in 0 ..< g.big {
		lane = (lane + 2 + int(roll(g) * 5)) % 8
		x := 36 + f32(lane) * (W - 72) / 7
		// spread down one whole pass, starting out of sight
		g.bunny[i] = {on = true, at = {x, TOP + LOOP + f32(i) * LOOP / f32(g.big)}, goal = x}
	}
}

// The passes each size is allowed.
allowed :: proc(g: ^Game) -> f32 {return (2.2 + f32(g.big) * 0.33) * (1.15 - 0.15 * f32(g.level))}
deadline :: proc(g: ^Game) -> f32 {return allowed(g) * f32(g.stage + 1)}
speed :: proc(g: ^Game) -> f32 {return SPEED[g.last] * (0.6 + 0.2 * f32(g.level)) * (1 + 0.03 * f32(min(g.wave, 10)))}

count :: proc(g: ^Game, kind := -1) -> (n: int) {
	for b in g.bunny {n += int(b.on && (kind < 0 || b.kind == kind))}
	return
}

@(private)
split :: proc(g: ^Game, b: ^Bunny) -> Event {
	g.score += POINTS[b.kind]
	g.hits += 1
	g.last = b.kind
	if b.kind == 3 {b.on = false; return .Gone}
	d := APART[b.kind]
	b.kind += 1
	r := R[b.kind]
	other := b^
	b.goal = clamp(b.goal - d, r + 2, W - r - 2)
	other.goal = clamp(other.goal + d, r + 2, W - r - 2)
	// against a wall the two still part
	if other.goal - b.goal < d {if b.goal < W / 2 {other.goal = b.goal + 2 * d} else {b.goal = other.goal - 2 * d}}
	for &o in g.bunny {if !o.on {o = other; break}}
	return .Split
}

step :: proc(g: ^Game, move: f32, fire: bool, dt: f32) -> (e: Events) {
	if g.over {return}
	g.t += dt
	g.cool = max(g.cool - dt, 0)
	g.safe = max(g.safe - dt, 0)
	g.x = clamp(g.x + clamp(move, -1, 1) * 270 * dt, 12, W - 12)
	if g.rest > 0 {
		g.rest -= dt
		if g.rest <= 0 {begin(g); e += {.Wave}}
		return
	}
	if fire && g.cool <= 0 {
		most := g.quick ? 4 : 1
		for &s in g.shot[:most] {
			if s.on {continue}
			s = {true, {g.x, SHIP_Y + 12}}
			g.cool = 0.16
			g.fired += 1
			e += {.Fired}
			break
		}
	}
	up := speed(g) * dt
	g.passes += up / LOOP
	for &b in g.bunny {
		if !b.on {continue}
		b.at.y -= up
		b.at.x += clamp(b.goal - b.at.x, -70 * dt, 70 * dt)
		if b.at.y < TOP - R[b.kind] {b.at.y += LOOP + 2 * R[b.kind]}
	}
	for &s in g.shot {
		if !s.on {continue}
		s.at.y += 620 * dt
		if s.at.y > TOP + LOOP {s.on = false; continue}
		near := -1
		for b, i in g.bunny {
			if b.on && abs(b.at.x - s.at.x) < R[b.kind] + 2 && abs(b.at.y - s.at.y) < R[b.kind] + 5 && (near < 0 || b.at.y < g.bunny[near].at.y) {near = i}
		}
		if near >= 0 {
			s.on = false
			e += {split(g, &g.bunny[near])}
		}
	}
	if g.safe <= 0 {
		for &b in g.bunny {
			if !b.on || abs(b.at.y - SHIP_Y) > R[b.kind] * 0.8 + 7 || abs(b.at.x - g.x) > R[b.kind] * 0.8 + 9 {continue}
			g.ships -= 1
			g.safe = 2.5
			g.shot = {}
			e += {.Hit}
			break
		}
	}
	if g.stage < 4 {
		if count(g) > 0 && g.warned < g.stage && g.passes > deadline(g) - 1 && overdue(g) > 0 {g.warned = g.stage; e += {.Warning}}
		if g.passes > deadline(g) {
			g.fined, g.landed = 0, 0
			for &b in g.bunny {
				if b.on && b.kind <= g.stage {b.on = false; g.landed += 1; g.fined += FINE[b.kind]}
			}
			g.stage += 1
			if g.landed > 0 {g.score -= g.fined; e += {.Landed}}
		}
	}
	for g.score >= (g.given + 1) * EXTRA && g.given < 9 {g.given += 1; g.ships += 1; e += {.Extra}}
	if g.score >= GOAL {g.over, g.won = true, true; return e + {.Won, .Over}}
	if g.score < 0 || g.ships <= 0 {g.over = true; return e + {.Over}}
	if count(g) == 0 {g.rest = 2}
	return
}

// Those that land if the time runs out now.
overdue :: proc(g: ^Game) -> (n: int) {
	for b in g.bunny {n += int(b.on && b.kind <= g.stage)}
	return
}
