package sailplane_derby

// Sailplane Derby. After "Sailplane Derby" by David J.T. Nunn (SoftSide, August 1980), who flew gliders.
// From the listing: 40 to 120 miles an hour, with the best glide at 50 and the printed table of glide angles; speed
// that turns into height and back; a cloud over every thermal, one in five of which sinks instead; sinking air in a
// ring round a strong middle; lift and cloudbase that grow until the early afternoon and then fail; a launch that can
// be put off one or two hours; wind that carries everything; a triangle from (20, 20) round two turn points and home;
// a start and a finish below 3,281 feet; climbing on into the cloud, blind; one relaunch in the first hour; the
// strong thermal close to the start; up to three pilots; and a full turn of 90, a circle in two minutes.
// Changed: it flies without stopping, twenty seconds to the second, not thirty to a program loop. Turn points are
// taken by passing within a mile of them, without a camera button. There is a map, the task is made up at one of three
// lengths, thermals die and others are born, and the pilots fly whole flights in turn through the same day.
// Distances are in miles, x east and y north; height in feet; time in hours.

import "core:math"
import "core:math/linalg"

V :: [2]f32

WORLD :: f32(64) // the map is this wide and high
HOME :: V{20, 20}
NEAR :: f32(1) // this close is there
GATE :: f32(3281) // start and finish below this: a thousand meters
LAUNCH :: f32(3000)
SLOWEST :: f32(40)
FASTEST :: f32(120)
FULL_TURN :: f32(90) // degrees in half a minute
CORE :: f32(0.5)
EDGE :: f32(0.9) // where the lift ends
RING :: f32(1.8) // where the sinking round it ends
SIGHT :: f32(20) // visibility
STILL :: f32(30) // the air between thermals sinks, feet a minute
CLOUDS :: 300
PILOTS :: 3
FIRST :: f32(11) // o'clock, when the first thermals rise

Sky :: enum u8 {Weak, Moderate, Strong}
Wind :: enum u8 {Light, Fresh, Hard}
Length :: enum u8 {Short, Middle, Long}

LIFT := [Sky]f32{.Weak = 480, .Moderate = 630, .Strong = 800}
BASE := [Sky]f32{.Weak = 4200, .Moderate = 5400, .Strong = 6800}
HOURS := [Sky]f32{.Weak = 5, .Moderate = 6, .Strong = 7}
BLOW := [Wind]f32{.Light = 4, .Fresh = 10, .Hard = 18}
ROUND := [Length]f32{.Short = 32, .Middle = 60, .Long = 95}

// The printed table: the glide angle at 40, 50 ... 120 miles an hour.
GLIDE := [9]f32{23, 35, 34.5, 30, 26, 23, 21, 19, 17.5}

Cloud :: struct {
	p:      V,
	power:  f32, // 1 is the sky's own strength; below 0 it sinks
	born:   f32,
	life:   f32, // hours
}

Day :: struct {
	sky:   Sky,
	wind:  Wind,
	miles: Length,
	turns: [2]V,
	task:  f32, // the miles of it
	seed:  u64,
}

End :: enum u8 {Flying, Finished, Landed}
Event :: enum u8 {Launch, Start, Not_Start, Turn, Finish, High, In_Cloud, Out_Cloud, Landed, Relaunch, Not_Relaunch, Hour}

Game :: struct {
	day:      Day,
	seed:     u64,
	clouds:   [CLOUDS]Cloud,
	p:        V,
	h:        f32,
	head:     f32, // degrees, 0 north, 90 east
	turn:     f32, // -90 to 90
	speed:    f32,
	want:     f32, // the speed asked for
	vario:    f32, // hundreds of feet a minute
	air:      f32, // what the air itself does, feet a minute
	clock:    f32, // the time of day
	watch:    f32, // hours since the start
	flown:    f32, // hours since the launch
	leg:      int, // 0 and 1: to the turns; 2: home
	in_cloud: bool,
	again:    bool, // the relaunch is used
	started:  bool,
	left:     bool, // has been away from the field on this leg
	top:      f32,
	end:      End,
	events:   bit_set[Event],
}

rnd :: proc(s: ^u64) -> f32 {
	s^ ~= s^ << 13
	s^ ~= s^ >> 7
	s^ ~= s^ << 17
	return f32(s^ >> 40) / f32(1 << 24)
}

between :: proc(s: ^u64, a, b: f32) -> f32 {return a + (b - a) * rnd(s)}

// A triangle of about the length asked for, with both turns well inside the map and not too thin.
make_day :: proc(sky: Sky, wind: Wind, miles: Length, seed: u64) -> (d: Day) {
	d = {sky = sky, wind = wind, miles = miles, seed = seed == 0 ? 1979 : seed}
	s := d.seed
	for _ in 0 ..< 4 {_ = rnd(&s)}
	for {
		for &t in d.turns {t = {math.round(between(&s, 5, WORLD - 5)), math.round(between(&s, 5, WORLD - 5))}}
		a, b := d.turns[0], d.turns[1]
		l := [3]f32{linalg.distance(HOME, a), linalg.distance(a, b), linalg.distance(b, HOME)}
		d.task = l[0] + l[1] + l[2]
		if abs(d.task - ROUND[miles]) > ROUND[miles] * 0.06 {continue}
		if min(l[0], l[1], l[2]) > d.task * 0.22 {return}
	}
}

wind :: proc(d: ^Day) -> f32 {return BLOW[d.wind]} // miles an hour, always from the west

// How the day goes: 0 before the first thermal, 1 at its best, and 0 when they are over.
warmth :: proc(d: ^Day, clock: f32) -> f32 {
	t := (clock - FIRST) / HOURS[d.sky]
	if t <= 0 || t >= 1 {return 0}
	return t < 0.5 ? 0.62 + 0.38 * math.sin(t * math.PI) : t < 0.7 ? 1 : 1 - (t - 0.7) / 0.3 * 0.75
}

base :: proc(g: ^Game) -> f32 {return BASE[g.day.sky] * (0.62 + 0.38 * warmth(&g.day, g.clock))}

seed_cloud :: proc(g: ^Game, c: ^Cloud, fresh: bool) {
	s := &g.seed
	c.p = {between(s, -6, WORLD + 6), between(s, -6, WORLD + 6)}
	c.power = between(s, 0.6, 1.25)
	if rnd(s) < 0.2 {c.power = -between(s, 0.5, 0.9)}
	c.life = between(s, 0.7, 1.4)
	c.born = g.clock - (fresh ? 0 : rnd(s) * c.life * 0.7)
}

// From 0 to 1 and back as a cloud builds, stands and fades.
grown :: proc(c: ^Cloud, clock: f32) -> f32 {
	t := (clock - c.born) / c.life
	if t <= 0 || t >= 1 {return 0}
	return min(t / 0.12, (1 - t) / 0.2, 1)
}

launch :: proc(g: ^Game, d: Day, wait: int) {
	g^ = {day = d, seed = d.seed * 31 + 17, clock = FIRST + 0.5 + f32(wait)}
	for _ in 0 ..< 4 {_ = rnd(&g.seed)}
	for &c in g.clouds {seed_cloud(g, &c, false)}
	aloft(g)
	g.events = {.Launch}
}

// Off the tow, with a strong thermal close by.
aloft :: proc(g: ^Game) {
	g.p, g.h, g.head, g.turn = HOME, LAUNCH, 15, 0
	g.speed, g.want = 60, 60
	g.leg, g.watch, g.flown, g.started, g.left, g.in_cloud = 0, 0, 0, true, false, false
	c := &g.clouds[0]
	a := between(&g.seed, 0, math.TAU)
	c^ = {p = HOME + V{math.cos(a), math.sin(a)} * between(&g.seed, 1.6, 2.4), power = 1.25, born = g.clock - 0.3, life = 1.6}
	// nothing else within reach may spoil it
	for &o in g.clouds[1:] {
		if linalg.distance(o.p, c.p) < 2.6 {o.p.x += 6}
	}
}

ahead :: proc(head: f32) -> V {
	a := math.to_radians(head)
	return {math.sin(a), math.cos(a)}
}

// The bearing from one point to another, 0 north, 90 east.
bearing :: proc(a, b: V) -> f32 {
	d := math.to_degrees(math.atan2(b.x - a.x, b.y - a.y))
	return d < 0 ? d + 360 : d
}

// An angle between -180 and 180.
off :: proc(a: f32) -> f32 {
	r := math.mod(a, 360)
	return r > 180 ? r - 360 : r <= -180 ? r + 360 : r
}

// Feet a minute lost in still air at this speed, wings level.
sink :: proc(speed: f32) -> f32 {
	x := clamp((speed - 40) / 10, 0, 7.999)
	i := int(x)
	return speed * 88 / math.lerp(GLIDE[i], GLIDE[i + 1], x - f32(i))
}

// The shape of a thermal: 1 in the middle, below 0 in the ring round it.
shape :: proc(r: f32) -> f32 {
	if r < CORE {return 1 - 0.25 * (r / CORE) * (r / CORE)}
	if r < EDGE {return 0.75 * (EDGE - r) / (EDGE - CORE)}
	if r < RING {return -0.32 * math.sin((r - EDGE) / (RING - EDGE) * math.PI)}
	return 0
}

air_at :: proc(g: ^Game, p: V, h: f32) -> f32 {
	w := -STILL
	warm := warmth(&g.day, g.clock)
	top := base(g)
	// weak near the ground, best below the cloud, and gone two thousand feet up inside it
	level := clamp(0.45 + h / 2600, 0, 1)
	if h > top {level = clamp(1 - (h - top) / 2000, 0, 1)}
	for &c in g.clouds {
		d := p - c.p
		if abs(d.x) > RING || abs(d.y) > RING {continue}
		f := shape(linalg.length(d))
		if c.power < 0 {f = max(f, 0)}
		w += f * c.power * LIFT[g.day.sky] * warm * level * grown(&c, g.clock)
	}
	return w
}

steer :: proc(g: ^Game, by: f32) {if g.end == .Flying {g.turn = clamp(g.turn + by, -FULL_TURN, FULL_TURN)}}
level_out :: proc(g: ^Game) {g.turn = 0}
faster :: proc(g: ^Game, by: f32) {if g.end == .Flying {g.want = clamp(g.want + by, SLOWEST, FASTEST)}}

target :: proc(g: ^Game) -> V {return g.leg < 2 ? g.day.turns[g.leg] : HOME}

// Start the watch again: from the field, low enough, before the first turn.
restart :: proc(g: ^Game) {
	if g.end != .Flying {return}
	if g.leg != 0 || g.h > GATE || linalg.distance(g.p, HOME) > NEAR * 1.5 {
		g.events += {.Not_Start}
		return
	}
	g.watch, g.started = 0, true
	g.events += {.Start}
}

relaunch :: proc(g: ^Game) {
	if g.again || g.flown > 1 || g.end == .Finished {
		g.events += {.Not_Relaunch}
		return
	}
	g.end = .Flying
	aloft(g)
	g.again = true
	g.events += {.Relaunch}
}

// Miles of the task that are behind the glider.
made :: proc(g: ^Game) -> f32 {
	if g.end == .Finished {return g.day.task}
	a := HOME
	n: f32 = 0
	for i in 0 ..< 3 {
		b := i < 2 ? g.day.turns[i] : HOME
		l := linalg.distance(a, b)
		if g.leg == i {return n + clamp(l - linalg.distance(g.p, b), 0, l)}
		n += l
		a = b
	}
	return n
}

// dt is in hours of the game's time. Small steps keep the circles round.
step :: proc(g: ^Game, dt: f32) {
	left := dt
	for left > 0 && g.end == .Flying {
		d := min(left, 1.0 / 1800)
		left -= d
		tick(g, d)
	}
}

tick :: proc(g: ^Game, dt: f32) {
	g.clock += dt
	g.watch += dt
	if int(g.flown + dt) > int(g.flown) {g.events += {.Hour}}
	g.flown += dt
	secs := dt * 3600
	drift := V{wind(&g.day) * dt, 0}
	for &c in g.clouds {
		c.p += drift
		if g.clock > c.born + c.life {seed_cloud(g, &c, true)}
	}
	// speed is height, and height speed
	was := g.speed
	g.speed += clamp(g.want - g.speed, -2 * secs, 2 * secs)
	MPH :: 1.46667
	g.h += (was * was - g.speed * g.speed) * MPH * MPH / 64.4
	g.head = math.mod(g.head + g.turn * secs / 30 + 360, 360)
	g.p += ahead(g.head) * g.speed * dt + drift
	bank := g.turn / FULL_TURN
	g.air = air_at(g, g.p, g.h)
	climb := g.air - sink(g.speed) * (1 + 0.4 * bank * bank)
	g.h += climb * dt * 60
	g.vario += (climb / 100 - g.vario) * min(secs / 6, 1)
	g.top = max(g.top, g.h)
	inside := g.h > base(g) && g.h < base(g) + 2500 && under_cloud(g)
	if inside != g.in_cloud {
		g.in_cloud = inside
		g.events += {inside ? .In_Cloud : .Out_Cloud}
	}
	arrive(g)
	if g.h <= 0 && g.end == .Flying {
		g.h = 0
		g.end = .Landed
		g.events += {.Landed}
	}
}

under_cloud :: proc(g: ^Game) -> bool {
	for &c in g.clouds {
		if linalg.distance(c.p, g.p) < EDGE * 1.3 * grown(&c, g.clock) {return true}
	}
	return false
}

arrive :: proc(g: ^Game) {
	if linalg.distance(g.p, target(g)) > NEAR {
		g.left = true
		return
	}
	if g.leg < 2 {
		g.leg += 1
		g.left = true
		g.events += {.Turn}
		return
	}
	if g.h > GATE {
		if g.left {g.events += {.High}; g.left = false}
		return
	}
	g.end = .Finished
	g.events += {.Finish}
}

// Miles an hour round the task.
average :: proc(g: ^Game) -> f32 {return g.end == .Finished ? g.day.task / max(g.watch, 0.01) : 0}

// The height needed to glide to a point at this speed, through still air and the wind.
needed :: proc(g: ^Game, to: V, speed: f32) -> f32 {
	d := linalg.distance(g.p, to)
	if d < 0.01 {return 0}
	along := (to.x - g.p.x) / d * wind(&g.day)
	return d / max(speed + along, 5) * 60 * (sink(speed) + STILL)
}
