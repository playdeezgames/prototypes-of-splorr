#+build js
package main

// Catacombs of the Phantoms' page: the room you are in, a ring of the level's fifteen rooms, and what can be done.
// Rules in ../game.

import "base:runtime"
import "core:fmt"
import "core:math"
import "core:strconv"
import game "../game"
import "proto:gfx"

W :: 512
H :: 480
BG :: 0x100c14
TEXT :: 0xe8e0d8
DIM :: 0x988ca0
WHITE :: 0xffffff
GOLD :: 0xf6c040
BTN :: 0x3c2c4c
INK :: 0x140e18
GOOD :: 0x80e090
BAD :: 0xff7860
WATER :: 0xe05060

FOES := [game.Foe]string{.None = "", .Goblin = "GOBLIN", .Wolf = "WOLF", .Orc = "ORC", .Bear = "BEAR", .Ogre = "OGRE", .Troll = "TROLL", .Gargoyle = "GARGOYLE", .Demon = "DEMON", .Giant = "GIANT"}
TRAPS := [game.Trap]string{.None = "", .Blade = "A POISONED BLADE", .Fire = "FIRE", .Boulder = "A BOULDER", .Gas = "POISON GAS"}

Act :: enum {None, Fight, Chest, Drink, Talk, Leave, Worm, Mirror, Slate, Vial, Menu, Play, Rules, Back}
ID_ROOM :: 100
ID_LEVEL :: 200

App :: struct {
	page:   enum {Title, Rules, Play},
	g:      game.Game,
	view:   int, // the level on the map
	typed:  int, // a room number so far, or -1
	t:      f32,
	shake:  f32,
	flash:  f32,
	rest:   f32,
	best:   int,
	homes:  int,
	record: bool,
}
app: App

stored :: proc(key: string) -> int {
	buf: [16]u8
	if v, ok := gfx.store_get(key, buf[:]); ok {
		if n, nok := strconv.parse_int(v); nok {return n}
	}
	return 0
}

main :: proc() {
	app.best, app.homes = stored("best"), stored("goddess")
	app.typed = -1
}

play :: proc() {
	game.start(&app.g, u64(gfx.now_ms()) ~ u64(gfx.random() * 1e9))
	app.page, app.view, app.typed, app.record = .Play, 1, -1, false
	for f, i in ([4]f32{147, 139, 131, 98}) {gfx.tone(f, 260, .Triangle, 0.1, f32(i) * 230)}
}

// Puts sound to what just happened.
heard :: proc() {
	g := &app.g
	app.view = game.depth(g.at)
	app.typed = -1
	for n in g.note[:g.notes] {
		#partial switch n.kind {
		case .Came: gfx.tone(120, 50, .Triangle, 0.08); gfx.tone(100, 60, .Triangle, 0.08, 120)
		case .Blows, .Foe_First:
			gfx.noise(70, 0.1); gfx.tone(220, 60, .Saw, 0.05)
			app.flash = 0.15
			if n.b > 0 {gfx.noise(90, 0.1, 160); app.shake = 0.3}
		case .Hurt_Running, .Trapped, .Stabbed: gfx.tone(160, 200, .Saw, 0.07); gfx.noise(200, 0.12); app.shake = 0.4
		case .Killed, .Stoned: for i in 0 ..< 4 {gfx.tone(300 - f32(i) * 50, 90, .Square, 0.05, 150 + f32(i) * 80)}
		case .Gold: for i in 0 ..< 4 {gfx.tone(1200 + f32(i % 2) * 300, 40, .Square, 0.04, f32(i) * 50)}
		case .Drank: for i in 0 ..< 5 {gfx.tone(400 + f32(i) * 90, 80, .Sine, 0.08, f32(i) * 70)}
		case .Tremor: gfx.noise(1200, 0.2); app.shake = 1.2
		case .Mirror, .Vial, .Slate, .Mirror_Shows, .Healing_At: gfx.tone(660, 120, .Sine, 0.08); gfx.tone(880, 200, .Sine, 0.08, 120)
		case .Dug: gfx.noise(500, 0.1)
		case .Goddess: for f, i in ([6]f32{392, 494, 587, 784, 988, 1175}) {gfx.tone(f, 220, .Square, 0.05, f32(i) * 140)}
		case .Dead: for i in 0 ..< 6 {gfx.tone(260 - f32(i) * 30, 200, .Triangle, 0.1, 200 + f32(i) * 180)}
		}
	}
	if g.end == .None {return}
	app.rest = 0.8
	if s := game.score(g); s > app.best {app.best = s; app.record = true; gfx.store_set("best", fmt.tprintf("%d", s))}
	if g.end != .Dead {
		for f, i in ([4]f32{262, 330, 392, 523}) {gfx.tone(f, 200, .Square, 0.05, f32(i) * 150)}
		if g.hers {app.homes += 1; gfx.store_set("goddess", fmt.tprintf("%d", app.homes))}
	}
}

can :: proc(a: Act) -> bool {
	g := &app.g
	if g.end != .None {return false}
	#partial switch a {
	case .Fight: return game.here(g).foe != .None
	case .Chest: return game.chest(g)
	case .Drink: return game.fountain(g)
	case .Talk: return game.phantom(g)
	case .Leave: return game.can_leave(g)
	case .Worm: return game.can_dig(g)
	case .Mirror: return g.mirror && !g.looked && !g.shown
	case .Slate: return g.slate > 0
	case .Vial: return g.vials > 0 && game.here(g).foe == .Gargoyle
	}
	return false
}

do_it :: proc(a: Act) {
	g := &app.g
	#partial switch a {
	case .Menu: app.page = .Title; return
	case .Play: if app.page != .Play || g.end != .None && app.rest <= 0 {play()}; return
	case .Rules: app.page = .Rules; return
	case .Back: app.page = .Title; return
	}
	if app.page != .Play || !can(a) {return}
	#partial switch a {
	case .Fight: game.fight(g)
	case .Chest: game.take(g)
	case .Drink: game.drink(g)
	case .Talk: game.talk(g)
	case .Leave: game.leave(g)
	case .Worm: game.worm(g)
	case .Mirror: game.look_in_mirror(g)
	case .Slate: game.read_slate(g)
	case .Vial: game.use_vial(g)
	}
	heard()
}

go :: proc(to: int) {
	if app.page != .Play || app.g.end != .None {return}
	if to < 0 || to >= game.ROOMS || !game.open(&app.g, to) {gfx.tone(140, 90, .Square, 0.05); app.typed = -1; return}
	game.move(&app.g, to)
	heard()
}

@(export)
step :: proc(dt: f64) -> bool {
	d := f32(min(dt, 0.1))
	app.t += d
	app.shake = max(app.shake - d, 0)
	app.flash = max(app.flash - d, 0)
	app.rest = max(app.rest - d, 0)
	draw()
	free_all(context.temp_allocator)
	return true
}

@(export)
on_key :: proc "c" (code: i32, down: i32) {
	context = runtime.default_context()
	defer free_all(context.temp_allocator)
	if down != 1 {return}
	c := int(code)
	if app.page != .Play {
		switch c {
		case gfx.KEY_ENTER: play()
		case 'R', 'H': app.page = app.page == .Rules ? .Title : .Rules
		case gfx.KEY_ESCAPE: app.page = .Title
		}
		return
	}
	switch c {
	case gfx.KEY_ESCAPE: if app.typed >= 0 {app.typed = -1} else {do_it(.Menu)}
	case gfx.KEY_ENTER: if app.g.end != .None {do_it(.Play)} else if app.typed >= 0 {go(app.typed)}
	case gfx.KEY_BACKSPACE: app.typed = app.typed >= 10 ? app.typed / 10 : -1
	case '0' ..= '9': app.typed = app.typed < 0 || app.typed > 9 ? c - '0' : app.typed * 10 + c - '0'
	case 'F': do_it(.Fight)
	case 'C': do_it(.Chest)
	case 'D': do_it(.Drink)
	case 'T': do_it(.Talk)
	case 'L': do_it(.Leave)
	case 'W': do_it(.Worm)
	case 'M': do_it(.Mirror)
	case 'S': do_it(.Slate)
	case 'V': do_it(.Vial)
	}
}

@(export)
on_pointer :: proc "c" (x, y: f32, kind: i32) {
	context = runtime.default_context()
	defer free_all(context.temp_allocator)
	if kind != 0 {return}
	id := gfx.hit(x, y)
	if id >= ID_LEVEL {app.view = id - ID_LEVEL} else if id >= ID_ROOM {go(id - ID_ROOM)} else if id > 0 {do_it(Act(id))}
}

// ---- drawing ----

GOBLIN := [12]string{"............", "g...gggg...g", "ggggggggggg.", ".ggyggggyg..", "..gggggggg..", "..ggwkkwgg..", "...gggggg...", "..bbbbbbbb..", ".gbbbbbbbbg.", ".g.bbbbbb.g.", "...gg..gg...", "...kk..kk..."}
WOLF := [12]string{"............", "s..s........", "ssss........", "sysss......s", "sssssss...ss", "wksssssssss.", "..ssssssss..", "...sssssss..", "...ss..sss..", "...s...s.s..", "...s...s.s..", "..ss..ss.s.."}
ORC := [12]string{"...oooooo...", "..oooooooo..", "..oroooroo..", "..oooooooo..", "..owkkkkwo..", "...oooooo...", ".ssssssssss.", "oosssssssson", "oo.ssssss.on", "oo.bbbbbb.on", "...oo..oo..n", "...kk..kk..."}
BEAR := [12]string{".bb......bb.", ".bbbbbbbbbb.", "..bbbbbbbb..", "..bkbbbbkb..", "..bbttttbb..", "..bbtkktbb..", ".bbbbwwbbbb.", "bbbbbbbbbbbb", "wbbbttttbbbw", ".bbbttttbbb.", ".bbbbbbbbbb.", ".bbb....bbb."}
OGRE := [12]string{"....tttt....", "...tttttt...", "...tktktt...", "...tttttt...", "...twkkwt...", ".tttttttttt.", "tttbbbbbbttt", "tt.bbbbbb.tt", "tt.bbbbbb.nn", "...bbbbbb.nn", "...tt..tt.nn", "..ttt..ttt.."}
TROLL := [12]string{"..e.eeee.e..", "..eeeeeeee..", "..eyeeeeye..", "...eeggee...", "...ewkkwe...", ".eeeeeeeeee.", "eeeeeeeeeeee", "ee.eeeeee.ee", "ee.eeeeee.ee", "ee.bbbbbb.ee", "...ee..ee...", "..eee..eee.."}
GARGOYLE := [12]string{"s..s....s..s", "ss.ssssss.ss", "ssssrssrssss", "ssssssssssss", "sss.swws.sss", "ss.ssssss.ss", "s.ssssssss.s", "..ssssssss..", "..ss.ss.ss..", "...ssssss...", "..ss.ss.ss..", ".cccccccccc."}
DEMON := [12]string{"w..........w", "ww.rrrrrr.ww", ".wrrrrrrrrw.", "..ryrrrryr..", "..rrrrrrrr..", "..rwkwwkwr..", "r..rrrrrr..r", "rrrrrrrrrrrr", "rr.rrrrrr.rr", "r..rrrrrr..r", "...rr..rr...", "...kk..kk..."}
GIANT := [12]string{"...hhhhhh...", "..hhtttthh..", "..htkttkth..", "..hhttttdh..", "...hhkkhh...", "..tthhhhtt..", "ttbbbhhbbbtt", "ttbbbbbbbbtt", "tt.bbbbbb.nn", ".t.cccccc.nn", "...tt..tt.nn", "..ttt..ttt.."}
GHOST := [12]string{"....kkkk....", "...kkkkkk...", ".kkkkkkkkkk.", "...v....v...", "...vu..uv...", "...v....v...", "..ccvvvvcc..", ".cccccccccc.", ".cc.cccc.cc.", ".cc.cccc.cc.", "..cccccccc..", "..cccccccc.."}
CHEST := [9]string{"..bbbbbbbb..", ".bbbbbbbbbb.", "bbbbbbbbbbbb", "nnnnnyynnnnn", "bbbbbyybbbbb", "bbbbbbbbbbbb", "bbbbbbbbbbbb", "nnnnnnnnnnnn", "............"}
BASIN := [10]string{".....ss.....", "....rssr....", "...r.ss.r...", "..r..ss..r..", ".r...ss...r.", "ssrrrrrrrrss", ".ssssssssss.", "...ssssss...", "....ssss....", "..ssssssss.."}
LADY := [12]string{"...y.yy.y...", "...yyyyyy...", "....yyyy....", "....ykky....", "....yyyy....", ".....yy.....", "y..yyyyyy..y", ".yyyyyyyyyy.", "....yyyy....", "...yyyyyy...", "..yyyyyyyy..", ".cccccccccc."}

ink :: proc(c: u8) -> u32 {
	switch c {
	case 'g': return 0x70b040
	case 'y': return 0xffd840
	case 'k': return 0x181418
	case 'w': return 0xf4f0e0
	case 'b': return 0x8a5a30
	case 's': return 0x9098a0
	case 'o': return 0x588858
	case 'r': return 0xe03838
	case 'n': return 0xb89048
	case 't': return 0xe0b088
	case 'e': return 0x508878
	case 'h': return 0xc06828
	case 'd': return 0xe0b088
	case 'c': return 0x605868
	case 'v': return 0x706088
	case 'u': return 0xc0f0ff
	}
	return WHITE
}

sprite :: proc(rows: []string, x, y, s: int, white := false) {
	for r, j in rows {for i in 0 ..< len(r) {if r[i] != '.' {gfx.rect(x + i * s, y + j * s, s, s, white ? WHITE : ink(r[i]))}}}
}

foe_art :: proc(f: game.Foe) -> []string {
	switch f {
	case .None: return nil
	case .Goblin: return GOBLIN[:]
	case .Wolf: return WOLF[:]
	case .Orc: return ORC[:]
	case .Bear: return BEAR[:]
	case .Ogre: return OGRE[:]
	case .Troll: return TROLL[:]
	case .Gargoyle: return GARGOYLE[:]
	case .Demon: return DEMON[:]
	case .Giant: return GIANT[:]
	}
	return nil
}

WALL := [4][2]u32{{0x3a3444, 0x2c2836}, {0x2c3c44, 0x223038}, {0x44342c, 0x342822}, {0x442430, 0x321a24}}

room :: proc() {
	g := &app.g
	r := game.here(g)
	dx := app.shake > 0 ? int(math.sin(app.t * 70) * 4) : 0
	wall := WALL[game.depth(g.at) - 1]
	for y in 0 ..< 8 {for x in 0 ..< 18 {
		gfx.rect(x * 32 - (y % 2) * 16 + 1 + dx, 20 + y * 14 + 1, 30, 12, (x * 7 + y * 3 + g.at) % 5 == 0 ? wall[1] : wall[0])
	}}
	gfx.rect(0, 132, W, 40, 0x1e1822)
	for i in 0 ..< 8 {gfx.rect((i * 71 + g.at * 13) % W, 138 + i * 4, 30, 2, 0x2c2430)}
	// torches, and the doorways
	for x in ([2]int{24, 480}) {
		gfx.rect(x, 62, 6, 22, 0x705028)
		f := int(app.t * 9 + f32(x)) % 3
		gfx.rect(x - 3, 50 - f, 12, 13 + f, 0xf08020); gfx.rect(x, 54 - f, 6, 8, 0xffe070)
	}
	door :: proc(x, y, w, h: int, c: u32) {gfx.rect(x - 3, y - 4, w + 6, h + 4, c); gfx.rect(x, y, w, h, 0x08060a)}
	n := 0
	up, down := false, false
	for b in 0 ..< game.ROOMS {if g.tunnel[g.at][b] {n += 1}; if g.stair[g.at][b] {if b < g.at {up = true} else {down = true}}}
	for i in 0 ..< min(n, 3) {door(50 + i * 44, 92, 24, 40, 0x585064)}
	for i in 0 ..< 5 {
		if up {gfx.rect(190 + i * 8 + dx, 124 - i * 9, 9, 8 + i * 9, 0x746c80)}
		if down {gfx.rect(432 + i * 9, 134 + i * 6, 46 - i * 9, 5, 0x746c80); gfx.rect(432 + i * 9, 139 + i * 6, 46 - i * 9, 1, 0x08060a)}
	}
	if g.at == 0 {
		gfx.rect(430, 76, 46, 56, 0xa89878); gfx.rect(434, 80, 38, 52, 0x80c8f0); gfx.rect(434, 116, 38, 16, 0x58a048); gfx.rect(458, 84, 9, 9, 0xfff0a0)
	}
	if r.fountain {sprite(BASIN[:], 346, 98, 5)}
	if r.gold > 0 || r.trap != .None && !g.opened {sprite(CHEST[:], 60, 126, 4)}
	bob := int(math.sin(app.t * 3) * 2)
	if r.foe != .None {
		s := r.foe == .Giant ? 10 : 7
		sprite(foe_art(r.foe), W / 2 - 6 * s + dx, 156 - 12 * s + bob, s, app.flash > 0)
	} else if g.at == g.goddess {
		sprite(LADY[:], W / 2 - 42, 72, 7)
	} else if r.ghost != .None {
		sprite(GHOST[:], W / 2 - 36, 68 + bob * 2, 6)
	}
}

// ---- the map ----

MX :: 152
MY :: 371

place :: proc(room: int) -> (x, y: int) {
	a := f32(room % game.LEVEL) / game.LEVEL * 2 * math.PI - math.PI / 2
	return MX + int(math.cos(a) * 128), MY + int(math.sin(a) * 93)
}

dots :: proc(x0, y0, x1, y1: int, c: u32, bold: bool) {
	n := max(abs(x1 - x0), abs(y1 - y0)) / (bold ? 4 : 7)
	for i in 1 ..< n {gfx.rect(x0 + (x1 - x0) * i / n - 1, y0 + (y1 - y0) * i / n - 1, 2, 2, c)}
}

chart :: proc() {
	g := &app.g
	first := (app.view - 1) * game.LEVEL
	for l in 1 ..= 4 {
		x := 4 + (l - 1) * 76
		mine := l == game.depth(g.at)
		gfx.rect(x, 240, 72, 20, l == app.view ? 0x705090 : BTN)
		gfx.text_c(x + 36, 246, fmt.tprintf("LEVEL %d", l), mine ? GOLD : TEXT)
		gfx.zone(x, 236, 76, 26, ID_LEVEL + l)
	}
	for a in first ..< first + game.LEVEL {
		for b in a + 1 ..< first + game.LEVEL {
			if !g.known[a][b] && !g.known[b][a] || !g.tunnel[a][b] {continue}
			if a == g.at || b == g.at {continue}
			ax, ay := place(a); bx, by := place(b)
			dots(ax, ay, bx, by, 0x50485c, false)
		}
	}
	for b in first ..< first + game.LEVEL {
		if g.tunnel[g.at][b] {ax, ay := place(g.at); bx, by := place(b); dots(ax, ay, bx, by, GOLD, true)}
	}
	for i in first ..< first + game.LEVEL {
		x, y := place(i)
		r := &g.room[i]
		go_to := game.open(g, i) && g.end == .None
		here := i == g.at
		gfx.rect(x - 17, y - 12, 34, 24, here ? GOLD : r.seen ? 0x584868 : 0x28202e)
		gfx.frame(x - 17, y - 12, 34, 24, go_to ? GOLD : 0x80708c)
		gfx.text_c(x, y - 9, i == 0 && r.seen ? "OUT" : fmt.tprintf("%d", i), here ? INK : go_to ? WHITE : r.seen ? TEXT : 0x80708c)
		if g.shown && i == g.goddess {gfx.rect(x - 2, y - 20, 5, 9, 0xffe060); gfx.rect(x - 5, y - 17, 11, 3, 0xffe060)}
		if r.seen {
			// what you left there: a foe, a chest, a fountain, a phantom, stairs
			k := x - 13
			mark :: proc(k: ^int, y: int, c: u32) {gfx.rect(k^ - 1, y + 1, 7, 7, INK); gfx.rect(k^, y + 2, 5, 5, c); k^ += 7}
			if r.foe != .None {mark(&k, y, BAD)}
			if r.gold > 0 {mark(&k, y, 0xffd840)}
			if r.fountain {mark(&k, y, 0x50a8ff)}
			if r.ghost != .None && r.foe == .None {mark(&k, y, 0xc080ff)}
		}
		if go_to {gfx.zone(x - 19, y - 15, 38, 30, ID_ROOM + i)}
	}
	gfx.rect(MX - 82, MY - 31, 164, 69, BG)
	gfx.text_c(MX, MY - 26, app.view == game.depth(g.at) ? "GOLD LINES: TUNNELS" : "NOT YOUR LEVEL", DIM)
	// the key
	keys := [4]string{"FOE", "GOLD", "FOUNTAIN", "PHANTOM"}
	cols := [4]u32{BAD, 0xffd840, 0x50a8ff, 0xc080ff}
	for k, i in keys {gfx.rect(MX - 40, MY - 10 + i * 12, 5, 5, cols[i]); gfx.text(MX - 30, MY - 11 + i * 12, k, DIM)}
	if app.typed >= 0 {gfx.text_c(MX, MY + 44, fmt.tprintf("ROOM %d_ (ENTER)", app.typed), GOLD)}
}

say :: proc(n: game.Note) -> (s: string, c: u32) {
	f := n.a >= 0 && n.a < len(game.Foe) ? FOES[game.Foe(n.a)] : ""
	switch n.kind {
	case .None: return "", TEXT
	case .Came:
		r := game.here(&app.g)
		if r.foe == .Giant {return "THE SECRET ROOM! A GIANT GUARDS THE GOLDEN GODDESS OF POWER.", GOLD}
		if r.foe != .None {return fmt.tprintf("ROOM %d. THERE IS %s %s HERE.", n.a, r.foe == .Orc || r.foe == .Ogre ? "AN" : "A", FOES[r.foe]), TEXT}
		if r.ghost != .None {return fmt.tprintf("ROOM %d. A PHANTOM IN A LONG COAT STANDS IN THE CORNER.", n.a), TEXT}
		return fmt.tprintf("ROOM %d. NOTHING STIRS.", n.a), TEXT
	case .Hurt_Running: return fmt.tprintf("THE %s HITS YOU AS YOU RUN, FOR %d.", f, n.b), BAD
	case .Escaped: return fmt.tprintf("YOU SLIP PAST THE %s.", f), GOOD
	case .Blows: return fmt.tprintf("YOU STRIKE FIRST, FOR %d. IT STRIKES BACK FOR %d.", n.a, n.b), TEXT
	case .Foe_First: return fmt.tprintf("IT IS QUICKER, AND HITS FOR %d. YOU HIT FOR %d.", n.b, n.a), BAD
	case .Killed: return fmt.tprintf("THE %s IS DEAD. %d EXPERIENCE.", f, n.b), GOOD
	case .Another_Giant: return "THERE IS ANOTHER GIANT BEHIND IT!", BAD
	case .Goddess: return "THE GOLDEN GODDESS IS YOURS. A WISH HERE WILL SEND YOU HOME.", GOLD
	case .Gold: return fmt.tprintf("YOU GET %d PIECES OF GOLD.", n.a), GOLD
	case .Snapped: return "THE CHEST SNAPS SHUT WITH SOME STILL IN IT.", DIM
	case .Dodged: return fmt.tprintf("A TRAP: %s! YOU GET CLEAR OF IT.", TRAPS[game.Trap(n.a)]), GOOD
	case .Trapped: return fmt.tprintf("A TRAP: %s! IT COSTS YOU %d.", TRAPS[game.Trap(n.a)], n.b), BAD
	case .Drank:
		if n.b > 0 {return fmt.tprintf("THE RED WATER GIVES %d STRENGTH AND %d AGILITY.", n.a, n.b), GOOD}
		return fmt.tprintf("THE RED WATER GIVES YOU %d STRENGTH.", n.a), GOOD
	case .Dry: return "THAT WAS THE LAST OF IT. THE FOUNTAIN IS DRY FOR GOOD.", BAD
	case .No_Thirst: return "NOTHING HAPPENS: YOU HAVE NO EXPERIENCE TO TRADE.", DIM
	case .Tremor: return "IT SCREAMS! THE EARTH SHAKES, AND THE TUNNELS HAVE MOVED.", BAD
	case .Mirror: return "IT GIVES YOU A MIRROR, MUTTERS \"A GUIDE\", AND FADES.", GOOD
	case .Stabbed: return fmt.tprintf("IT HAS A KNIFE! %d STRENGTH AND %d GOLD ARE GONE.", n.a, n.b), BAD
	case .Vial: return "IT GIVES YOU A VIAL MARKED \"GARGOYLE STONER\".", GOOD
	case .Slate: return "IT LAUGHS, AND DROPS A SLATE: \"I FIND HEALING, TWICE.\"", GOOD
	case .Mirror_Fails: return "THE MIRROR CANNOT FIND HER. TRY IN ANOTHER ROOM.", DIM
	case .Mirror_Shows: return fmt.tprintf("THE GODDESS IS IN ROOM %d, ON LEVEL %d.", n.a, game.depth(n.a)), GOLD
	case .Healing_At: return fmt.tprintf("THE SLATE SAYS: HEALING IN ROOM %d.", n.a), GOOD
	case .No_Healing: return "THE SLATE SAYS: NO HELP ON THIS LEVEL.", DIM
	case .Dug: return fmt.tprintf("THE WORM DIGS A BIG HOLE DOWN TO ROOM %d.", n.a), GOOD
	case .Stoned: return "THE GARGOYLE TURNS TO STONE. MORE THAN IT WAS.", GOOD
	case .Dead: return "YOU ARE DEAD.", BAD
	}
	return "", TEXT
}

// Long lines fold at a space.
fold :: proc(y: int, s: string, c: u32) -> int {
	rest, line := s, 0
	for len(rest) > 0 {
		cut := len(rest)
		if cut > 62 {cut = 62; for cut > 1 && rest[cut] != ' ' {cut -= 1}}
		gfx.text(8, y + line * 13, rest[:cut], c)
		line += 1
		rest = cut < len(rest) ? rest[cut + 1:] : ""
	}
	return line
}

acts :: proc() {
	g := &app.g
	n := 0
	put :: proc(n: ^int, top, low: string, id: int, strong := false) {
		x, y := 310 + n^ % 2 * 101, 240 + n^ / 2 * 40
		n^ += 1
		if y > 445 {return}
		gfx.rect(x, y, 97, 36, strong ? 0x8a5a18 : BTN)
		gfx.text_c(x + 48, y + 8, top, WHITE)
		gfx.text_c(x + 48, y + 21, low, 0xc8bcd4)
		gfx.zone(x - 2, y - 2, 101, 40, id)
	}
	r := game.here(g)
	if can(.Fight) {put(&n, "FIGHT (F)", FOES[r.foe], int(Act.Fight), true)}
	if can(.Vial) {put(&n, "VIAL (V)", "STONE IT", int(Act.Vial))}
	if can(.Leave) {put(&n, "LEAVE (L)", g.at == 0 ? "GO HOME" : "WISH", int(Act.Leave), g.hers)}
	if can(.Chest) {put(&n, "CHEST (C)", "OPEN IT", int(Act.Chest), true)}
	if can(.Drink) {put(&n, "DRINK (D)", g.drinks > 0 ? "RED WATER" : "LAST DROPS", int(Act.Drink), g.exp > 0 && g.drinks > 0)}
	if can(.Talk) {put(&n, "TALK (T)", "PHANTOM", int(Act.Talk))}
	for b in 0 ..< game.ROOMS {if g.stair[g.at][b] {put(&n, b < g.at ? "STAIRS UP" : "STAIRS DOWN", fmt.tprintf("ROOM %d", b), ID_ROOM + b)}}
	if can(.Mirror) {put(&n, "MIRROR (M)", "FIND HER", int(Act.Mirror))}
	if can(.Slate) {put(&n, "SLATE (S)", fmt.tprintf("%d LEFT", g.slate), int(Act.Slate))}
	if can(.Worm) {put(&n, "WORM (W)", fmt.tprintf("DIG, %d LEFT", g.worms), int(Act.Worm))}
}

draw :: proc() {
	gfx.begin_buttons()
	gfx.clear(BG)
	switch app.page {
	case .Title: title(); return
	case .Rules: rules(); return
	case .Play:
	}
	g := &app.g
	room()
	gfx.rect(0, 0, W, 20, INK)
	gfx.text(6, 6, fmt.tprintf("ROOM %d  LEVEL %d", g.at, game.depth(g.at)), GOLD)
	r := game.here(g)
	if r.foe != .None {gfx.text(180, 6, fmt.tprintf("%s: STR %d AGI %d", FOES[r.foe], r.hp, r.ag), BAD)}
	gfx.button(W - 46, 3, "MENU", int(Act.Menu), TEXT, BTN)
	gfx.rect(0, 172, W, 20, INK)
	gfx.text(6, 178, fmt.tprintf("STRENGTH %d", g.strength), g.strength < 40 ? BAD : WHITE)
	gfx.text(136, 178, fmt.tprintf("AGILITY %d", g.agility), WHITE)
	gfx.text(244, 178, fmt.tprintf("EXPERIENCE %d", g.exp), WHITE)
	gfx.text(388, 178, fmt.tprintf("GOLD %d", g.gold), GOLD)
	y := 196
	for n in g.note[:g.notes] {
		s, c := say(n)
		if y < 232 {y += fold(y, s, c) * 13}
	}
	chart()
	if g.end == .None {acts(); return}
	gfx.rect(310, 240, 198, 200, INK)
	gfx.frame(310, 240, 198, 200, GOLD)
	head := [game.End]string{.None = "", .Left = "YOU ARE OUT", .Wished = "WISHED HOME", .Dead = "R. I. P."}
	gfx.text_c(409, 254, head[g.end], g.end == .Dead ? BAD : GOOD, 2)
	gfx.text_c(409, 284, g.end == .Dead ? "THE GOLD STAYS HERE." : fmt.tprintf("GOLD %d", g.gold), TEXT)
	if g.hers && g.end != .Dead {gfx.text_c(409, 300, fmt.tprintf("THE GODDESS %d", game.GODDESS_WORTH), GOLD)}
	gfx.text_c(409, 320, fmt.tprintf("SCORE %d", game.score(g)), WHITE)
	gfx.text_c(409, 336, fmt.tprintf("SLAIN %d", g.slain), DIM)
	gfx.text_c(409, 356, app.record ? "YOUR BEST YET!" : fmt.tprintf("YOUR BEST: %d", app.best), app.record ? GOLD : DIM)
	gfx.rect(324, 384, 170, 40, GOLD)
	gfx.text_c(409, 400, "AGAIN (ENTER)", INK)
	gfx.zone(324, 384, 170, 40, int(Act.Play))
}

title :: proc() {
	for y in 0 ..< 13 {for x in 0 ..< 18 {gfx.rect(x * 32 - (y % 2) * 16 + 1, y * 14 + 1, 30, 12, (x * 7 + y * 3) % 5 == 0 ? 0x2c2836 : 0x3a3444)}}
	gfx.rect(0, 156, W, 26, 0x1e1822)
	gfx.rect(56, 14, 400, 50, INK)
	gfx.text_c(W / 2, 20, "CATACOMBS", GOLD, 3)
	gfx.text_c(W / 2, 50, "OF THE PHANTOMS", TEXT)
	bob := int(math.sin(app.t * 3) * 3)
	sprite(GARGOYLE[:], 40, 84, 7)
	sprite(GHOST[:], W / 2 - 42, 76 + bob, 7)
	sprite(DEMON[:], 388, 84 - bob / 2, 7)
	lines := [?]string {
		"SIXTY ROOMS ON FOUR LEVELS, AND MOST OF THEM TAKEN.",
		"FIGHT, FILL YOUR POCKETS, AND TURN EXPERIENCE INTO",
		"STRENGTH AT THE FOUNTAINS. SOME PHANTOMS HELP. SOME",
		"HAVE KNIVES. THEY ALL WEAR THE SAME COAT.",
		"",
		"WALK OUT BY ROOM 0 WITH YOUR GOLD WHENEVER YOU LIKE,",
		"OR FIND THE GOLDEN GODDESS OF POWER, BEAT THE GIANTS",
		"WHO GUARD HER, AND WISH YOURSELF HOME. THE DEAD KEEP",
		"NOTHING.",
	}
	for l, i in lines {gfx.text(40, 196 + i * 15, l, TEXT)}
	gfx.rect(W / 2 - 110, 344, 220, 40, GOLD)
	gfx.text_c(W / 2, 360, "GO DOWN (ENTER)", INK)
	gfx.zone(W / 2 - 110, 344, 220, 40, int(Act.Play))
	gfx.rect(W / 2 - 110, 392, 220, 28, BTN)
	gfx.text_c(W / 2, 402, "HOW IT WORKS (R)", TEXT)
	gfx.zone(W / 2 - 110, 392, 220, 28, int(Act.Rules))
	if app.best > 0 {gfx.text_c(W / 2, 430, fmt.tprintf("YOUR BEST: %d. GODDESS WON: %d.", app.best, app.homes), GOLD)}
	gfx.text_c(W / 2, 460, "AFTER TOM PLASSMAN (SOFTSIDE, JUNE 1981).", DIM)
}

rules :: proc() {
	gfx.text_c(W / 2, 12, "HOW IT WORKS", GOLD, 2)
	lines := [?]string {
		"MOVING   TAP A ROOM WITH A GOLD FRAME, OR TYPE ITS",
		"         NUMBER AND ENTER. STAIRS HAVE BUTTONS. YOU MAY",
		"         RUN FROM A FOE; HALF THE TIME IT HITS YOU.",
		"FIGHTING EACH HITS FOR UP TO ITS STRENGTH. THE ONE WITH",
		"         MORE AGILITY GETS THE BETTER OF THE EXCHANGE.",
		"         FOES ARE STRONGER ON EVERY LEVEL DOWN.",
		"CHESTS   ONLY ONCE THE FOE IS GONE. MANY ARE TRAPPED.",
		"         WHAT YOU MISS IS THERE WHEN YOU COME BACK.",
		"DRINKING TAKES 50 EXPERIENCE AND GIVES STRENGTH, MORE",
		"         THE DEEPER YOU ARE. THE FIRST DRINK OF A VISIT",
		"         ALSO GIVES 5 AGILITY. ONE TO THREE A VISIT: PAST",
		"         THAT, IT RUNS DRY FOR GOOD.",
		"PHANTOMS SCREAM AND MOVE THE TUNNELS, OR STAB YOU, OR",
		"         GIVE YOU A MIRROR (FINDS THE GODDESS), A SLATE",
		"         (FINDS FOUNTAINS) OR A VIAL (STOPS A GARGOYLE).",
		"WORMS    YOU HAVE THREE. EACH DIGS STAIRS TO THE ROOM",
		"         BELOW. THEY DO NOT COME BACK.",
		"THE END  ROOM 0 IS THE WAY OUT, ON LEVEL 1. THE GODDESS",
		"         IS ON LEVEL 3 OR 4, WITH ONE TO THREE GIANTS,",
		"         AND IS WORTH 2,000.",
	}
	for l, i in lines {
		gfx.text(28, 44 + i * 18, l[:9], GOLD)
		gfx.text(28 + 72, 44 + i * 18, l[9:], TEXT)
	}
	gfx.rect(W / 2 - 110, 420, 220, 36, GOLD)
	gfx.text_c(W / 2, 434, "GO DOWN (ENTER)", INK)
	gfx.zone(W / 2 - 110, 420, 220, 36, int(Act.Play))
	gfx.button(8, 8, "BACK", int(Act.Back), TEXT, BTN)
}
