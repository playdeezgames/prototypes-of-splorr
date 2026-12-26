package convoy

// The three fights: guns against a plane, the radar hunt, and the sonar run with its depth charge.

import "core:math"

RUNG :: proc(g: ^Game) -> f32 {return f32(int(g.rank))}

// ---- aircraft ----

SKY_W, SKY_H :: 100, 50
FLIGHT :: 0.45 // seconds from the gun to the burst
BURST :: 5.0

Air :: struct {
	at, v:  [2]f32,
	turn:   f32, // until it changes height
	sight:  [2]f32,
	shell:  f32, // seconds to the burst, 0 none
	mark:   [2]f32,
	reload: f32,
	flash:  f32, // since a burst
	hit:    f32, // falling
	gone:   bool,
}

air_begin :: proc(g: ^Game) {
	g.phase = .Air
	sight := g.air.sight == {} ? [2]f32{SKY_W / 2, SKY_H / 2} : g.air.sight
	g.air = {at = {-6, 8 + f32(rnd(g, 24))}, v = {SKY_W / (6.4 - 0.5 * RUNG(g)), 0}, sight = sight, turn = 0.3}
}

shoot :: proc(g: ^Game, at: [2]f32) -> bool {
	a := &g.air
	a.sight = {clamp(at.x, 0, SKY_W), clamp(at.y, 0, SKY_H)}
	if g.phase != .Air || a.shell > 0 || a.reload > 0 || a.hit > 0 {return false}
	a.shell, a.mark, a.reload = FLIGHT, a.sight, 1.0
	return true
}

Fight_Event :: enum u8 {None, Burst, Down, Bombs, Ping, Boom, Blast}

air_step :: proc(g: ^Game, dt: f32) -> (e: Fight_Event) {
	if g.phase != .Air {return}
	a := &g.air
	a.reload = max(a.reload - dt, 0)
	a.flash = max(a.flash - dt, 0)
	if a.hit > 0 {
		a.hit -= dt
		a.at += {a.v.x * 0.7, 26} * dt
		if a.hit <= 0 {air_done(g, true)}
		return
	}
	a.turn -= dt
	if a.turn <= 0 {
		a.turn = 0.7 + f32(rnd(g, 70)) / 100
		a.v.y = f32(rnd(g, 3) - 1) * (7 + 1.5 * RUNG(g))
	}
	a.at += a.v * dt
	if a.at.y < 5 {a.at.y, a.v.y = 5, abs(a.v.y)} else if a.at.y > 38 {a.at.y, a.v.y = 38, -abs(a.v.y)}
	if a.shell > 0 {
		a.shell -= dt
		if a.shell <= 0 {
			a.shell, a.flash = 0, 0.25
			d := a.mark - a.at
			if d.x * d.x + d.y * d.y <= BURST * BURST {
				a.hit = 0.9
				return .Down
			}
			e = .Burst
		}
	}
	if a.at.x > SKY_W + 6 {
		air_done(g, false)
		return .Bombs
	}
	return
}

air_done :: proc(g: ^Game, won: bool) {
	g.planes -= 1
	if g.drill {
		g.planes = 0
		drill_done(g, won, 20, -7)
		return
	}
	if won {
		tell(g, .Plane_Down)
		g.log.planes += 1
		gain(g, 100)
		next_threat(g)
	} else {bomb(g)}
}

drill_done :: proc(g: ^Game, won: bool, up, down: int) {
	tell(g, won ? .Drill_Good : .Drill_Bad)
	gain(g, won ? up : down)
	g.phase = .Evening
}

// ---- radar ----

RADAR_W, RADAR_H :: 17, 9

Radar :: struct {
	you, sub: [2]int,
	turns:    int,
}

radar_begin :: proc(g: ^Game) {
	g.phase = .Radar
	r := &g.radar
	r.you, r.turns = {8, 4}, 8
	for {
		r.sub = {rnd(g, RADAR_W), rnd(g, RADAR_H)}
		if d := far(r.sub, r.you); d >= 4 && d <= 7 {return}
	}
}

// The destroyer goes one step, the submarine sometimes. Next to it, and the sonar has it.
radar_move :: proc(g: ^Game, d: [2]int) -> bool {
	r := &g.radar
	p := r.you + d
	if g.phase != .Radar || p.x < 0 || p.y < 0 || p.x >= RADAR_W || p.y >= RADAR_H {return false}
	r.you = p
	r.turns -= 1
	if far(r.you, r.sub) > 1 && rnd(g, 100) < 45 + 5 * int(g.rank) {
		// it runs, but not in a straight line
		s := [2]int{rnd(g, 3) - 1, rnd(g, 3) - 1}
		if rnd(g, 2) == 0 {s = {sgn(r.sub.x - r.you.x), sgn(r.sub.y - r.you.y)}}
		q := r.sub + s
		r.sub = {clamp(q.x, 0, RADAR_W - 1), clamp(q.y, 0, RADAR_H - 1)}
	}
	if far(r.you, r.sub) <= 1 {sonar_begin(g)} else if r.turns == 0 {sub_done(g, false)}
	return true
}

// ---- sonar ----

DEEP :: 19 // tens of feet
OVER :: 6.0 // how near overhead a charge must be dropped

Sonar :: struct {
	range:   f32, // to the submarine; negative when past it
	speed:   f32,
	depth:   int,
	set:     int, // the charge
	fuse:    f32, // sinking
	good:    bool,
	ping:    f32,
	trace:   [40]f32, // the echo at each ping
	n_trace: int,
}

sonar_begin :: proc(g: ^Game) {
	g.phase = .Sonar
	g.sonar = {range = 26 + f32(rnd(g, 8)), speed = 5 + 0.6 * RUNG(g), depth = 2 + rnd(g, DEEP - 3), set = 10}
}

// How long the echo is: the depth, and what is left to go. Shortest right overhead.
echo :: proc(s: ^Sonar) -> f32 {return f32(s.depth) + abs(s.range)}

tolerance :: proc(g: ^Game) -> int {return g.rank < .Commander ? 2 : 1}

set_depth :: proc(g: ^Game, n: int) {
	if g.phase == .Sonar && g.sonar.fuse <= 0 {g.sonar.set = clamp(n, 1, DEEP)}
}

drop :: proc(g: ^Game) -> bool {
	s := &g.sonar
	if g.phase != .Sonar || s.fuse > 0 {return false}
	s.fuse = 0.6 + f32(s.set) * 0.05
	s.good = abs(s.range) <= OVER && abs(s.set - s.depth) <= tolerance(g)
	return true
}

sonar_step :: proc(g: ^Game, dt: f32) -> (e: Fight_Event) {
	if g.phase != .Sonar {return}
	s := &g.sonar
	if s.fuse > 0 {
		s.fuse -= dt
		if s.fuse <= 0 {
			sub_done(g, s.good)
			return s.good ? .Blast : .Boom
		}
		return
	}
	s.range -= s.speed * dt
	s.ping -= dt
	if s.ping <= 0 {
		s.ping += 0.4
		if s.n_trace < len(s.trace) {
			s.trace[s.n_trace] = echo(s)
			s.n_trace += 1
		}
		e = .Ping
	}
	if s.range < -13 {sub_done(g, false)}
	return
}

sub_done :: proc(g: ^Game, won: bool) {
	if g.drill {
		drill_done(g, won, 40, -25)
		return
	}
	if won {
		tell(g, .Sub_Sunk)
		g.log.subs += 1
		gain(g, 500)
		g.boats -= 1
		g.boat[g.hunter] = g.boat[g.boats]
		next_threat(g)
		return
	}
	// it fires: mostly it hits
	if rnd(g, 4) > 0 {sink(g, victim(g))} else {tell(g, .Torpedo_Missed)}
	g.runs -= 1
	if g.runs > 0 && g.ships > 0 {g.phase = .Rerun} else {
		if g.ships > 0 {tell(g, .Sub_Escaped)}
		next_threat(g)
	}
}

// Send another escort after it, or steam away.
rerun :: proc(g: ^Game, again: bool) -> bool {
	if g.phase != .Rerun {return false}
	if again {radar_begin(g)} else {
		tell(g, .Sub_Escaped)
		next_threat(g)
	}
	return true
}

// Where to put the sight for a burst on a plane that flies on as it does.
ahead :: proc(a: ^Air) -> [2]f32 {return {math.min(a.at.x + a.v.x * FLIGHT, SKY_W), a.at.y + a.v.y * FLIGHT}}
