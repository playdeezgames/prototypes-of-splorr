package baseball

// All Star Baseball. After "All Star Baseball" by David Bohlke (SoftSide, July 1979). From the
// listing, on the TRS-80's screen (so the ball meets the bat, and a fielder, by POINT):
//   Nine innings for two teams. The fielding side pitches (J fastball, two rows a step; K
//   change-up, one; L sinker, a wobbling one to three) and the ball drops toward the plate. The
//   batter presses D to swing (the bat sweeps through three frames), A to bunt (the bat held out)
//   or S to steal; a pitch that gets by is a strikeout (or the steal play).
//   A hit flies up and away, then half the time it's a fly ball: the fielder runs along the
//   bottom of the screen and the ball comes down from the top toward the fence; caught it's a fly
//   out, missed under the glove an error, otherwise a single, double, triple by how far it went,
//   or a home run over the fence. Otherwise a ground ball comes up from the bottom toward the
//   fielder along the top: a ground out, an error, a single or now and then a double.
//   Bunts, steals, sacrifices, squeezes and double plays are the listing's, with its chances
//   (lines 3800 to 3960, 4100 to 4150, 5000 to 5040); runners move as lines 5200 to 5530 say.
//   A scoreboard after each half inning and a box score: runs, hits, errors, hitting average.
// Readings: errors count against the fielding team (the listing files them under the team at
// bat); a game tied after nine goes on into extra innings, ending when an inning leaves it
// untied, and the bottom of the ninth or later stops once the home team leads (the listing
// plays all eighteen halves and restarts for extras).
// New here: a computer manager for either team (it pitches, swings with imperfect timing, bunts
// and steals now and then, and fields with a short delay).
// Pure rules: no platform imports.

import "proto:trs80"

MAX_HALVES :: 60

// Lines 30 to 52.
B1 := [?]u8{188, 188}
B2 := [?]u8{143, 143}
RB := [?]u8{130, 131, 131, 129}
WB := [?]u8{191}
W1 := [?]u8{131, 140, 176}
W2 := [?]u8{140, 140, 140}
W3 := [?]u8{176, 140, 131}
R1 := [?]u8{160, 26, 24, 155, 145}
F1 := [?]u8{164, 187, 177, 132, 26, 24, 24, 24, 24, 160, 134, 164}
F2 := [?]u8{128, 128, 128, 128, 128, 26, 24, 24, 24, 24, 24, 128, 128, 128, 128, 128}
F3 := [?]u8{160, 187, 177, 26, 24, 24, 24, 161, 134, 164, 129}
F5 := [?]u8{191, 26, 24, 191, 26, 24, 191, 26, 24, 191, 26, 24}

Phase :: enum {
	Pitch_Wait, // the fielding side picks a pitch
	Pitch, // the ball on its way; the batter's keys
	Hit_Flight, // lines 3220 to 3270
	Fly, // lines 3300 to 3396
	Ground, // lines 3500 to 3680
	Bunt, // line 3800's ball
	Result, // a message, then the next batter
	Half_Over, // the scoreboard
	Over,
}

Pitch_Kind :: enum {
	None,
	Fastball,
	Change_Up,
	Sinker,
}

Swing :: enum {
	None,
	Hit,
	Bunt,
	Steal,
}

Game :: struct {
	scr:        trs80.Screen,
	names:      [2]string, // visitors, home
	computer:   [2]bool,
	half:       int, // IN, from 1; odd halves the visitors bat
	runs:       [MAX_HALVES + 1]int,
	hits:       [MAX_HALVES + 1]int,
	errors:     [MAX_HALVES + 1]int, // against the team fielding in that half
	at_bats:    [MAX_HALVES + 1]int,
	outs:       int,
	on1, on2, on3: bool, // BF, BS, BT
	r:          int, // runs this half
	phase:      Phase,
	// the play in hand
	dp:         Pitch_Kind,
	s:          int, // the listing's S: 1-5 the swing, 8 steal, 9 bunt
	x, y:       int,
	fx:         int, // fielder column (P)
	q:          int, // fielder row address (Q)
	sx, ss, x1: int,
	ht, xx, zh: int, // hit kind, out flag, kind of out
	frame:      int,
	bx, by:     int, // the ball's last lit position, cleared on the next frame (-1 none)
	msg:        [3]string, // what the listing prints at 320, 450 and 960
	// the computer's plan
	cpu_press:  int, // frame (y) at which it swings, -1 none
	cpu_swing:  Swing,
	cpu_lag:    int,
	rng:        u64,
}

next_random :: proc(g: ^Game) -> f32 {
	x := g.rng
	x ~= x << 13
	x ~= x >> 7
	x ~= x << 17
	g.rng = x
	return f32(x >> 40) / f32(1 << 24)
}

rnd :: proc(g: ^Game, n: int) -> int {
	return 1 + min(n - 1, int(next_random(g) * f32(n)))
}

init :: proc(g: ^Game, visitors, home: string, computer: [2]bool, seed: u64) {
	g^ = {}
	g.rng = seed | 1
	for _ in 0 ..< 4 {next_random(g)}
	g.names = {visitors, home}
	g.computer = computer
	g.half = 1
	start_half(g)
}

batting :: proc(g: ^Game) -> int {
	return g.half % 2 == 1 ? 0 : 1
}

fielding :: proc(g: ^Game) -> int {
	return 1 - batting(g)
}

inning :: proc(g: ^Game) -> int {
	return (g.half + 1) / 2
}

// Runs in finished halves plus the half in hand.
total :: proc(g: ^Game, team: int) -> int {
	t := 0
	for h := 1 + team; h <= MAX_HALVES; h += 2 {
		if h < g.half || (h == g.half && (g.phase == .Half_Over || g.phase == .Over)) {t += g.runs[h]}
	}
	if (g.half % 2 == 1) == (team == 0) && g.phase != .Half_Over && g.phase != .Over {t += g.r}
	return t
}

start_half :: proc(g: ^Game) {
	g.outs = 0
	g.on1, g.on2, g.on3 = false, false, false
	g.r = 0
	next_batter(g)
}

// Line 2000: the field, the bases and runners, the batter.
draw_field :: proc(g: ^Game) {
	s := &g.scr
	trs80.cls(s)
	trs80.print_at(s, 31, string(B2[:]))
	trs80.print_at(s, 273, string(B1[:]))
	trs80.print_at(s, 301, string(B1[:]))
	trs80.print_at(s, 158, string(RB[:]))
	trs80.print_at(s, 606, string(WB[:]))
	y := 26
	for x := 69; x <= 117; x += 4 {trs80.set(s, x, y); y -= 2}
	y = 26
	for x := 58; x >= 10; x -= 4 {trs80.set(s, x, y); y -= 2}
	if g.on1 {trs80.print_at(s, 171, string(R1[:]), false, 2)}
	if g.on2 {trs80.print_at(s, 27, string(R1[:]), false, 2)}
	if g.on3 {trs80.print_at(s, 336, string(R1[:]), false, 2)}
}

next_batter :: proc(g: ^Game) {
	g.ht = 0
	g.zh = 0
	g.xx = 0
	g.dp = .None
	g.s = 0
	g.msg = {}
	draw_field(g)
	g.bx = -1
	g.phase = .Pitch_Wait
}

// J, K or L.
pitch :: proc(g: ^Game, k: Pitch_Kind) {
	if g.phase != .Pitch_Wait || k == .None {return}
	g.dp = k
	g.y = 7
	g.s = 0
	g.frame = 0
	g.phase = .Pitch
	if g.computer[batting(g)] {plan_at_bat(g)}
}

// A, S or D while the ball is coming (line 3050).
batter_key :: proc(g: ^Game, w: Swing) {
	if g.phase != .Pitch {return}
	switch w {
	case .Bunt:
		g.s = 9
	case .Steal:
		g.s = 8
	case .Hit:
		g.s = 1
	case .None:
	}
}

// One frame of whatever is in play. dir is the fielder's held arrow (-1, 0 or 1).
tick :: proc(g: ^Game, dir: int) {
	g.frame += 1
	switch g.phase {
	case .Pitch:
		pitch_frame(g)
	case .Hit_Flight:
		hit_frame(g)
	case .Fly:
		fly_frame(g, g.computer[fielding(g)] ? cpu_field(g) : dir)
	case .Ground:
		ground_frame(g, g.computer[fielding(g)] ? cpu_field(g) : dir)
	case .Bunt:
		bunt_frame(g)
	case .Pitch_Wait, .Result, .Half_Over, .Over:
	}
}

// The listing lights the ball and puts it out within one pass; here it stays lit until the next
// frame so that it can be seen between frames.
clear_ball :: proc(g: ^Game) {
	if g.bx >= 0 {
		trs80.reset(&g.scr, g.bx, g.by)
		trs80.reset(&g.scr, g.bx + 1, g.by)
	}
	g.bx = -1
}

light_ball :: proc(g: ^Game) {
	trs80.set(&g.scr, g.x, g.y, 1)
	trs80.set(&g.scr, g.x + 1, g.y, 1)
	g.bx, g.by = g.x, g.y
}

// Lines 3040 to 3150.
pitch_frame :: proc(g: ^Game) {
	s := &g.scr
	if g.computer[batting(g)] {cpu_bat(g)}
	clear_ball(g)
	g.x = 63
	light_ball(g)
	if g.s >= 1 && g.s != 8 {
		if g.s == 9 {
			trs80.print_at(s, 606, string(W2[:]))
		} else {
			switch g.s {
			case 1:
				trs80.print_at(s, 606, string(W1[:]))
			case 2:
				trs80.print_at(s, 606, string(W2[:]))
			case 3:
				trs80.print_at(s, 606, string(W3[:]))
			case 4:
				trs80.print_at(s, 606, "   ")
			}
			g.s = min(g.s + 1, 5)
		}
	}
	if trs80.point(s, 63, g.y + 1) {
		contact(g)
		return
	}
	if g.y > 31 {
		got_by(g)
		return
	}
	g.y += 1
	if g.dp == .Fastball {g.y += 1} else if g.dp == .Sinker && g.y < 26 {g.y += rnd(g, 3) - 1}
}

// Lines 3200 to 3220.
contact :: proc(g: ^Game) {
	if g.s == 9 {
		g.x = 63
		g.y = 27
		g.phase = .Bunt
		return
	}
	g.at_bats[g.half] += 1
	for {
		g.sx = rnd(g, 3) - 2
		if g.sx != 0 {break}
	}
	g.x = 63
	g.ss = rnd(g, 3)
	g.phase = .Hit_Flight
}

hit_frame :: proc(g: ^Game) {
	s := &g.scr
	trs80.reset(s, g.x, g.y)
	trs80.reset(s, g.x + 1, g.y)
	if g.ss == 1 {g.x += g.sx * 2} else if g.ss == 2 {g.x += g.sx}
	if rnd(g, 2) == 1 {g.y -= 1}
	g.y -= 1
	if g.y < 14 {
		start_fielding(g)
		return
	}
	trs80.set(s, g.x, g.y, 1)
	trs80.set(s, g.x + 1, g.y, 1)
}

start_fielding :: proc(g: ^Game) {
	s := &g.scr
	trs80.cls(s)
	g.bx = -1
	g.frame = 0
	g.cpu_lag = 3 + rnd(g, 3)
	if rnd(g, 2) == 1 {
		// line 3310: a fly ball
		g.fx = rnd(g, 50)
		g.q = 832
		g.x = rnd(g, 30)
		g.y = rnd(g, 7)
		g.x1 = rnd(g, 4)
		g.msg[0] = "F L Y   B A L L"
		trs80.print_at(s, 829, string(F5[:]))
		g.phase = .Fly
	} else {
		// line 3500: a ground ball
		g.x = rnd(g, 80) + 22
		g.y = rnd(g, 4) == 1 ? 40 : 41
		g.fx = rnd(g, 50) + 5
		g.q = 64
		g.sx = rnd(g, 3) - 2
		g.msg[0] = "GROUND BALL"
		g.phase = .Ground
	}
}

fly_frame :: proc(g: ^Game, dir: int) {
	s := &g.scr
	clear_ball(g)
	light_ball(g)
	if g.x > 119 {
		g.xx = 0
		fly_landed(g)
		return
	}
	trs80.print_at(s, g.fx + g.q - 1, string(F2[:]))
	if dir > 0 {g.fx = min(g.fx + 1, 56)} else if dir < 0 {g.fx = max(g.fx - 1, 3)}
	trs80.print_at(s, g.fx + g.q, string(F1[:]), false, 3)
	if trs80.point(s, g.x, g.y + 1) {
		g.xx = 1
		g.zh = 1
		g.msg[0] = "F L Y   O U T !"
		resolve(g)
		return
	}
	g.x += g.x1
	g.y += 1
	if g.x > 124 || g.y > 41 {
		g.xx = 0
		fly_landed(g)
		return
	}
	if rnd(g, 3) == 1 {g.y += 1}
}

// Lines 3400 to 3460.
fly_landed :: proc(g: ^Game) {
	if g.x < 2 * g.fx || g.x > 2 * g.fx + 6 {
		g.msg[0] = "B A S E   H I T !!!"
		g.hits[g.half] += 1
		switch {
		case g.y < 36:
			g.ht = 4
			g.msg[1] = "H O M E   R U N  !!"
		case g.x > 116:
			g.ht = 3
			g.msg[1] = "T R I P L E  !!"
		case g.x > 60:
			g.ht = 2
			g.msg[1] = "D O U B L E  !"
		case:
			g.ht = 1
			g.msg[1] = "S I N G L E  !"
		}
	} else {
		g.msg[2] = "***    E R R O R    ***"
		g.errors[g.half] += 1
		g.ht = 1
	}
	resolve(g)
}

ground_frame :: proc(g: ^Game, dir: int) {
	s := &g.scr
	clear_ball(g)
	light_ball(g)
	trs80.print_at(s, g.fx + g.q, string(F2[:]))
	if dir < 0 {g.fx = max(g.fx - 2, 4)} else if dir > 0 {g.fx = min(g.fx + 2, 58)}
	trs80.print_at(s, g.fx + g.q, string(F3[:]), false, 3)
	if trs80.point(s, g.x, g.y - 1) {
		g.msg[0] = "G R O U N D   O U T"
		g.xx = 1
		g.zh = 2
		resolve(g)
		return
	}
	if g.y < 3 || g.x > 125 || g.x < 2 {
		// line 3700
		if g.x > 2 * g.fx - 1 && g.x < 2 * g.fx + 8 && rnd(g, 2) == 1 {
			g.msg[0] = "***    E R R O R    ***"
			g.ht = 1
			g.xx = 0
			g.errors[g.half] += 1
		} else {
			g.msg[0] = "B A S E   H I T"
			g.xx = 0
			g.ht = 1
			g.hits[g.half] += 1
			if rnd(g, 3) == 1 {g.ht = 2; g.msg[1] = "D O U B L E"}
		}
		resolve(g)
		return
	}
	g.x += g.sx
	g.y -= 2
	if g.y > 9 && rnd(g, 2) == 1 {g.y -= 1}
}

// Line 3800's little hop, then lines 3810 to 3960.
bunt_frame :: proc(g: ^Game) {
	s := &g.scr
	trs80.reset(s, g.x, g.y)
	trs80.reset(s, g.x + 1, g.y)
	g.y -= 1
	g.x += rnd(g, 3) - 2
	trs80.set(s, g.x, g.y, 1)
	trs80.set(s, g.x + 1, g.y, 1)
	if g.y > 23 {return}
	switch {
	case !g.on3 && !g.on1 && !g.on2 && rnd(g, 3) == 1:
		g.msg[2] = "HUSTLED FOR A SINGLE !"
		g.ht = 1
		g.xx = 0
		g.hits[g.half] += 1
	case g.on3 && !g.on1 && rnd(g, 2) == 1:
		g.msg[2] = "SUICIDE SUCCESSFUL !"
		g.ht = 1
		g.xx = 0
	case !g.on3 && g.on1 && g.outs < 2 && rnd(g, 4) < 4:
		g.msg[2] = "SACRIFICE SUCCESSFUL"
		if g.on2 {g.on3 = true}
		g.on2 = true
		g.on1 = false
		g.xx = 1
	case !g.on1 && g.on3:
		g.msg[2] = "SUICIDE FAILED !"
		g.on1 = true
		g.xx = 1
		g.on3 = false
	case g.on1 && g.on2 && !g.on3 && g.outs < 2 && rnd(g, 4) < 4:
		g.msg[2] = "DOUBLE SACRIFICE !!!"
		g.on1 = false
		g.on3 = true
		g.xx = 1
	case !g.on1 && !g.on3 && g.on2 && rnd(g, 3) < 3 && g.outs < 2:
		g.msg[2] = "SACRIFICE SUCCESSFUL !"
		g.on3 = true
		g.on2 = false
		g.xx = 1
	case:
		g.msg[2] = "BUNT ATTEMPT FAILED !"
		g.xx = 1
	}
	resolve(g)
}

// Lines 4000 to 4150: the pitch got by.
got_by :: proc(g: ^Game) {
	if g.s != 8 {
		g.at_bats[g.half] += 1
		g.msg[2] = "STRUCK OUT !"
		g.xx = 1
		resolve(g)
		return
	}
	switch {
	case !g.on1 && !g.on2 && !g.on3:
		g.msg[2] = "STRUCK OUT !"
		g.xx = 1
	case g.on2:
		g.msg[2] = "STEAL ATTEMPT FAILED !"
		g.on2 = false
		g.xx = 1
	case g.on1 && g.on3 && rnd(g, 3) == 1:
		g.msg[2] = "DOUBLE STEAL SUCCESSFUL !"
		g.ht = 1
		g.xx = 0
	case g.on1 && !g.on3 && rnd(g, 2) == 1:
		g.msg[2] = "RUNNER STEALS SECOND !"
		g.outs -= 1
		g.on1 = false
		g.on2 = true
		g.xx = 1
	case g.on1:
		g.msg[2] = "RUNNER PICKED OFF !"
		g.xx = 1
		g.on1 = false
	case:
		g.msg[2] = "RUNNER PICKED OFF !"
		g.xx = 1
		g.on3 = false
	}
	resolve(g)
}

// Lines 5000 to 5530: the out, or the runners round the bases.
resolve :: proc(g: ^Game) {
	if g.xx == 1 {
		g.outs += 1
		switch {
		case g.zh == 2 && g.on1 && g.outs < 2 && rnd(g, 4) < 4:
			g.outs += 1
			g.on1 = false
			g.msg[1] = "D O U B L E   P L A Y !!"
		case g.zh == 1 && g.outs < 2 && g.on3:
			g.r += 1
			g.on3 = false
			g.msg[1] = "S A C R I F I C E   R U N"
		case g.zh == 2 && g.on1 && g.on2 && g.outs < 2 && rnd(g, 4) < 4:
			g.outs += 1
			g.on1 = false
			g.on2 = false
			g.on3 = true
			g.msg[1] = "D O U B L E   P L A Y !"
		}
	} else {
		if g.ht <= 0 {
			g.ht = 1
			g.msg[2] = "S I N G L E !"
		}
		advance(g)
	}
	g.phase = .Result
}

advance :: proc(g: ^Game) {
	switch g.ht {
	case 1:
		if g.on3 {g.r += 1; g.on3 = false}
		if g.on2 {g.on3 = true; g.on2 = false}
		if g.on1 {g.on2 = true}
		g.on1 = true
	case 2:
		if g.on3 {g.r += 1; g.on3 = false}
		if g.on2 {g.r += 1}
		if g.on1 {g.on3 = true; g.on1 = false}
		g.on2 = true
	case 3:
		if g.on3 {g.r += 1}
		if g.on2 {g.r += 1; g.on2 = false}
		if g.on1 {g.r += 1; g.on1 = false}
		g.on3 = true
	case 4:
		g.r += 1
		if g.on3 {g.r += 1; g.on3 = false}
		if g.on2 {g.r += 1; g.on2 = false}
		if g.on1 {g.r += 1; g.on1 = false}
	}
}

// After the result: the next batter, or the end of the half (line 500).
next :: proc(g: ^Game) {
	switch g.phase {
	case .Result:
		walk_off := g.half >= 18 && g.half % 2 == 0 && total(g, 1) > total(g, 0)
		if g.outs >= 3 || walk_off {
			g.runs[g.half] = g.r
			g.r = 0
			g.phase = .Half_Over
		} else {
			next_batter(g)
		}
	case .Half_Over:
		if game_done(g) {
			g.phase = .Over
			return
		}
		g.half += 1
		start_half(g)
	case .Pitch_Wait, .Pitch, .Hit_Flight, .Fly, .Ground, .Bunt, .Over:
	}
}

game_done :: proc(g: ^Game) -> bool {
	v, h := total(g, 0), total(g, 1)
	if g.half >= MAX_HALVES {return true}
	if g.half >= 17 && g.half % 2 == 1 && h > v {return true} // no need for the home half
	if g.half >= 18 && g.half % 2 == 0 && v != h {return true}
	return false
}

// ---- the computer manager ----

cpu_pitch :: proc(g: ^Game) -> Pitch_Kind {
	return Pitch_Kind(rnd(g, 3))
}

// Decides at the pitch: steal, bunt or swing, and when to swing.
plan_at_bat :: proc(g: ^Game) {
	g.cpu_swing = .Hit
	g.cpu_press = -1
	if g.on1 && !g.on2 && !g.on3 && next_random(g) < 0.12 {g.cpu_swing = .Steal; return}
	if (g.on1 || g.on3) && g.outs < 2 && next_random(g) < 0.15 {g.cpu_swing = .Bunt; return}
	// the right moment is when the ball is a few rows above the bat; it misjudges now and then
	good: [3]int = {25, 25, 24}
	switch g.dp {
	case .Fastball:
		good = {23, 25, 27}
	case .Change_Up:
		good = {25, 26, 27}
	case .Sinker:
		good = {24, 25, 26}
	case .None:
	}
	g.cpu_press = good[rnd(g, 3) - 1]
	if next_random(g) < 0.35 {g.cpu_press += rnd(g, 5) - 3}
}

cpu_bat :: proc(g: ^Game) {
	switch g.cpu_swing {
	case .Steal:
		if g.s == 0 {g.s = 8}
	case .Bunt:
		if g.s == 0 && g.y >= 15 {g.s = 9}
	case .Hit:
		if g.s == 0 && g.y >= g.cpu_press {g.s = 1}
	case .None:
	}
}

// Runs the fielder toward where the ball is heading, after a moment to read it.
cpu_field :: proc(g: ^Game) -> int {
	if g.frame < g.cpu_lag || next_random(g) < 0.15 {return 0}
	target := 0
	if g.phase == .Fly {
		// where it comes down: it falls about 1.33 rows a frame from y to the fielder's row
		frames := max(0, (39 - g.y) * 3 / 4)
		lx := g.x + g.x1 * frames
		if lx > 119 {lx = 119}
		target = lx / 2 - 1
	} else {
		frames := max(0, (g.y - 5) / 2)
		target = (g.x + g.sx * frames) / 2 - 1
	}
	if target > g.fx {return 1}
	if target < g.fx {return -1}
	return 0
}
