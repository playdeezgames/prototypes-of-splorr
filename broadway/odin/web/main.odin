#+build js
package main

// Broadway's page. The listing asked its questions one at a time; here the whole company is hired from
// one sheet that shows what is left, and each week of the run has a report, a chart and two dials.
// Rules in ../game, words in words.odin.

import "base:runtime"
import "core:fmt"
import "core:strconv"
import game "../game"
import "proto:gfx"

W :: 512
H :: 480

BG :: 0x0c060a
PANEL :: 0x1c0e16
TEXT :: 0xf4e8e0
DIM :: 0xa08890
GOLD :: 0xf4c542
RED :: 0xf0584a
GREEN :: 0x7ad07a
CURTAIN :: 0x8a1c2c
BTN :: 0x34182a
INK :: 0x0c060a

EVENTS := [game.Event]string {
	.None = "", .Star_Sick = "THE STAR IS SICK AND MUST BE REPLACED", .Union_Rise = "THE UNIONS GET A RAISE",
	.Star_Rise = "THE STAR'S CONTRACT IS UP, AND WANTS MORE", .Tonys = "THE SHOW WINS THREE TONYS",
	.Press_Agent = "YOUR PRESS AGENT GETS IT IN THE PAPERS", .Critics_Prize = "THE SHOW WINS A CRITICS' AWARD",
	.Snow = "HEAVY SNOW", .Paper_Strike = "THE NEWSPAPERS ARE ON STRIKE", .Crime = "TV REPORTS CRIME IN THE THEATRE DISTRICT",
	.Conventions = "CONVENTIONS ARE IN TOWN", .Good_Word = "PEOPLE ARE TELLING THEIR FRIENDS", .Bad_Word = "PEOPLE ARE WARNING THEIR FRIENDS",
}

View :: enum {
	Title,
	Naming,
	Show,
	Confirm, // closing notice?
}

HISTORY :: 480

App :: struct {
	view:    View,
	s:       game.Show,
	name:    [16]u8,
	name_n:  int,
	track:   int,
	best:    int,
	shows:   int,
	cursor:  int, // row on the hiring sheet
	line:    string, // what the last person asked said
	who:     string,
	got:     int,
	stolen:  int,
	clock:   f32,
	shown:   int, // reviews out so far
	ad:      int,
	nets:    [HISTORY]int,
	news:    game.Event,
	news_wk: int,
	record:  bool,
	settled: bool,
	t:       f32,
}

app: App

ID_PLAY :: 1
ID_MENU :: 2
ID_NAME :: 3
ID_OTHER :: 4
ID_ASK :: 5 // three
ID_GO :: 8
ID_YES :: 9
ID_NO :: 10
ID_AD :: 11 // less, more
ID_PRICE :: 13
ID_WEEK :: 15
ID_FOUR :: 16
ID_CLOSE :: 17
ID_CELL :: 100 // row * 3 + pick

main :: proc() {
	app.track, app.best = 50, -999
	buf: [16]u8
	get :: proc(key: string, buf: []u8, to: ^int) {
		if v, ok := gfx.store_get(key, buf); ok {if n, nok := strconv.parse_int(v); nok {to^ = n}}
	}
	get("track", buf[:], &app.track)
	get("best", buf[:], &app.best)
	get("shows", buf[:], &app.shows)
	app.track = clamp(app.track, 1, 100)
	if v, ok := gfx.store_get("name", buf[:15]); ok && len(v) > 0 {app.name_n = copy(app.name[:], v)} else {other_name()}
}

other_name :: proc() {
	for {
		s := COMPANIES[int(gfx.random() * f64(len(COMPANIES)))]
		if s == company() {continue}
		app.name_n = copy(app.name[:15], s)
		break
	}
	gfx.store_set("name", company())
}

company :: proc() -> string {return string(app.name[:app.name_n])}

play :: proc() {
	game.start(&app.s, app.track, u64(gfx.now_ms()) ~ u64(gfx.random() * 1e9))
	app.view = .Show
	app.cursor, app.got, app.stolen, app.shown, app.ad = 0, 0, 0, 0, 0
	app.line, app.who = "", ""
	app.nets = {}
	app.news = .None
	app.record, app.settled = false, false
	app.clock = 0
	fanfare()
}

fanfare :: proc() {for f, i in ([4]f32{392, 523, 659, 784}) {gfx.tone(f, 130, .Square, 0.035, f32(i) * 110)}}
click :: proc() {gfx.tone(500, 25, .Triangle, 0.06)}

pick_word :: proc(list: []string) -> string {return list[int(gfx.random() * f64(len(list)))]}

ask :: proc(who: game.Backer) {
	s := &app.s
	if s.stage != .Money || s.asked == game.ASKS || s.money >= game.NEED {return}
	app.got = game.ask(s, who)
	yes := app.got > 0
	switch who {
	case .Friend:
		app.who, app.line = pick_word(FRIENDS[:]), pick_word(FRIEND_SAYS[:])
	case .Patron:
		app.who, app.line = pick_word(PATRONS[:]), pick_word(yes ? PATRON_SAYS[:] : PATRON_NO[:])
	case .Angel:
		app.who, app.line = pick_word(ANGELS[:]), pick_word(yes ? ANGEL_SAYS[:] : ANGEL_NO[:])
	}
	if yes {gfx.tone(660, 60, .Square, 0.04); gfx.tone(990, 120, .Square, 0.04, 60)} else {gfx.tone(150, 250, .Saw, 0.05)}
}

// The big button of whatever is going on.
go :: proc() {
	s := &app.s
	#partial switch s.stage {
	case .Money:
		if game.raised_enough(s) || s.asked == game.ASKS {app.stolen = game.stop_asking(s); fanfare()}
	case .Hiring:
		if game.bill(s).left >= 0 {game.sign(s); app.clock = 0; click()}
	case .Reviews:
		if app.shown < 5 {app.shown = 5} else {week(1)}
	case .Running:
		week(1)
	case .Closed, .Bust:
		play()
		return
	}
	settle()
}

week :: proc(n: int) {
	s := &app.s
	for _ in 0 ..< n {
		if s.stage != .Reviews && s.stage != .Running {break}
		app.ad = min(app.ad, game.can_spend(s) / game.AD_STEP * game.AD_STEP)
		game.play_week(s, app.ad)
		app.nets[(s.week.n - 1) % HISTORY] = s.week.net
		if s.week.event != .None {app.news, app.news_wk = s.week.event, s.week.n}
		if s.week.event != .None || s.week.net < 0 {break}
	}
	if s.week.net >= 0 {gfx.tone(700, 50, .Square, 0.03); gfx.tone(1050, 90, .Square, 0.03, 50)} else {gfx.tone(180, 160, .Saw, 0.04)}
	settle()
}

settle :: proc() {
	s := &app.s
	if app.settled || s.stage != .Closed && s.stage != .Bust {return}
	app.settled = true
	app.track = game.new_track(s)
	app.shows += 1
	gfx.store_set("track", fmt.tprintf("%d", app.track))
	gfx.store_set("shows", fmt.tprintf("%d", app.shows))
	if s.raised > 0 && game.percent(s) > app.best {
		app.record = app.best > -999 || game.percent(s) > 0
		app.best = game.percent(s)
		gfx.store_set("best", fmt.tprintf("%d", app.best))
	}
	if game.percent(s) > 0 {fanfare()} else {for f, i in ([3]f32{294, 262, 196}) {gfx.tone(f, 260, .Triangle, 0.08, f32(i) * 240)}}
}

reply :: proc(yes: bool) {
	if app.view == .Confirm {
		app.view = .Show
		if yes {game.close(&app.s); settle()}
		return
	}
	if app.s.stage == .Extra {
		game.answer(&app.s, yes)
		after_rehearsal()
	}
}

after_rehearsal :: proc() {
	app.clock = 0
	if app.s.stage == .Reviews {app.shown = 0; fanfare()}
	settle()
}

post_notice :: proc() {
	if app.view == .Show && (app.s.stage == .Running || app.s.stage == .Reviews && app.shown == 5) {app.view = .Confirm; click()}
}

dial :: proc(ad, price: int) {
	s := &app.s
	if app.view != .Show || s.stage != .Running && !(s.stage == .Reviews && app.shown == 5) {return}
	app.ad = clamp(app.ad + ad * game.AD_STEP, 0, game.can_spend(s) / game.AD_STEP * game.AD_STEP)
	if price != 0 {game.set_price(s, s.price + price)}
	click()
}

choose :: proc(row, pick: int) {
	s := &app.s
	if s.stage != .Hiring || app.view != .Show {return}
	app.cursor = row
	if row == 17 {s.theatre = pick} else {s.picks[row] = pick}
	click()
}

@(export)
step :: proc(dt: f64) -> bool {
	d := f32(min(dt, 0.1))
	app.t += d
	s := &app.s
	if app.view == .Show {
		app.clock += d
		if s.stage == .Rehearsal && app.clock > 0.9 {
			app.clock = 0
			game.rehearse(s)
			gfx.noise(60, 0.05); gfx.tone(330, 40, .Triangle, 0.06)
			if s.stage != .Rehearsal {after_rehearsal()}
		}
		if s.stage == .Reviews && app.shown < 5 && app.clock > 1.1 {
			app.clock = 0
			gfx.tone(200 + f32(s.reviews[app.shown]) * 120, 120, .Square, 0.04)
			app.shown += 1
		}
	}
	draw()
	free_all(context.temp_allocator)
	return true
}

@(export)
on_key :: proc "c" (code: i32, down: i32) {
	context = runtime.default_context()
	if down == 0 {return}
	c := int(code)
	s := &app.s
	if app.view == .Naming {
		switch {
		case c == gfx.KEY_ENTER, c == gfx.KEY_ESCAPE:
			done_naming()
		case c == gfx.KEY_BACKSPACE:
			app.name_n = max(app.name_n - 1, 0)
		case c >= 32 && c < 127 && app.name_n < 15:
			app.name[app.name_n] = u8(c)
			app.name_n += 1
		}
		return
	}
	arrows := app.view == .Show && s.stage != .Hiring
	switch c {
	case gfx.KEY_UP, gfx.KEY_DOWN:
		if arrows {dial(0, c == gfx.KEY_UP ? 1 : -1)} else if app.view == .Show {app.cursor = (app.cursor + (c == gfx.KEY_UP ? 17 : 1)) % 18}
		return
	case gfx.KEY_LEFT, gfx.KEY_RIGHT:
		if arrows {dial(c == gfx.KEY_RIGHT ? 1 : -1, 0)} else if app.view == .Show {
			now := app.cursor == 17 ? s.theatre : s.picks[app.cursor]
			choose(app.cursor, (now + (c == gfx.KEY_RIGHT ? 1 : 2)) % 3)
		}
		return
	}
	if down != 1 {return}
	switch {
	case c == gfx.KEY_ESCAPE:
		app.view = app.view == .Confirm ? .Show : .Title
	case app.view == .Title:
		switch c {
		case gfx.KEY_ENTER:
			play()
		case 'N':
			app.view = .Naming
		case 'O':
			other_name()
		}
	case c == 'Y', c == 'N':
		reply(c == 'Y')
	case app.view == .Confirm:
	case c >= '1' && c <= '3':
		if s.stage == .Money {ask(game.Backer(c - '1'))} else if s.stage == .Hiring {
			choose(app.cursor, c - '1')
			app.cursor = (app.cursor + 1) % 18
		}
	case c == gfx.KEY_ENTER:
		go()
	case c == 'F':
		if s.stage == .Running {week(4)}
	case c == 'C':
		post_notice()
	}
}

done_naming :: proc() {
	if app.name_n == 0 {other_name()}
	gfx.store_set("name", company())
	app.view = .Title
}

@(export)
on_pointer :: proc "c" (x, y: f32, kind: i32) {
	context = runtime.default_context()
	if kind != 0 {return}
	id := gfx.hit(x, y)
	switch {
	case id == ID_PLAY:
		if app.view == .Naming {done_naming()}
		play()
	case id == ID_MENU:
		app.view = .Title
	case id == ID_NAME:
		if app.view == .Naming {done_naming()} else {app.view = .Naming}
	case id == ID_OTHER:
		other_name()
	case id >= ID_ASK && id < ID_ASK + 3:
		ask(game.Backer(id - ID_ASK))
	case id == ID_GO:
		go()
	case id == ID_YES, id == ID_NO:
		reply(id == ID_YES)
	case id == ID_AD, id == ID_AD + 1:
		dial(id == ID_AD ? -1 : 1, 0)
	case id == ID_PRICE, id == ID_PRICE + 1:
		dial(0, id == ID_PRICE ? -1 : 1)
	case id == ID_WEEK:
		week(1)
	case id == ID_FOUR:
		week(4)
	case id == ID_CLOSE:
		post_notice()
	case id >= ID_CELL && id < ID_CELL + 54:
		choose((id - ID_CELL) / 3, (id - ID_CELL) % 3)
	}
}

// ---- drawing ----

dollars :: proc(n: int) -> string {
	a := abs(n)
	sign := n < 0 ? "-" : ""
	if a >= 1_000_000 {return fmt.tprintf("%s$%d,%03d,%03d", sign, a / 1_000_000, a / 1000 % 1000, a % 1000)}
	if a >= 1000 {return fmt.tprintf("%s$%d,%03d", sign, a / 1000, a % 1000)}
	return fmt.tprintf("%s$%d", sign, a)
}

// Fees and pay, short enough for the sheet.
short :: proc(n: int) -> string {
	if n >= 1000 {return n % 1000 == 0 ? fmt.tprintf("%dK", n / 1000) : fmt.tprintf("%d.%dK", n / 1000, n % 1000 / 100)}
	return fmt.tprintf("%d", n)
}

right :: proc(x, y: int, s: string, col: u32, size := 1) {gfx.text(x - gfx.text_width(s, size), y, s, col, size)}

row :: proc(y: int, name, value: string, col: u32 = TEXT, x := 24, w := 300) {
	gfx.text(x, y, name, DIM)
	right(x + w, y, value, col)
}

marquee :: proc(y, h: int) {
	k := int(app.t * 5)
	for i in 0 ..< 32 {
		for side in 0 ..< 2 {gfx.rect(4 + i * 16, side == 0 ? y : y + h, 6, 6, (i + k + side) % 3 == 0 ? 0xfff0a0 : 0x6a5020)}
	}
}

draw :: proc() {
	gfx.begin_buttons()
	gfx.clear(BG)
	if app.view == .Title || app.view == .Naming {
		draw_title()
		return
	}
	gfx.rect(0, 0, W, 24, CURTAIN)
	gfx.text(8, 8, fmt.tprintf("%s PRODUCTIONS", company()), GOLD)
	switch app.s.stage {
	case .Money:
		draw_money()
	case .Hiring:
		draw_hiring()
		return
	case .Rehearsal, .Extra:
		draw_rehearsal()
	case .Reviews:
		draw_reviews()
	case .Running:
		draw_run()
	case .Closed, .Bust:
		draw_end()
	}
	if app.view == .Confirm {
		gfx.begin_buttons()
		gfx.rect(76, 170, 360, 110, INK)
		gfx.frame(76, 170, 360, 110, GOLD)
		gfx.text_c(W / 2, 188, "POST THE CLOSING NOTICE?", TEXT, 1)
		gfx.text_c(W / 2, 206, "WHAT IS LEFT GOES BACK TO THE INVESTORS.", DIM)
		gfx.button(130, 236, "Y: CLOSE IT", ID_YES, INK, GOLD)
		gfx.button(270, 236, "N: PLAY ON", ID_NO, TEXT, BTN)
		return
	}
	gfx.button(W - 56, 454, "MENU", ID_MENU, TEXT, BTN)
}

draw_money :: proc() {
	s := &app.s
	gfx.text(24, 40, "RAISE THE MONEY", GOLD, 2)
	gfx.text(24, 68, "YOU WANT $1,000,000, AND YOU CAN ASK EIGHT TIMES.", TEXT)
	gfx.text(24, 84, fmt.tprintf("YOUR TRACK RECORD IS %d%%. RICH PEOPLE KNOW IT.", s.track), TEXT)
	gfx.rect(24, 108, 464, 26, PANEL)
	gfx.rect(24, 108, min(s.money * 464 / game.NEED, 464), 26, GOLD)
	gfx.rect(24 + game.ENOUGH * 464 / game.NEED, 104, 2, 34, DIM)
	gfx.frame(24, 108, 464, 26, DIM)
	gfx.text(24, 146, dollars(s.money), TEXT, 2)
	right(488, 150, fmt.tprintf("ASKED %d OF %d", s.asked, game.ASKS), DIM)
	if len(app.who) > 0 {
		gfx.text(24, 186, fmt.tprintf("%s %s", app.who, app.line), TEXT)
		gfx.text(24, 204, app.got > 0 ? fmt.tprintf("%s!", dollars(app.got)) : "NOT A CENT.", app.got > 0 ? GREEN : RED, 2)
	}
	if s.money >= game.NEED || s.asked == game.ASKS {
		switch {
		case s.money >= game.NEED:
			extra := s.money - game.NEED
			gfx.text(24, 250, "YOU HAVE IT!", GREEN, 2)
			if extra > 0 {gfx.text(24, 276, fmt.tprintf("YOUR GENERAL MANAGER WILL STEAL THE EXTRA %s.", dollars(extra)), DIM)}
		case game.raised_enough(s):
			gfx.text(24, 250, "IT IS NOT THE MILLION, BUT SHOWS HAVE OPENED ON LESS.", TEXT)
			gfx.text(24, 268, "YOU WILL HAVE TO HIRE WITH CARE.", DIM)
		case:
			gfx.text(24, 250, "NOBODY OPENS A MUSICAL ON THAT. IT ALL GOES BACK.", RED)
		}
		gfx.button(W / 2 - 100, 320, "GO ON (ENTER)", ID_GO, INK, GOLD, 2)
		return
	}
	gfx.text(24, 250, "WHOM WILL YOU ASK?", DIM)
	what := [3][2]string{{"1 A FRIEND", "A LITTLE, FOR CERTAIN: $60,000 TO $120,000"}, {"2 A PATRON", "BY YOUR TRACK RECORD: NOTHING TO $500,000"}, {"3 AN ANGEL", "$300,000 TO $500,000, OR (OFTEN) NOTHING"}}
	for w, i in what {
		y := 270 + i * 40
		gfx.rect(24, y, 464, 32, BTN)
		gfx.frame(24, y, 464, 32, TEXT)
		gfx.text(32, y + 12, w[0], GOLD)
		gfx.text(124, y + 12, w[1], TEXT)
		gfx.zone(24, y, 464, 32, ID_ASK + i)
	}
	gfx.text(24, 400, "THE MARK ON THE BAR IS THE LEAST YOU CAN OPEN WITH.", DIM)
}

draw_hiring :: proc() {
	s := &app.s
	right(W - 8, 8, "ONCE + EVERY WEEK", 0xe8b0a0)
	Y0 :: 30
	RH :: 18
	for r in 0 ..< 18 {
		y := Y0 + r * RH + (r >= 12 ? 5 : 0) + (r == 17 ? 5 : 0)
		on := r == app.cursor
		if on {gfx.rect(0, y, W, RH - 2, PANEL)}
		gfx.text(6, y + 4, r == 17 ? "THEATRE" : r < 12 ? game.PARTS[r].name : fmt.tprintf("THE %s", game.PARTS[r].name), on ? GOLD : TEXT)
		for k in 0 ..< 3 {
			x := 150 + k * 121
			lit := (r == 17 ? s.theatre : s.picks[r]) == k
			label: string
			good, any: bool
			if r == 17 {
				th := game.THEATRES[k]
				label = fmt.tprintf("%d SEATS", th.seats)
			} else {
				p := &game.PARTS[r]
				label = p.fee[k] == 0 ? fmt.tprintf("%s A WEEK", short(p.week[k])) : fmt.tprintf("%s+%s", short(p.fee[k]), short(p.week[k]))
				if r < game.JOBS {good, any = game.tip_on(s, r, k)}
			}
			gfx.rect(x, y, 117, RH - 2, lit ? GOLD : BTN)
			gfx.text(x + 6, y + 4, label, lit ? INK : TEXT)
			if any {
				gfx.rect(x + 101, y + 1, 15, RH - 4, good ? 0x1c5a2c : 0x6a1420)
				gfx.text(x + 105, y + 4, good ? "+" : "-", TEXT)
			}
			gfx.zone(x, y, 121, RH, ID_CELL + r * 3 + k)
		}
	}
	b := game.bill(s)
	th := game.THEATRES[s.theatre]
	y := 372
	gfx.rect(0, y - 6, W, H - y + 6, PANEL)
	row(y, "BEFORE OPENING, ONCE", dollars(b.fees), TEXT, 8, 300)
	row(y + 13, "EACH OF 5 WEEKS OF REHEARSAL", dollars(b.rehearsal_week), TEXT, 8, 300)
	row(y + 26, "EACH WEEK OF THE RUN", dollars(b.playing_week), TEXT, 8, 300)
	gfx.text(8, y + 39, fmt.tprintf("  AND %d%% OF THE GROSS FOR THE THEATRE", int(th.rent * 100 + .5)), DIM)
	gfx.text(326, y, "LEFT AT OPENING", DIM)
	gfx.text(326, y + 14, dollars(b.left), b.left < 0 ? RED : b.left < 2 * b.rehearsal_week ? GOLD : GREEN, 2)
	gfx.text(8, y + 58, "+ IS BETTER THAN THE FEE, AND - IS WORSE: EVERYONE SAYS SO.", DIM)
	gfx.text(8, y + 72, b.left < 0 ? "YOU CANNOT PAY FOR THIS." : "THE DIRECTOR MAY WANT EXTRA WEEKS, AND ADVERTISING COSTS.", b.left < 0 ? RED : DIM)
	gfx.text(8, y + 90, "ARROWS, OR 1 2 3", DIM)
	gfx.button(150, y + 86, "SIGN THEM ALL (ENTER)", ID_GO, b.left < 0 ? DIM : INK, b.left < 0 ? BTN : GOLD)
	gfx.button(W - 56, y + 86, "MENU", ID_MENU, TEXT, BTN)
}

stage_set :: proc(y: int, open: bool) {
	gfx.rect(96, y, 320, 120, open ? 0x2c2440 : 0x18121c)
	for i in 0 ..< 5 { // the chorus line
		x := 150 + i * 48
		up := (int(app.t * 5) + i) % 2 == 0
		gfx.rect(x, y + 60, 10, 10, 0xe8b890)
		gfx.rect(x - 2, y + 70, 14, 22, i == 2 ? GOLD : RED)
		gfx.rect(x - 2, y + 92, 4, up ? 10 : 18, 0xe8b890)
		gfx.rect(x + 8, y + 92, 4, up ? 18 : 10, 0xe8b890)
	}
	gfx.rect(96, y + 110, 320, 10, 0x5a3a24)
	gfx.rect(80, y - 8, 26, 128, CURTAIN)
	gfx.rect(406, y - 8, 26, 128, CURTAIN)
	gfx.rect(80, y - 16, 352, 16, CURTAIN)
}

draw_rehearsal :: proc() {
	s := &app.s
	stage_set(70, false)
	gfx.text_c(W / 2, 220, s.rehearsed == 0 ? "REHEARSALS BEGIN" : fmt.tprintf("END OF WEEK %d OF REHEARSALS", s.rehearsed), GOLD, 2)
	row(252, "PAYROLL EACH WEEK", dollars(s.payroll), TEXT, 106)
	row(268, "FRONT MONEY LEFT", dollars(s.money), s.money < 100_000 ? RED : GREEN, 106)
	if app.s.stage == .Extra {
		gfx.text_c(W / 2, 306, "THE DIRECTOR WANTS ANOTHER WEEK OF REHEARSALS.", TEXT)
		gfx.text_c(W / 2, 322, "REFUSE, AND EVERY CRITIC WILL SEE A SHOW THAT IS NOT READY.", DIM)
		gfx.button(96, 352, "Y: PAY FOR IT", ID_YES, INK, GOLD, 1)
		gfx.button(290, 352, "N: OPEN NOW", ID_NO, TEXT, BTN, 1)
	}
}

draw_reviews :: proc() {
	s := &app.s
	if app.view == .Confirm {return}
	gfx.text_c(W / 2, 36, "OPENING NIGHT", GOLD, 3)
	gfx.text_c(W / 2, 68, "HERE COMES THE PRESS AGENT WITH THE REVIEWS.", DIM)
	for c, i in CRITICS {
		if i >= app.shown {break}
		y := 92 + i * 42
		n := s.reviews[i]
		gfx.text(24, y, c.name, DIM)
		for k in 0 ..< 5 {gfx.rect(416 + k * 14, y, 10, 8, k < n ? GOLD : PANEL)}
		gfx.text(24, y + 14, fmt.tprintf("\"%s\"", c.says[n - 1]), n >= 4 ? GREEN : n == 3 ? TEXT : RED)
	}
	if app.shown < 5 {
		gfx.button(W / 2 - 60, 440, "SKIP (ENTER)", ID_GO, TEXT, BTN)
		return
	}
	row(312, "FRONT MONEY LEFT", dollars(s.money), TEXT, 24, 464)
	row(326, "EVERY WEEK COSTS YOU", fmt.tprintf("%s + %d%% OF THE GROSS", dollars(s.payroll), int(game.THEATRES[s.theatre].rent * 100 + .5)), TEXT, 24, 464)
	dials(346)
	gfx.button(24, 418, "OPEN THE RUN (ENTER)", ID_WEEK, INK, GOLD, 1)
	gfx.button(230, 418, "C: CLOSE IT NOW", ID_CLOSE, TEXT, BTN, 1)
}

dials :: proc(y: int) {
	s := &app.s
	names := [2]string{"ADVERTISING THIS WEEK", "TICKET PRICE"}
	vals := [2]string{dollars(app.ad), dollars(s.price)}
	keys := [2]string{"LEFT AND RIGHT", "UP AND DOWN"}
	for i in 0 ..< 2 {
		x := 24 + i * 240
		gfx.text(x, y, names[i], DIM)
		id := i == 0 ? ID_AD : ID_PRICE
		for k in 0 ..< 2 {
			bx := x + k * 172
			gfx.rect(bx, y + 14, 52, 34, BTN)
			gfx.frame(bx, y + 14, 52, 34, TEXT)
			gfx.text_c(bx + 26, y + 23, k == 0 ? "-" : "+", TEXT, 2)
			gfx.zone(bx, y + 14, 52, 34, id + k)
		}
		gfx.text_c(x + 112, y + 18, vals[i], GOLD, 2)
		gfx.text_c(x + 112, y + 40, keys[i], DIM)
	}
}

draw_run :: proc() {
	s := &app.s
	w := &s.week
	if app.view == .Confirm {return}
	gfx.text(24, 34, fmt.tprintf("WEEK %d", w.n), GOLD, 2)
	right(488, 38, fmt.tprintf("%d PERFORMANCES", w.n * game.SHOWS_A_WEEK), DIM)
	if app.news != .None && w.n - app.news_wk < 1 {
		good := game.EVENT_POINTS[app.news] > 0
		gfx.text(24, 58, EVENTS[app.news], good ? GREEN : RED)
	} else if w.paid > 0 {gfx.text(24, 58, fmt.tprintf("THE QUARTER ENDS: %s TO THE INVESTORS.", dollars(w.paid)), GREEN)}
	full := game.seats(s)
	row(78, "TICKETS SOLD", fmt.tprintf("%d OF %d", w.tickets, full))
	gfx.rect(340, 78, 148, 8, PANEL)
	gfx.rect(340, 78, w.tickets * 148 / full, 8, w.tickets == full ? GREEN : GOLD)
	row(92, "GROSS", dollars(w.gross))
	row(106, "COSTS", dollars(w.costs))
	row(120, w.net < 0 ? "LOSS THIS WEEK" : "PROFIT THIS WEEK", dollars(w.net), w.net < 0 ? RED : GREEN)
	if w.tickets == full {gfx.text(340, 92, "SOLD OUT!", GREEN)}
	row(142, "PROFITS IN HAND", dollars(s.profit))
	row(156, "PAID OUT TO INVESTORS", dollars(s.shared))
	row(170, "FRONT MONEY LEFT", dollars(s.money), s.money < 100_000 ? RED : TEXT)
	pc := game.percent(s)
	gfx.text(340, 142, "IF YOU CLOSED NOW", DIM)
	gfx.text(340, 156, fmt.tprintf("%s%d%%", pc > 0 ? "+" : "", pc), pc < 0 ? RED : GREEN, 2)
	// the last weeks' profits and losses
	gfx.rect(24, 192, 464, 100, PANEL)
	n := min(w.n, 58)
	top := 20_000
	for i in w.n - n ..< w.n {top = max(top, abs(app.nets[i % HISTORY]))}
	gfx.rect(24, 242, 464, 1, DIM)
	for i in 0 ..< n {
		v := app.nets[(w.n - n + i) % HISTORY]
		h := max(abs(v) * 48 / top, 1)
		gfx.rect(25 + i * 8, v >= 0 ? 242 - h : 243, 6, h, v >= 0 ? GREEN : RED)
	}
	dials(306)
	gfx.text(24, 366, "ADVERTISING IS REMEMBERED FOR A FEW WEEKS. A CHEAPER SEAT", DIM)
	gfx.text(24, 380, "SELLS BETTER. EVERY SHOW GROWS OLD.", DIM)
	gfx.button(24, 404, "NEXT WEEK (ENTER)", ID_WEEK, INK, GOLD, 1)
	gfx.button(180, 404, "F: FOUR WEEKS", ID_FOUR, INK, GOLD, 1)
	gfx.button(306, 404, "C: CLOSE THE SHOW", ID_CLOSE, TEXT, BTN, 1)
	gfx.text(24, 432, "FOUR WEEKS STOPS EARLY FOR A LOSS OR FOR NEWS.", DIM)
}

draw_end :: proc() {
	s := &app.s
	if s.raised == 0 {
		gfx.text_c(W / 2, 110, "THAT'S SHOW BUSINESS", RED, 2)
		gfx.text_c(W / 2, 150, "THE MONEY WAS NEVER RAISED, AND THE SCRIPT IS IN A DRAWER.", TEXT)
	} else {
		bust := s.stage == .Bust
		gfx.frame(20, 34, W - 40, 100, GOLD)
		gfx.text_c(W / 2, 48, bust ? "OUT OF MONEY" : "CLOSING NOTICE", bust ? RED : GOLD, 3)
		if bust {
			gfx.text_c(W / 2, 86, "YOU HAVE SPENT MORE THAN YOU HAVE. A MAN FROM THE", TEXT)
			gfx.text_c(W / 2, 102, "ATTORNEY GENERAL'S OFFICE WOULD LIKE A WORD.", TEXT)
		} else {
			gfx.text_c(W / 2, 86, "WITH GREAT REGRET, WE CLOSE TWO WEEKS FROM TONIGHT.", TEXT)
			gfx.text_c(W / 2, 102, "THANK YOU ALL FOR YOUR HARD WORK.", TEXT)
		}
		row(152, "THE SHOW RAN", s.week.n == 0 ? "NOT ONE WEEK" : fmt.tprintf("%d WEEKS, %d PERFORMANCES", s.week.n, s.week.n * game.SHOWS_A_WEEK), TEXT, 24, 464)
		row(168, "THE INVESTORS PUT IN", dollars(s.raised), TEXT, 24, 464)
		row(184, "AND HAVE HAD BACK", dollars(game.paid_back(s)), TEXT, 24, 464)
		pc := game.percent(s)
		gfx.text_c(W / 2, 212, fmt.tprintf("%s%d%%", pc > 0 ? "+" : "", pc), pc > 0 ? GREEN : pc == 0 ? TEXT : RED, 5)
		says := pc >= 100 ? "A SMASH HIT. THEY ARE NAMING A SANDWICH AFTER YOU." : pc >= 25 ? "A HIT! YOUR CALLS ARE BEING RETURNED." : pc >= 0 ? "NOBODY LOST A CENT. IN THIS TOWN THAT IS A MIRACLE." : pc > -50 ? "A FLOP, BUT AN HONORABLE ONE." : "THERE IS A BROKEN BANK ACCOUNT FOR EVERY LIGHT ON BROADWAY."
		gfx.text_c(W / 2, 264, says, TEXT)
		if app.record {gfx.text_c(W / 2, 284, "YOUR BEST SHOW YET!", GREEN)} else if app.best > -999 {gfx.text_c(W / 2, 284, fmt.tprintf("YOUR BEST SHOW: %d%%", app.best), DIM)}
	}
	gfx.text_c(W / 2, 312, fmt.tprintf("YOUR TRACK RECORD GOES FROM %d%% TO %d%%.", s.track, app.track), TEXT)
	gfx.button(W / 2 - 152, 350, "ANOTHER SHOW (ENTER)", ID_GO, INK, GOLD, 2)
}

draw_title :: proc() {
	marquee(12, 60)
	gfx.text_c(W / 2, 30, "BROADWAY", GOLD, 4)
	stage_set(104, true)
	lines := [?]string {
		"PRODUCE A MUSICAL. RAISE THE MONEY, HIRE THE COMPANY, PAY FOR",
		"REHEARSALS, LIVE THROUGH THE REVIEWS, AND THEN DECIDE WEEK BY",
		"WEEK WHAT TO SPEND AND WHAT TO CHARGE. CLOSE BEFORE THE MONEY",
		"DOES. MOST SHOWS LOSE.",
	}
	for l, i in lines {gfx.text(8, 240 + i * 14, l, TEXT)}
	naming := app.view == .Naming
	gfx.text(8, 308, "YOUR COMPANY:", DIM)
	cursor := naming && int(app.t * 3) % 2 == 0 ? "_" : ""
	gfx.text(120, 308, naming ? fmt.tprintf("%s%s", company(), cursor) : fmt.tprintf("%s PRODUCTIONS", company()), GOLD)
	x := 8 + gfx.button(8, 324, naming ? "DONE (ENTER)" : "N: TYPE A NAME", ID_NAME, naming ? INK : TEXT, naming ? GOLD : BTN) + 10
	if !naming {gfx.button(x, 324, "O: ANOTHER", ID_OTHER, TEXT, BTN)}
	gfx.text(300, 328, fmt.tprintf("TRACK RECORD %d%%", app.track), TEXT)
	if app.best > -999 {gfx.text(300, 342, fmt.tprintf("BEST SHOW %s%d%%", app.best > 0 ? "+" : "", app.best), GREEN)}
	gfx.button(W / 2 - 124, 366, "PRODUCE (ENTER)", ID_PLAY, INK, GOLD, 2)
	gfx.text_c(W / 2, 430, "AFTER \"BROADWAY\" BY ROBERT SATURN", DIM)
	gfx.text_c(W / 2, 444, "(SOFTSIDE, MARCH 1980).", DIM)
}
