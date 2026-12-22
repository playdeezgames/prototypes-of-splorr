package everest

// Everest. After "Everest" by Byron A. Myhre (SoftSide, November 1979), a climb "using assault
// tactics". From the listing: food at 50 rupees a pound, oxygen at 500 a tank and 40,000 for the
// low level bearers (lines 370 to 555); ten climbers and the Sherpas start at Camp 1 with
// everything (line 675). A person carries 20 pounds of food or four tanks one camp up or down, or
// climbs up one or down one or two (lines 1500 to 2050), once a day: they arrive at night (line
// 2840). Weather stops all work one day in five (lines 4120 to 4220). At night an avalanche comes
// one time in ten and takes one of the six camps (lines 4700 to 4890); everyone eats two pounds,
// and at Camp 6 breathes a tank; a camp short two nights running loses someone (lines 2870 to
// 2965), and a death brings a day of mourning (lines 4000 to 4080). Two or more at Camp 6 with two
// tanks and two pounds each can take the summit (lines 2200 to 2305). The monsoon ends it after
// day 30 (line 700).
// Readings: Sherpas are paid 50 rupees a day as line 3030 and the article have it (line 460 and
// the instructions say 100); oxygen runs out as the instructions say, a warning and then a death
// (line 2950 clears the warning at once, so in the listing nobody ever dies of it).
// Pure rules: no platform imports.

CAMPS :: 6
CLIMBERS :: 10
SEASON :: 30
FOOD_PRICE :: 50
O2_PRICE :: 500
BEARERS :: 40000
SHERPA_PAY :: 50
FOOD_LOAD :: 20
O2_LOAD :: 4
MAX_FOOD :: 2000
MAX_O2 :: 200
MAX_SHERPAS :: 40

Stock :: struct {
	food, o2, men: int,
}

Task :: enum {
	Food,
	Oxygen,
	Climb,
}

Refusal :: enum {
	None,
	Unclear,
	No_Such_Camp,
	Too_Far_Loaded,
	Too_Far,
	Too_Few_Men,
	Too_Little_Food,
	Too_Little_O2,
}

Assault_Lack :: struct {
	men, o2, food: bool,
}

Ending :: enum {
	None,
	Summit,
	Monsoon,
	No_Food,
	No_Oxygen,
	No_Personnel,
}

Sky :: enum {
	Fair,
	High_Clouds,
	Storm,
	Scattered,
	Overcast,
}

Night :: struct {
	avalanche:  int, // the camp, or 0
	lost:       Stock,
	hungry:     [CAMPS + 1]bool,
	starved:    [CAMPS + 1]bool,
	breathless: bool,
	suffocated: bool,
}

Expedition :: struct {
	bought:      Stock, // men: Sherpas
	camp:        [CAMPS + 1]Stock, // 1 to 6
	moving:      [CAMPS + 1]Stock, // arriving tonight
	hungry:      [CAMPS + 1]bool, // SP
	breathless:  bool, // SQ
	mourning:    bool, // DE
	killed:      int,
	day:         int,
	money:       int,
	sky:         Sky,
	temperature: int,
	wind:        int,
	wind_from:   int, // 0 north, then clockwise
	ending:      Ending,
	rng:         u64,
}

next_random :: proc(e: ^Expedition) -> f32 {
	x := e.rng
	x ~= x << 13
	x ~= x >> 7
	x ~= x << 17
	e.rng = x
	return f32(x >> 40) / f32(1 << 24)
}

// RND(n): 1 to n.
rnd :: proc(e: ^Expedition, n: int) -> int {
	return min(n, int(next_random(e) * f32(n)) + 1)
}

bill :: proc(food, o2: int) -> int {
	return food * FOOD_PRICE + o2 * O2_PRICE + BEARERS
}

start :: proc(e: ^Expedition, food, o2, sherpas: int, seed: u64) {
	e^ = {}
	e.rng = seed | 1
	for _ in 0 ..< 4 {next_random(e)}
	e.bought = {food, o2, sherpas}
	e.money = bill(food, o2)
	e.day = 1
	e.camp[1] = {food, o2, sherpas + CLIMBERS}
	new_weather(e)
}

new_weather :: proc(e: ^Expedition) {
	e.sky = Sky(rnd(e, 5) - 1)
	e.temperature = rnd(e, 30) - 20
	e.wind_from = rnd(e, 4) - 1
	e.wind = rnd(e, 50)
}

// Whether anyone may work today.
working_day :: proc(e: ^Expedition) -> bool {
	return e.ending == .None && !e.mourning && e.sky != .Storm
}

order :: proc(e: ^Expedition, task: Task, from, to, men: int) -> Refusal {
	if from <= 0 || to <= 0 || men <= 0 || from == to {return .Unclear}
	if from > CAMPS || to > CAMPS {return .No_Such_Camp}
	step := to - from
	if task == .Climb {
		if step != 1 && step != -1 && step != -2 {return .Too_Far}
	} else if abs(step) != 1 {
		return .Too_Far_Loaded
	}
	c := &e.camp[from]
	m := &e.moving[to]
	if c.men < men {return .Too_Few_Men}
	switch task {
	case .Food:
		if c.food < FOOD_LOAD * men {return .Too_Little_Food}
		c.food -= FOOD_LOAD * men
		m.food += FOOD_LOAD * men
	case .Oxygen:
		if c.o2 < O2_LOAD * men {return .Too_Little_O2}
		c.o2 -= O2_LOAD * men
		m.o2 += O2_LOAD * men
	case .Climb:
	}
	c.men -= men
	m.men += men
	return .None
}

// The most who could do a task from a camp now.
most :: proc(e: ^Expedition, task: Task, from: int) -> int {
	c := e.camp[from]
	switch task {
	case .Food:
		return min(c.men, c.food / FOOD_LOAD)
	case .Oxygen:
		return min(c.men, c.o2 / O2_LOAD)
	case .Climb:
	}
	return c.men
}

// Lines 2200 to 2290: everyone at Camp 6 goes.
assault :: proc(e: ^Expedition) -> (lack: Assault_Lack, ok: bool) {
	c := &e.camp[CAMPS]
	lack = {c.men < 2, c.o2 < 2 * c.men, c.food < 2 * c.men}
	if lack != {} {return lack, false}
	c.o2 -= 2 * c.men
	c.food -= 2 * c.men
	e.ending = .Summit
	return lack, true
}

// Lines 2800 to 3060: arrivals, avalanche, food, oxygen, pay, and the next morning's weather.
night :: proc(e: ^Expedition) -> (n: Night) {
	if e.ending != .None {return}
	e.mourning = false
	for i in 1 ..= CAMPS {
		e.camp[i].food += e.moving[i].food
		e.camp[i].o2 += e.moving[i].o2
		e.camp[i].men += e.moving[i].men
		e.moving[i] = {}
	}
	if rnd(e, 10) == 5 {
		a := rnd(e, CAMPS)
		n.avalanche = a
		n.lost = e.camp[a]
		if n.lost.men > 0 {
			e.mourning = true
			e.killed += n.lost.men
		}
		e.camp[a] = {}
	}
	food, o2, men := 0, 0, 0
	for i in 1 ..= CAMPS {
		c := &e.camp[i]
		if c.food < 2 * c.men {
			if e.hungry[i] {
				n.starved[i] = true
				e.killed += 1
				e.mourning = true
				c.men -= 1
			} else {
				n.hungry[i] = true
				e.hungry[i] = true
			}
		}
		c.food -= 2 * c.men
		if c.food >= 0 {
			// not cleared on the night it was set: the food was short
			if !n.hungry[i] {e.hungry[i] = false}
		} else {
			c.food = 0
		}
		food += c.food
		o2 += c.o2
		men += c.men
	}
	top := &e.camp[CAMPS]
	if top.o2 < top.men {
		if e.breathless {
			n.suffocated = true
			e.killed += 1
			e.mourning = true
			top.men -= 1
			men -= 1
		} else {
			n.breathless = true
			e.breathless = true
		}
		top.o2 = max(0, top.o2 - top.men)
	} else {
		top.o2 -= top.men
		e.breathless = false
	}
	switch {
	case men == 0:
		e.ending = .No_Personnel
	case food == 0:
		e.ending = .No_Food
	case o2 == 0:
		e.ending = .No_Oxygen
	}
	if e.ending != .None {return}
	// lines 3010 to 3030: past ten dead, the Sherpas are counted down
	paid := e.killed > CLIMBERS ? e.bought.men + CLIMBERS - e.killed : e.bought.men
	e.money += SHERPA_PAY * paid
	e.day += 1
	if !e.mourning && e.day > SEASON {
		e.ending = .Monsoon
		return
	}
	new_weather(e)
	return
}

used :: proc(e: ^Expedition) -> (food, o2: int) {
	food, o2 = e.bought.food, e.bought.o2
	for i in 1 ..= CAMPS {
		food -= e.camp[i].food + e.moving[i].food
		o2 -= e.camp[i].o2 + e.moving[i].o2
	}
	return
}
