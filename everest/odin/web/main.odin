#+build js
package main

// Everest's page: the listing's mountain with each camp's food, oxygen and personnel printed where
// it prints them, its words and pictures; orders given with buttons or keys instead of INPUT.
// Rules are in ../game.

import "base:runtime"
import "core:fmt"
import "core:strconv"
import game "../game"
import "proto:gfx"
import "proto:trs80"

W :: 512
H :: 512
CW :: 8
CH :: 24
PANEL_Y :: trs80.ROWS * CH

BG :: 0x060a08
TEXT :: 0xd8f0d8
DIM :: 0x78907c
GOLD :: 0xf4c542
RED :: 0xe8603a
GREEN :: 0x8ad06a
SNOW :: 0xa8d0f0
BTN :: 0x182420
INK :: 0x060a08

COLOURS := [6]u32{TEXT, GOLD, RED, GREEN, SNOW, DIM}
T_GOLD :: 1
T_RED :: 2
T_GREEN :: 3
T_SNOW :: 4
T_DIM :: 5

State :: enum {
	Title,
	Rules,
	Katmandu,
	Morning,
	Work,
	Night,
	Summit,
	Account,
}

Shop :: enum {
	Food,
	Oxygen,
	Sherpas,
}

App :: struct {
	state:      State,
	page:       int,
	e:          game.Expedition,
	want:       [Shop]int,
	row:        Shop,
	name:       [12]u8,
	name_len:   int,
	task:       game.Task,
	from:       int,
	step:       int, // +1, -1 or -2 camps
	men:        int,
	msg:        string,
	bad:        bool,
	report:     game.Night,
	mourned:    bool, // the night just past followed a day of mourning
	scr:        trs80.Screen,
	t:          f32,
	since:      f32, // seconds in this state
	best_days:  int,
	best_cost:  int,
	new_record: bool,
}

app: App

ID_NEXT :: 1
ID_RULES :: 2
ID_MENU :: 3
ID_LESS :: 10 // + shop row
ID_MORE :: 14 // + shop row
ID_LESS10 :: 18
ID_MORE10 :: 22
ID_TASK :: 30 // + task
ID_UP :: 34
ID_DOWN :: 35
ID_DOWN2 :: 36
ID_MEN_LESS :: 37
ID_MEN_MORE :: 38
ID_MEN_ALL :: 39
ID_SEND :: 40
ID_ASSAULT :: 41
ID_REST :: 42
ID_FROM_LESS :: 43
ID_FROM_MORE :: 44
ID_CAMP :: 50 // + camp

main :: proc() {
	app.want = {.Food = 400, .Oxygen = 40, .Sherpas = 10}
	buf: [16]u8
	get :: proc(key: string, buf: []u8) -> int {
		if v, ok := gfx.store_get(key, buf); ok {
			if n, nok := strconv.parse_int(v); nok {return n}
		}
		return 0
	}
	app.best_days = get("days", buf[:])
	app.best_cost = get("cost", buf[:])
	if v, ok := gfx.store_get("name", app.name[:]); ok {app.name_len = len(v)}
}

go :: proc(s: State) {
	app.state = s
	app.since = 0
	app.msg = ""
	app.bad = false
}

name :: proc() -> string {
	return app.name_len > 0 ? string(app.name[:app.name_len]) : "LEADER"
}

beep :: proc(f: f32, ms: f32 = 50) {gfx.tone(f, ms, .Square, 0.035)}

STEP := [Shop]int {
	.Food    = 20,
	.Oxygen  = 4,
	.Sherpas = 1,
}
MOST := [Shop]int {
	.Food    = game.MAX_FOOD,
	.Oxygen  = game.MAX_O2,
	.Sherpas = game.MAX_SHERPAS,
}

buy :: proc(r: Shop, steps: int) {
	app.row = r
	app.want[r] = clamp(app.want[r] + steps * STEP[r], 0, MOST[r])
	beep(steps > 0 ? 520 : 390, 30)
}

set_out :: proc() {
	gfx.store_set("name", string(app.name[:app.name_len]))
	game.start(&app.e, app.want[.Food], app.want[.Oxygen], app.want[.Sherpas], u64(gfx.now_ms()) ~ u64(gfx.random() * 1e9))
	app.task = .Food
	app.from = 1
	app.step = 1
	app.men = 1
	app.new_record = false
	go(.Morning)
	gfx.tone(330, 120, .Square, 0.04); gfx.tone(440, 200, .Square, 0.04, 130)
}

fix_order :: proc() {
	if app.task != .Climb && app.step == -2 {app.step = -1}
	app.men = clamp(app.men, 1, max(1, game.most(&app.e, app.task, app.from)))
}

choose_camp :: proc(c: int) {
	app.from = clamp(c, 1, game.CAMPS)
	if app.from == game.CAMPS && app.step == 1 {app.step = -1}
	if app.from + app.step < 1 {app.step = 1}
	app.men = 99
	fix_order()
	beep(440, 30)
}

refusal_text :: proc(r: game.Refusal) -> string {
	switch r {
	case .None:
		return ""
	case .Unclear:
		return "YOUR INSTRUCTIONS WERE UNCLEAR-PLEASE REPEAT"
	case .No_Such_Camp:
		return "THERE IS NO SUCH CAMP ON THE MOUNTAIN"
	case .Too_Far_Loaded:
		return "SORRY, OUR SHERPAS UNION WILL ONLY LET US CARRY ONE CAMP"
	case .Too_Far:
		return "WE ARE ONLY ALLOWED TO CLIMB UP ONE CAMP, OR DOWN ONE OR TWO"
	case .Too_Few_Men:
		return "THERE AREN'T THAT MANY CLIMBERS HERE SIRE"
	case .Too_Little_Food:
		return "THERE ISN'T THAT MUCH FOOD AVAILABLE AT THIS CAMP SIRE"
	case .Too_Little_O2:
		return "THERE AREN'T THAT MANY OXYGEN TANKS AVAILABLE AT THIS CAMP"
	}
	return ""
}

send :: proc() {
	to := app.from + app.step
	r := game.order(&app.e, app.task, app.from, to, app.men)
	app.bad = r != .None
	if app.bad {
		app.msg = refusal_text(r)
		beep(150, 90)
		return
	}
	switch app.task {
	case .Food:
		app.msg = "YOUR WISH IS OUR COMMAND - THE FOOD IS ON ITS WAY"
	case .Oxygen:
		app.msg = "YOUR WISH IS OUR COMMAND - WE WILL TRANSPORT OXYGEN TANKS"
	case .Climb:
		app.msg = "WE ARE ON OUR WAY, OH FEARLESS LEADER"
	}
	gfx.tone(494, 50, .Square, 0.035); gfx.tone(659, 60, .Square, 0.035, 55)
	fix_order()
}

try_summit :: proc() {
	lack, ok := game.assault(&app.e)
	if ok {
		go(.Summit)
		for f, i in ([]f32{523, 659, 784, 1047, 784, 1047}) {gfx.tone(f, 150, .Square, 0.045, f32(i) * 150)}
		return
	}
	app.bad = true
	beep(150, 90)
	switch {
	case lack.men:
		app.msg = "2 OR MORE CLIMBERS MUST MAKE THE ASSAULT, FROM CAMP 6"
	case lack.o2:
		app.msg = "THERE IS NOT ENOUGH OXYGEN FOR THE ASSAULT"
	case lack.food:
		app.msg = "THERE IS NOT ENOUGH FOOD FOR THE ASSAULT"
	}
}

sleep :: proc() {
	app.mourned = app.e.mourning
	app.report = game.night(&app.e)
	go(.Night)
	if app.report.avalanche > 0 {
		gfx.noise(900, 0.12)
	} else {
		gfx.tone(294, 160, .Triangle, 0.06); gfx.tone(220, 260, .Triangle, 0.06, 170)
	}
}

close_book :: proc() {
	go(.Account)
	if app.e.ending == .Summit {
		if app.best_days == 0 || app.e.day < app.best_days {
			app.best_days = app.e.day
			app.new_record = true
			gfx.store_set("days", fmt.tprintf("%d", app.best_days))
		}
		if app.best_cost == 0 || app.e.money < app.best_cost {
			app.best_cost = app.e.money
			app.new_record = true
			gfx.store_set("cost", fmt.tprintf("%d", app.best_cost))
		}
	}
}

next :: proc() {
	switch app.state {
	case .Title:
		go(.Katmandu)
	case .Rules:
		app.page += 1
		if app.page >= len(PAGES) {go(.Katmandu)}
	case .Katmandu:
		set_out()
	case .Morning:
		if game.working_day(&app.e) {
			go(.Work)
			choose_camp(app.from)
		} else {
			sleep()
		}
	case .Work:
		sleep()
	case .Night:
		if app.e.ending != .None {
			close_book()
		} else {
			go(.Morning)
			beep(660, 80)
		}
	case .Summit:
		close_book()
	case .Account:
		go(.Title)
	}
}

@(export)
step :: proc(dt: f64) -> bool {
	d := f32(min(dt, 0.1))
	app.t += d
	app.since += d
	draw()
	free_all(context.temp_allocator)
	return true
}

@(export)
on_key :: proc "c" (code: i32, down: i32) {
	context = runtime.default_context()
	if down == 0 {return}
	c := int(code)
	if c == gfx.KEY_ESCAPE {go(.Title); return}
	if app.state == .Katmandu {
		switch {
		case c == gfx.KEY_UP:
			app.row = Shop(max(0, int(app.row) - 1))
		case c == gfx.KEY_DOWN:
			app.row = Shop(min(len(Shop) - 1, int(app.row) + 1))
		case c == gfx.KEY_LEFT:
			buy(app.row, -1)
		case c == gfx.KEY_RIGHT:
			buy(app.row, 1)
		case c == gfx.KEY_BACKSPACE:
			app.name_len = max(0, app.name_len - 1)
		case c >= 'A' && c <= 'Z', c == ' ' && app.name_len > 0:
			if app.name_len < len(app.name) {
				app.name[app.name_len] = u8(c)
				app.name_len += 1
			}
		case c == gfx.KEY_ENTER && down == 1:
			next()
		}
		return
	}
	if app.state == .Work {
		switch c {
		case '1' ..= '3':
			app.task = game.Task(c - '1')
			app.men = 99
			fix_order()
		case '5':
			if down == 1 {try_summit()}
		case '6':
			if down == 1 {sleep()}
		case gfx.KEY_UP:
			choose_camp(app.from + 1)
		case gfx.KEY_DOWN:
			choose_camp(app.from - 1)
		case gfx.KEY_LEFT:
			app.men -= 1
			fix_order()
		case gfx.KEY_RIGHT:
			app.men += 1
			fix_order()
		case 'U':
			direction(1)
		case 'D':
			direction(app.task == .Climb && app.step == -1 ? -2 : -1)
		case gfx.KEY_ENTER:
			if down == 1 {send()}
		}
		return
	}
	if down != 1 {return}
	if app.state == .Title && c == 'I' {
		app.page = 0
		go(.Rules)
	} else if c == gfx.KEY_ENTER || c == gfx.KEY_SPACE {
		if app.since > 0.25 {next()}
	}
}

direction :: proc(s: int) {
	if app.from + s >= 1 && app.from + s <= game.CAMPS {
		app.step = s
		beep(440, 30)
	} else {
		beep(150, 60)
	}
	fix_order()
}

@(export)
on_pointer :: proc "c" (x, y: f32, kind: i32) {
	context = runtime.default_context()
	if kind != 0 {return}
	id := gfx.hit(x, y)
	switch {
	case id == ID_NEXT:
		next()
	case id == ID_MENU:
		go(.Title)
	case id == ID_RULES:
		app.page = 0
		go(.Rules)
	case id >= ID_LESS && id < ID_LESS + 3:
		buy(Shop(id - ID_LESS), -1)
	case id >= ID_MORE && id < ID_MORE + 3:
		buy(Shop(id - ID_MORE), 1)
	case id >= ID_LESS10 && id < ID_LESS10 + 3:
		buy(Shop(id - ID_LESS10), -10)
	case id >= ID_MORE10 && id < ID_MORE10 + 3:
		buy(Shop(id - ID_MORE10), 10)
	case id >= ID_TASK && id < ID_TASK + 3:
		app.task = game.Task(id - ID_TASK)
		app.men = 99
		fix_order()
		beep(440, 30)
	case id == ID_UP:
		direction(1)
	case id == ID_DOWN:
		direction(-1)
	case id == ID_DOWN2:
		direction(-2)
	case id == ID_FROM_LESS:
		choose_camp(app.from - 1)
	case id == ID_FROM_MORE:
		choose_camp(app.from + 1)
	case id == ID_MEN_LESS:
		app.men -= 1
		fix_order()
	case id == ID_MEN_MORE:
		app.men += 1
		fix_order()
	case id == ID_MEN_ALL:
		app.men = 99
		fix_order()
	case id == ID_SEND:
		send()
	case id == ID_ASSAULT:
		try_summit()
	case id == ID_REST:
		sleep()
	case id > ID_CAMP && id <= ID_CAMP + game.CAMPS:
		choose_camp(id - ID_CAMP)
	}
}

// ---- drawing ----

PAGES := [3][]string {
	{
		"YOU ARE IN CHARGE OF AN EXPEDITION TO CLIMB MT. EVEREST.",
		"YOUR PARTY CONSISTS OF 10 CLIMBERS INCLUDING YOURSELF.",
		"YOU WILL NEED TO HIRE SHERPAS TO HELP CLIMB.",
		"YOU WILL BUY FOOD AND OXYGEN TANKS AT KATMANDU.",
		"ALL BILLS ARE IN RUPEES: 10 RUPEES = 1 DOLLAR.",
		"",
		"EACH CLIMBER CAN CARRY 20 LBS OF FOOD AND 20 OF GEAR,",
		"OR INSTEAD, 4 OXYGEN TANKS. LOADS CAN BE CARRIED UP OR",
		"DOWN ONE CAMP EACH DAY. AN UNLOADED CLIMBER CAN GO UP",
		"ONE CAMP, OR DOWN ONE OR TWO.",
		"",
		"A CLIMBER EATS 2 LBS OF FOOD A DAY.",
	},
	{
		"EACH CLIMBER NEEDS ONE OXYGEN TANK FOR EACH NIGHT AT",
		"CAMP 6. YOUR PURPOSE IS TO GET 2 OR MORE CLIMBERS THERE.",
		"IF THEY HAVE 2 TANKS AND 2 LBS OF FOOD EACH IN THE",
		"MORNING, AND IF THE WEATHER IS GOOD, THEY CAN REACH THE",
		"SUMMIT.",
		"",
		"THE WEATHER IS BAD ONE OUT OF 5 DAYS. AFTER ALL THE WORK",
		"IS DONE FOR THE DAY, EVERYONE GOES TO SLEEP.",
		"",
		"DURING THE NIGHT, THERE IS A 1 IN 10 CHANCE OF AN",
		"AVALANCHE. IT WILL HIT ONE OF THE CAMPS, DESTROYING",
		"EVERYTHING.",
	},
	{
		"IF CLIMBERS ARE KILLED, A DAY OF MOURNING IS OBSERVED.",
		"EVERYONE STAYS IN CAMP.",
		"",
		"IF YOU RUN OUT OF FOOD OR OXYGEN AT A CAMP, IT MUST BE",
		"RESUPPLIED, OR EVACUATED. 2 DAYS WITHOUT WILL KILL A",
		"CLIMBER.",
		"",
		"THE MONSOON STARTS 30 DAYS AFTER THE SEASON DOES: YOU",
		"MUST GET TO THE SUMMIT BY THEN. YOU DO NOT NEED TO BRING",
		"THE CLIMBERS DOWN FROM THE SUMMIT. WHEN THEY HAVE MADE",
		"IT, THEY WILL BE SO ECSTATIC, THEY WILL FLY DOWN.",
		"BEST OF LUCK ON YOUR GREAT ADVENTURE!",
	},
}

CAMP_AT := [game.CAMPS + 1]int{0, 910, 800, 593, 485, 280, 90} // CL
INFO_AT := [game.CAMPS + 1]int{0, 962, 861, 654, 546, 337, 151} // IN

btn :: proc(x, y, w, h: int, label: string, id: int, fg: u32 = TEXT, bg: u32 = BTN) {
	gfx.rect(x, y, w, h, bg)
	gfx.frame(x, y, w, h, fg == INK ? GOLD : DIM)
	gfx.text_c(x + w / 2, y + (h - 8) / 2 + 1, label, fg)
	gfx.zone(x, y, w, h, id)
}

p :: proc(pos: int, s: string, tint: u8 = 0) {
	trs80.print_at(&app.scr, pos, s, false, tint)
}

line :: proc(row: int, s: string, tint: u8 = 0) {
	p(row * trs80.COLS + 2, s, tint)
}

show_screen :: proc() {
	trs80.draw(&app.scr, 0, 0, CW, CH, COLOURS[:], BG)
	gfx.rect(0, PANEL_Y, W, H - PANEL_Y, 0x0e1612)
}

next_button :: proc(label: string) {
	gfx.button(16, PANEL_Y + 24, label, ID_NEXT, INK, GOLD, 2)
}

comma :: proc(n: int) -> string {
	return n >= 1000 ? fmt.tprintf("%d,%03d", n / 1000, n % 1000) : fmt.tprintf("%d", n)
}

// Lines 6510 to 6560.
mountain :: proc(s: ^trs80.Screen) {
	for x in 1 ..= 23 {trs80.set(s, x, 47 - x * 2, T_SNOW)}
	for x in 23 ..= 44 {trs80.set(s, x, (x - 12) / 3, T_SNOW)}
	for x in 44 ..= 70 {trs80.set(s, x, 10, T_SNOW)}
	for x in 70 ..= 80 {trs80.set(s, x, x - 60, T_SNOW)}
	for x in 80 ..= 85 {trs80.set(s, x, 20 - (x - 79), T_SNOW)}
	for x in 85 ..= 90 {trs80.set(s, x, 14, T_SNOW)}
	for x in 90 ..= 122 {trs80.set(s, x, x - 76, T_SNOW)}
}

draw :: proc() {
	gfx.begin_buttons()
	gfx.clear(BG)
	switch app.state {
	case .Title:
		draw_title()
	case .Rules:
		gfx.text_c(W / 2, 24, "EVEREST", GOLD, 3)
		page := PAGES[min(app.page, len(PAGES) - 1)]
		for l, i in page {gfx.text(28, 90 + i * 20, l, TEXT)}
		gfx.button(28, 370, app.page == len(PAGES) - 1 ? "TO KATMANDU (ENTER)" : "CONTINUE (ENTER)", ID_NEXT, INK, GOLD, 2)
	case .Katmandu:
		draw_shop()
	case .Morning:
		draw_morning()
	case .Work:
		draw_work()
	case .Night:
		draw_night()
	case .Summit:
		draw_summit()
	case .Account:
		draw_account()
	}
}

draw_title :: proc() {
	s := &app.scr
	trs80.cls(s)
	mountain(s)
	trs80.draw(s, 0, 60, CW, CH, COLOURS[:], BG)
	gfx.text_c(W / 2, 24, "EVEREST", GOLD, 4)
	gfx.text_c(W / 2, 246, "GREETINGS OH GREAT EXPLORER.", TEXT)
	gfx.text_c(W / 2, 262, "I UNDERSTAND IT IS YOUR WISH", TEXT)
	gfx.text_c(W / 2, 278, "TO CLIMB MT. EVEREST.", TEXT)
	gfx.button(W / 2 - 112, 300, "START (ENTER)", ID_NEXT, INK, GOLD, 2)
	gfx.button(W / 2 - 76, 344, "INSTRUCTIONS (I)", ID_RULES, TEXT, BTN)
	if app.best_days > 0 {
		gfx.text_c(W / 2, 384, fmt.tprintf("BEST CLIMB: DAY %d. CHEAPEST: %s RUPEES.", app.best_days, comma(app.best_cost)), GREEN)
	}
	gfx.rect(0, 452, W, 60, BG)
	gfx.text_c(W / 2, 464, "AFTER \"EVEREST\" BY BYRON A. MYHRE", DIM)
	gfx.text_c(W / 2, 478, "(SOFTSIDE, NOVEMBER 1979).", DIM)
}

draw_shop :: proc() {
	gfx.text(28, 24, "WELCOME TO ANCIENT AND FAMOUS KATMANDU", GOLD)
	gfx.text(28, 44, "I AM AHANG GOMBU. HERE YOU MAY BUY ALL YOUR PROVISIONS", TEXT)
	gfx.text(28, 58, "AND HIRE YOUR SHERPAS.", TEXT)
	cursor := int(app.t * 3) % 2 == 0 ? "_" : " "
	gfx.text(28, 88, fmt.tprintf("WHAT NAME MAY I CALL YOU BY? %s%s", string(app.name[:app.name_len]), cursor), TEXT)
	labels := [Shop]string {
		.Food    = "FOOD, POUNDS",
		.Oxygen  = "OXYGEN TANKS",
		.Sherpas = "SHERPAS",
	}
	prices := [Shop]string {
		.Food    = "50 RUPEES A POUND",
		.Oxygen  = "500 RUPEES EACH",
		.Sherpas = "50 RUPEES A DAY EACH",
	}
	for r in Shop {
		i := int(r)
		y := 124 + i * 66
		lit := app.row == r
		gfx.rect(20, y, W - 40, 56, 0x0e1612)
		if lit {gfx.frame(20, y, W - 40, 56, GOLD)}
		gfx.text(32, y + 12, labels[r], lit ? GOLD : TEXT)
		gfx.text(32, y + 32, prices[r], DIM)
		btn(214, y + 12, 44, 32, "--", ID_LESS10 + i)
		btn(264, y + 12, 44, 32, "-", ID_LESS + i)
		gfx.text_c(350, y + 20, fmt.tprintf("%d", app.want[r]), GOLD, 2)
		btn(392, y + 12, 44, 32, "+", ID_MORE + i)
		btn(442, y + 12, 44, 32, "++", ID_MORE10 + i)
	}
	mouths := game.CLIMBERS + app.want[.Sherpas]
	gfx.text(28, 336, fmt.tprintf("LOW LEVEL BEARERS TO CAMP 1: %s RUPEES", comma(game.BEARERS)), DIM)
	gfx.text(28, 354, fmt.tprintf("YOUR BILL: %s RUPEES, AND %d A DAY FOR SHERPAS", comma(game.bill(app.want[.Food], app.want[.Oxygen])), app.want[.Sherpas] * game.SHERPA_PAY), TEXT)
	gfx.text(28, 372, fmt.tprintf("%d MOUTHS, YOURS INCLUDED, EAT %d POUNDS A DAY", mouths, mouths * 2), TEXT)
	if app.want[.Food] < 2 * mouths || app.want[.Oxygen] == 0 {
		gfx.text(28, 390, "WITHOUT FOOD OR OXYGEN YOU WILL NOT LAST A NIGHT!", RED)
	}
	gfx.button(28, 420, "START YOUR GREAT JOURNEY (ENTER)", ID_NEXT, INK, GOLD)
	gfx.button(W - 80, 420, "MENU", ID_MENU, TEXT, BTN)
	gfx.text(28, 460, "KEYS: UP AND DOWN CHOOSE, LEFT AND RIGHT CHANGE.", DIM)
}

draw_morning :: proc() {
	s := &app.scr
	e := &app.e
	trs80.cls(s)
	if e.mourning {
		// lines 4010 to 4070
		for x in 10 ..= 95 {
			trs80.set(s, x, 5, T_DIM)
			trs80.set(s, x, 35, T_DIM)
		}
		for y in 5 ..= 35 {
			trs80.set(s, 10, y, T_DIM)
			trs80.set(s, 95, y, T_DIM)
		}
		p(263, " IN MEMORY OF OUR DEPARTED CLIMBERS")
		p(328, " THIS DAY WILL BE ONE OF MOURNING")
		p(457, " THERE WILL BE NO CLIMBING TODAY")
		p(519, " EVERYONE WILL REMAIN IN THEIR CAMPS")
		p(649, trs80.repeat(30, '+'))
		p(13 * 64 + 7, fmt.tprintf("DAY %d", e.day))
		show_screen()
		next_button("CONTINUE (ENTER)")
		return
	}
	// lines 3060 to 3067, the sun coming up
	n := min(20, int(app.since * 30))
	for c in 1 ..= n {
		trs80.set(s, 55 - 2 * c, 20, T_GOLD)
		trs80.set(s, 55 - c, 20 - c, T_GOLD)
		trs80.set(s, 55, 20 - c, T_GOLD)
		trs80.set(s, 55 + c, 20 - c, T_GOLD)
		trs80.set(s, 55 + 2 * c, 20, T_GOLD)
	}
	if e.day > 1 {
		line(8, "THE SUN IS RISING, A NEW DAY IS HERE")
	} else {
		line(7, fmt.tprintf("WELCOME TO BASE CAMP GREAT %s, I AM INGTEMBA GOMBU.", name()))
		line(8, "ALL YOUR EQUIPMENT HAS BEEN SENT TO CAMP 1.")
	}
	line(9, fmt.tprintf("TODAY IS DAY %d OF OUR EXPEDITION", e.day), T_GOLD)
	line(11, "THE WEATHER REPORT FROM BASE CAMP IS:")
	storm := e.sky == .Storm
	switch e.sky {
	case .Fair:
		line(12, "THE BAROMETER IS RISING-FAIR AND SUNNY", T_GREEN)
	case .High_Clouds:
		line(12, "THE BAROMETER IS UNSTABLE-HIGH CLOUDS", T_GREEN)
	case .Scattered:
		line(12, "THE BAROMETER IS STABLE-SCATTERED CLOUDS", T_GREEN)
	case .Overcast:
		line(12, "THE BAROMETER IS STABLE-HIGH OVERCAST CLOUDS", T_GREEN)
	case .Storm:
		line(12, "THE BAROMETER IS FALLING, A SEVERE STORM IS HITTING", T_RED)
		line(13, "THE HIGHER CAMPS. NO CLIMBING TODAY, EVERYONE WILL STAY", T_RED)
		line(14, "IN THEIR TENTS.", T_RED)
	}
	if !storm {
		winds := [4]string{"NORTH", "EAST", "SOUTH", "WEST"}
		line(13, fmt.tprintf("THE TEMPERATURE FOR TODAY IS %d CELSIUS", e.temperature))
		line(14, fmt.tprintf("THE WIND IS FROM THE %s AT %d KILOMETERS/HR", winds[e.wind_from], e.wind))
	}
	show_screen()
	next_button(storm ? "STAY IN (ENTER)" : "START WORK (ENTER)")
}

draw_work :: proc() {
	s := &app.scr
	e := &app.e
	trs80.cls(s)
	mountain(s)
	p(30, fmt.tprintf("%s'S EVEREST EXPEDITION", name()))
	p(110, fmt.tprintf("DAY %d", e.day), T_GOLD)
	to := app.from + app.step
	for i in 1 ..= game.CAMPS {
		c := e.camp[i]
		m := e.moving[i]
		tint := u8(0)
		if i == app.from {tint = T_GOLD} else if i == to {tint = T_GREEN}
		warn := e.hungry[i] || (i == game.CAMPS && e.breathless)
		p(CAMP_AT[i], fmt.tprintf("CAMP %d%s", i, warn ? " !!" : ""), warn && int(app.t * 3) % 2 == 0 ? T_RED : tint)
		p(INFO_AT[i], fmt.tprintf("FO=%d O2=%d P=%d", c.food, c.o2, c.men), c == {} ? T_DIM : tint)
		row, col := INFO_AT[i] / 64, INFO_AT[i] % 64
		if m != {} {
			// what arrives tonight, after the camp's name
			p(CAMP_AT[i] + (warn ? 10 : 7), fmt.tprintf("+%d/%d/%d", m.food, m.o2, m.men), T_SNOW)
		}
		gfx.zone(max(0, col * CW - 16), (row - 1) * CH, 26 * CW, 2 * CH, ID_CAMP + i)
	}
	show_screen()

	y := PANEL_Y + 6
	names := [game.Task]string {
		.Food   = "1 CARRY FOOD",
		.Oxygen = "2 CARRY O2",
		.Climb  = "3 CLIMB",
	}
	x := 8
	for t in game.Task {
		lit := app.task == t
		btn(x, y, 108, 26, names[t], ID_TASK + int(t), lit ? INK : TEXT, lit ? GOLD : BTN)
		x += 112
	}
	btn(W - 164, y, 156, 26, "5 ASSAULT SUMMIT", ID_ASSAULT, INK, SNOW)

	y += 32
	gfx.text(8, y + 9, "FROM", DIM)
	btn(44, y, 28, 26, "-", ID_FROM_LESS)
	gfx.text_c(86, y + 9, fmt.tprintf("%d", app.from), GOLD)
	btn(100, y, 28, 26, "+", ID_FROM_MORE)
	dirs := [3]struct {
		label:  string,
		id, by: int,
	}{{"UP", ID_UP, 1}, {"DOWN", ID_DOWN, -1}, {"DOWN 2", ID_DOWN2, -2}}
	x = 136
	for d in dirs {
		if d.by == -2 && app.task != .Climb {continue}
		lit := app.step == d.by
		w := len(d.label) * 8 + 12
		btn(x, y, w, 26, d.label, d.id, lit ? INK : TEXT, lit ? GREEN : BTN)
		x += w + 4
	}
	btn(276, y, 28, 26, "-", ID_MEN_LESS)
	gfx.text_c(332, y + 9, fmt.tprintf("%d MEN", app.men), GOLD)
	btn(360, y, 28, 26, "+", ID_MEN_MORE)
	btn(392, y, 36, 26, "ALL", ID_MEN_ALL)
	btn(434, y, 70, 26, "SEND", ID_SEND, INK, GOLD)

	y += 32
	load := ""
	switch app.task {
	case .Food:
		load = fmt.tprintf("%d LBS OF FOOD", app.men * game.FOOD_LOAD)
	case .Oxygen:
		load = fmt.tprintf("%d TANKS OF OXYGEN", app.men * game.O2_LOAD)
	case .Climb:
		load = "NO LOAD"
	}
	if app.msg != "" {
		gfx.text(8, y + 4, app.msg, app.bad ? RED : GREEN)
	} else {
		gfx.text(8, y + 4, fmt.tprintf("CAMP %d TO CAMP %d: %d CARRYING %s", app.from, to, app.men, load), DIM)
	}
	gfx.text(8, y + 22, "TAP A CAMP, OR ARROWS, U, D", DIM)
	gfx.text(8, y + 36, "AND ENTER. +FOOD/O2/MEN: TONIGHT", DIM)
	btn(W - 232, y + 20, 224, 28, "6 STOP WORK, REST OVERNIGHT", ID_REST, INK, GREEN)
}

draw_night :: proc() {
	s := &app.scr
	e := &app.e
	n := &app.report
	trs80.cls(s)
	if n.avalanche > 0 && app.since < 2.2 {
		// lines 4740 to 4820: the word tumbling down the screen
		word := "AVALANCHE"
		for k in 0 ..< min(9, int(app.since * 8) + 1) {
			letter := word[k:k + 1]
			for m in ([4]int{1, 2, 4, 6}) {p((k + 1) * 64 + (k + 1) * m, letter, T_RED)}
		}
		p(785, "RUN FOR YOUR LIVES", int(app.t * 6) % 2 == 0 ? T_RED : 0)
		show_screen()
		return
	}
	line(1, app.mourned ? "A DAY OF MOURNING HAS PASSED" : "THE SUN IS SETTING-EVERYONE IN HIS TENT")
	row := 3
	if n.avalanche > 0 {
		line(row, fmt.tprintf("AVALANCHE! CAMP %d IS DESTROYED", n.avalanche), T_RED)
		line(row + 1, fmt.tprintf("YOU LOST %d POUNDS OF FOOD, %d TANKS OF OXYGEN, AND %d CLIMBERS", n.lost.food, n.lost.o2, n.lost.men), T_RED)
		row += 3
	}
	quiet := n.avalanche == 0
	for i in 1 ..= game.CAMPS {
		if n.hungry[i] {
			line(row, fmt.tprintf("EMERGENCY-OUT OF FOOD AT CAMP %d. FEED OR EVACUATE THEM", i), T_GOLD)
			row += 1
			quiet = false
		}
		if n.starved[i] {
			line(row, fmt.tprintf("ONE CLIMBER JUST STARVED TO DEATH IN CAMP %d", i), T_RED)
			row += 1
			quiet = false
		}
	}
	if n.breathless {
		line(row, "INADEQUATE OXYGEN FOR SURVIVAL AT CAMP 6. EVACUATE", T_GOLD)
		line(row + 1, "PERSONNEL OR BRING OXYGEN TOMORROW", T_GOLD)
		row += 2
		quiet = false
	}
	if n.suffocated {
		line(row, "ONE CLIMBER JUST DIED AT CAMP 6 FOR LACK OF OXYGEN", T_RED)
		row += 1
		quiet = false
	}
	if quiet {line(row, "ALL IS QUIET ON THE MOUNTAIN", T_DIM)}
	#partial switch e.ending {
	case .No_Food:
		line(14, "NO MORE FOOD-EXPEDITION OVER", T_RED)
	case .No_Oxygen:
		line(14, "NO MORE OXYGEN-EXPEDITION OVER", T_RED)
	case .No_Personnel:
		line(14, "NO MORE PERSONNEL-EXPEDITION OVER", T_RED)
	case .Monsoon:
		line(13, "MONSOON   MONSOON   MONSOON   MONSOON", int(app.t * 4) % 2 == 0 ? T_SNOW : 0)
		line(14, "THE CLIMBING SEASON IS OVER", T_RED)
	}
	show_screen()
	next_button("CONTINUE (ENTER)")
}

draw_summit :: proc() {
	s := &app.scr
	trs80.cls(s)
	if app.since < 1.6 {
		// line 2320, scattered from a fixed sequence so it does not flicker
		r := u32(7)
		for _ in 0 ..< int(app.since * 40) {
			r = r * 1103515245 + 12345
			p(int(r >> 16) % 1000, "YOU MADE IT ! ! !", u8((r >> 8) % 5))
		}
		show_screen()
		return
	}
	// lines 2350 to 2470: a flag of zigzags on a pole in the snow
	for a in 768 ..< 1023 {p(a, "\xbf", T_SNOW)}
	for a in ([8]int{735, 736, 671, 672, 607, 608, 543, 544}) {p(a, "\xbf")}
	for k in 1 ..= 20 {
		trs80.set(s, k, 22 - k, T_SNOW)
		trs80.set(s, k + 19, k + 1, T_SNOW)
		trs80.set(s, k + 39, 23 - k, T_SNOW)
		trs80.set(s, k + 59, k + 1, T_SNOW)
		trs80.set(s, k + 79, 23 - k, T_SNOW)
		trs80.set(s, k + 99, k + 1, T_SNOW)
	}
	for k in 11 ..= 20 {
		trs80.set(s, k, 2 + k, T_SNOW)
		trs80.set(s, k + 79, k + 2, T_SNOW)
	}
	p(473, " THE SUMMIT", T_GOLD)
	show_screen()
	next_button("FLY DOWN (ENTER)")
}

draw_account :: proc() {
	s := &app.scr
	e := &app.e
	trs80.cls(s)
	food, o2 := game.used(e)
	line(0, fmt.tprintf("YOUR QUEST IS FINISHED, OH %s OUR LEADER", name()), T_GOLD)
	line(1, "HERE IS THE ACCOUNTING OF YOUR EVEREST ADVENTURE")
	p(128, trs80.repeat(60, '-'), T_DIM)
	line(3, fmt.tprintf("YOUR ADVENTURE LASTED %d DAYS", e.ending == .Monsoon ? game.SEASON : e.day))
	line(4, fmt.tprintf("YOU BEGAN WITH %d POUNDS OF FOOD AND %d TANKS OF OXYGEN", e.bought.food, e.bought.o2))
	line(5, fmt.tprintf("YOU HAD A TEAM OF 10 CLIMBERS AND HIRED %d SHERPAS", e.bought.men))
	line(6, fmt.tprintf("YOUR JOURNEY COST $%s", comma(e.money / 10)))
	row := 7
	if e.money > 80000 { // line 5080
		line(row, "YOU WILL BE GIVING FUND RAISING DINNERS FOR 5 YEARS", T_RED)
		row += 1
	}
	line(row, fmt.tprintf("%d CLIMBERS DIED", e.killed), e.killed > 0 ? T_RED : 0)
	row += 1
	if e.killed > 3 { // line 5100
		line(row, "YOU WILL BE IN JAIL FOR 3 YEARS FOR NEGLIGENT HOMICIDE", T_RED)
		row += 1
	}
	won := e.ending == .Summit
	line(row, won ? "YOU MADE THE SUMMIT" : "YOU DID NOT MAKE THE SUMMIT", won ? T_GREEN : T_RED)
	line(row + 1, fmt.tprintf("YOU USED %d POUNDS OF FOOD AND %d TANKS OF OXYGEN", food, o2))
	line(row + 3, "I HOPE THE EXPERIENCE WAS WORTH IT")
	show_screen()
	next_button("AGAIN (ENTER)")
	if app.best_days > 0 {
		gfx.text(16, PANEL_Y + 70, fmt.tprintf("BEST CLIMB: DAY %d. CHEAPEST: %s RUPEES.%s", app.best_days, comma(app.best_cost), app.new_record ? " A NEW RECORD!" : ""), app.new_record ? GREEN : DIM)
	}
}
