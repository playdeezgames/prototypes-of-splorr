package bombardment

// Bombardment, after Alan Hartman's program for the Atari (SoftSide, May 1981). Four bases and your ship hang above,
// and missiles climb at them from below. Fifteen shots a round, each an explosion where you aim; once a round a missile
// may split. 25 points a missile, 5 a shot left and 100 a base standing, all times the round's value, which grows by
// a half each round. A hit on the ship costs the shots you have left. New here: shells take a moment to arrive, several
// blasts can burn at once, and a lost base is rebuilt for every 5,000 points.

import "core:math"

W :: 512
TOP :: 20
DECK :: 46 // how high the bases are
BOTTOM :: 420
SHOTS :: 15
REBUILD :: 5000
TARGET := [5]f32{72, 168, 344, 440, 256} // the four bases, and the ship
SHIP :: 4
V :: [2]f32

Event :: enum {Fired, Empty, Burst, Killed, Base_Lost, Ship_Hit, Split, Round_Over, Rebuilt, Over}
Events :: bit_set[Event]

Missile :: struct {
	on:   bool,
	from: V,
	at:   V,
	v:    V,
	due:  f32, // seconds until it sets out
}

Blast :: struct {
	on:   bool,
	at:   V,
	wait: f32, // the shell is on its way
	fly:  f32, // how long that takes in all
	t:    f32,
	kills: int,
}
BURN :: 1.15
REACH :: 27

Phase :: enum {Fight, Count, Over}

Game :: struct {
	round:   int,
	base:    [4]bool,
	shots:   int,
	missile: [20]Missile,
	blast:   [6]Blast,
	splits:  int, // still to come this round
	score:   int,
	built:   int, // bases rebuilt so far
	phase:   Phase,
	wait:    f32,
	// the round's tally
	killed:  int,
	pay_shots: int,
	pay_bases: int,
	rebuilt: int,
	t:       f32,
	rng:     u64,
}

roll :: proc(g: ^Game) -> f32 {
	g.rng ~= g.rng << 13; g.rng ~= g.rng >> 7; g.rng ~= g.rng << 17
	return f32((g.rng >> 11) % 1000003) / 1000003
}

start :: proc(g: ^Game, seed: u64) {
	g^ = {rng = seed | 1, base = true}
	for _ in 0 ..< 8 {roll(g)}
	begin(g)
}

// What everything is multiplied by.
value :: proc(g: ^Game) -> int {return 1 + (g.round - 1) / 2}
speed :: proc(g: ^Game) -> f32 {return 34 + 5.5 * f32(min(g.round, 16))}

aim :: proc(g: ^Game, m: ^Missile) {
	k := int(roll(g) * 5)
	// the listing aims at ruins too; half the time look again for something that stands
	if k < 4 && !g.base[k] && roll(g) < 0.5 {k = int(roll(g) * 5)}
	d := V{TARGET[k] + (roll(g) - 0.5) * 20, DECK} - m.at
	m.v = d / math.sqrt(d.x * d.x + d.y * d.y) * speed(g) * (0.85 + roll(g) * 0.3)
	m.from = m.at
}

begin :: proc(g: ^Game) {
	g.round += 1
	g.shots, g.phase = SHOTS, .Fight
	g.missile, g.blast = {}, {}
	g.killed, g.pay_shots, g.pay_bases, g.rebuilt = 0, 0, 0, 0
	n := min(4 + int(roll(g) * f32(g.round + 1)) + g.round / 2, 13)
	g.splits = g.round < 2 ? 0 : 1 + g.round / 5
	for i in 0 ..< n {
		m := &g.missile[i]
		m.on, m.at = true, {10 + roll(g) * (W - 20), BOTTOM}
		m.due = 0.6 + f32(i) * (1.3 - 0.05 * f32(min(g.round, 14))) * (0.5 + roll(g))
		aim(g, m)
	}
}

fire :: proc(g: ^Game, at: V) -> (e: Events) {
	if g.phase != .Fight {return}
	if g.shots <= 0 {return {.Empty}}
	for &b in g.blast {
		if b.on {continue}
		p := V{clamp(at.x, 4, W - 4), clamp(at.y, DECK + 24, BOTTOM - 6)}
		d := p - V{TARGET[SHIP], DECK}
		fly := math.sqrt(d.x * d.x + d.y * d.y) / 900
		b = {on = true, at = p, wait = fly, fly = fly}
		g.shots -= 1
		return {.Fired}
	}
	return {.Empty}
}

// How big a blast is at a moment of its life.
girth :: proc(b: ^Blast) -> f32 {return b.wait > 0 || !b.on ? 0 : REACH * math.sin(clamp(b.t / BURN, 0, 1) * math.PI)}

left :: proc(g: ^Game) -> (n: int) {
	for m in g.missile {n += int(m.on)}
	return
}
standing :: proc(g: ^Game) -> (n: int) {
	for b in g.base {n += int(b)}
	return
}

step :: proc(g: ^Game, dt: f32) -> (e: Events) {
	g.t += dt
	switch g.phase {
	case .Over:
		return
	case .Count:
		g.wait -= dt
		if g.wait <= 0 {begin(g)}
		return
	case .Fight:
	}
	for &b in g.blast {
		if !b.on {continue}
		if b.wait > 0 {
			b.wait -= dt
			if b.wait <= 0 {e += {.Burst}}
			continue
		}
		b.t += dt
		if b.t >= BURN {b.on = false}
	}
	for &m in g.missile {
		if !m.on {continue}
		if m.due > 0 {m.due -= dt; continue}
		m.at += m.v * dt
		for &b in g.blast {
			r := girth(&b)
			d := m.at - b.at
			if r > 0 && d.x * d.x + d.y * d.y < r * r {
				m.on = false
				b.kills += 1
				g.killed += 1
				g.score += 25 * value(g)
				e += {.Killed}
				break
			}
		}
		if !m.on {continue}
		if g.splits > 0 && m.at.y < 300 && m.at.y > 190 && roll(g) < 0.25 * dt {
			g.splits -= 1
			e += {.Split}
			more := 1 + int(roll(g) * 2)
			for &o in g.missile {
				if more > 0 && !o.on {o = {on = true, at = m.at}; aim(g, &o); more -= 1}
			}
			aim(g, &m)
		}
		if m.at.y > DECK + 4 {continue}
		m.on = false
		if abs(m.at.x - TARGET[SHIP]) < 16 {
			g.shots = 0
			e += {.Ship_Hit}
		}
		for &b, i in g.base {
			if b && abs(m.at.x - TARGET[i]) < 22 {b = false; e += {.Base_Lost}}
		}
	}
	busy := false
	for b in g.blast {busy |= b.on}
	if left(g) > 0 || busy {return}
	// the round is over: count up
	v := value(g)
	g.pay_shots, g.pay_bases = g.shots * 5 * v, standing(g) * 100 * v
	g.score += g.pay_shots + g.pay_bases
	if standing(g) == 0 {g.phase = .Over; return e + {.Over}}
	for g.score / REBUILD > g.built {
		g.built += 1
		for &b in g.base {if !b {b = true; g.rebuilt += 1; e += {.Rebuilt}; break}}
	}
	g.phase, g.wait = .Count, 3.2
	return e + {.Round_Over}
}
