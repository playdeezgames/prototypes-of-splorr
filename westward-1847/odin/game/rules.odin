package westward

// Westward 1847. After "Westward 1847" by Jon C. Sherman (SoftSide, October 1979). The listing's
// game, step by step (line numbers are the listing's):
//
// 60-350  Claim a marksmanship (S, 1 ace to 5 shaky knees). Spend $700: the oxen team $200 to
//         $300, food, ammunition ($1 buys 50 bullets), clothing and miscellaneous supplies.
// 360-490 Each turn: out of supplies is death by pneumonia or injuries (1980), out of food is
//         starving (1960); the date moves on two weeks from March 29, 1847, and after December
//         20 the first blizzard kills the family (440). Negative stocks count as nothing.
// 500-600 Over 2040 miles is Oregon City. Choose to hunt or go on; every other turn a fort is
//         there too (F). Hunting needs more than 40 bullets.
// 610-750 At a fort each dollar buys 2/3 of a dollar of food, clothing or supplies, or 33
//         bullets; stopping costs 25 miles.
// 760-870 Hunting costs 15 miles and a shot (2140): a miss if the shot failed, or by chance
//         (TT/4 in 100, or 1 in 10 for each claimed level past the first); a quick shot (TT < 45)
//         is the big one, otherwise a bull's eye.
// 880     Under $15 of food after that, the family starves.
// 900-950 Eat poorly, moderately or well (food 5 x (E + 1) + 1 to 10); the wagon makes
//         200 - (220 - oxen)/3 + 1 to 10 miles.
// 960-1250 Riders, only on the first 950 miles and most likely around mile 400. They look
//         hostile or not, and the look is wrong one time in five. Run (20 miles gained, the
//         oxen tire), attack (a shot), go on, or circle the wagons (20 miles lost).
// 1260-1630 One mishap a turn by RND(85): a wagon wheel, an ox's leg, a broken arm, a stray ox,
//         a lost child or dog, bad water, bandits (a shot), a fire, fog, a snake, a river
//         crossing, wild animals (a shot), friendly Indians with food, hail; heavy rain before
//         mile 900.
// 1640-1730 Illness, more likely the worse you eat: mild, very bad or serious (a doctor).
// 1740-1950 Past mile 1050 the mountains: getting lost, a broken wagon, steep trails, cold
//         weather (under $20 of clothing freezes the family); then snow in the passes, worse
//         the later in the year, and freezing without clothing.
// 2020-2090 A death: a fancy funeral? Inform the next of kin ($4.50 for the telegraph)?
// 2140-2280 The shot: type the word shown (BANG, BLAM, WHAM or POW!) and the space bar within
//         50 x S turns of the loop.
//
// Readings (where the listing can't be followed as printed):
// - Line 990 lost a few characters in print: here the riders look friendly half the time.
// - Line 1150 sends a quick shot (TT < S x 28) to "YOU NEED PRACTICE" and a slow one to "NICE
//   SHOOTING": read the other way round, as the article's "the faster you type" says.
// - Line 1440 sends a wounded traveller with no money to starving (1960); here it is line
//   1970's death for want of a doctor, as line 1170 does.
// - A turn of the shot loop is TICK_MS milliseconds of real time.
// Pure rules: no platform imports.

import "core:fmt"
import "core:strings"

GOAL :: 2040
PLAINS :: 950 // riders and the plains end here
MOUNTAINS :: 1050
TICK_MS :: 30

FOOD :: 2
BULLETS :: 3
CLOTHING :: 4
MISC :: 5
CASH :: 6
OXEN :: 1

DATES := [20]string {
	"MARCH 29", "APRIL 12", "APRIL 26", "MAY 10", "MAY 24", "JUNE 7", "JUNE 21", "JULY 5",
	"JULY 19", "AUGUST 2", "AUGUST 16", "AUGUST 31", "SEPTEMBER 13", "SEPTEMBER 27",
	"OCTOBER 11", "OCTOBER 25", "NOVEMBER 8", "NOVEMBER 22", "DECEMBER 6", "DECEMBER 20",
}

WORDS := [4]string{"BANG", "BLAM", "WHAM", "POW!"}

// What the page should picture with a message.
Scene :: enum {
	Keep,
	Trail, // 2300: the wagon, mountains past 950, trees when there is no fort
	Fort,
	Hunt, // 2150: a wood and a deer
	Riders,
	Bandits,
	Fire,
	River,
	Animals,
	Rain,
	Mountains,
	Snow,
	Blank,
}

Need :: enum {
	Marksman,
	Buy, // five amounts at once
	Action,
	Fort, // fort_item 2..5 in turn
	Shoot,
	Eat,
	Tactics,
	Ack, // a message to read before going on
	Funeral, // Y or N
	Kin, // Y or N
	Over,
}

Shot_For :: enum {
	Hunt,
	Riders,
	Bandits,
	Animals,
}

Msg :: struct {
	text:  string,
	scene: Scene,
}

Game :: struct {
	s:          int, // the claimed marksmanship, 1 to 5
	a:          [7]int, // A(1) oxen, A(2) food, A(3) bullets, A(4) clothing, A(5) supplies, A(6) cash
	m:          int, // miles
	t:          int, // the turn (D$(T) is the date)
	f:          int, // 1 no fort this turn, -1 a fort
	f1:         int, // the riders: 1 friendly
	f2:         int, // through the first pass
	f3:         int, // an injury (dying of injuries rather than pneumonia)
	e:          int, // how well you eat
	need:       Need,
	shot_for:   Shot_For,
	word:       string,
	fort_item:  int,
	after_ack:  Stage,
	rain_r1:    int,
	msgs:       [dynamic]Msg,
	died:       bool,
	arrived:    bool,
	rng:        u64,
}

// Where play resumes after an Ack or a shot.
Stage :: enum {
	None,
	Turn,
	Post_Action,
	Hazards,
	Rain,
	Illness,
	Mountains,
	Snow,
	Dead,
}

next_random :: proc(g: ^Game) -> f64 {
	x := g.rng
	x ~= x << 13
	x ~= x >> 7
	x ~= x << 17
	g.rng = x
	return f64(x >> 11) / f64(u64(1) << 53)
}

// RND(n): 1 to n.
rnd :: proc(g: ^Game, n: int) -> int {
	return 1 + min(n - 1, int(next_random(g) * f64(n)))
}

say :: proc(g: ^Game, text: string, scene := Scene.Keep) {
	append(&g.msgs, Msg{strings.clone(text), scene})
}

clear_msgs :: proc(g: ^Game) {
	for m in g.msgs {delete(m.text)}
	clear(&g.msgs)
}

destroy :: proc(g: ^Game) {
	clear_msgs(g)
	delete(g.msgs)
}

init :: proc(g: ^Game, seed: u64) {
	destroy(g)
	g^ = {}
	g.rng = seed | 1
	for _ in 0 ..< 4 {next_random(g)}
	g.f = 1
	g.need = .Marksman
}

set_marksman :: proc(g: ^Game, s: int) {
	g.s = clamp(s, 1, 5) // line 100
	g.need = .Buy
}

// Lines 140 to 350: an error message, or "" when the spending is accepted.
buy :: proc(g: ^Game, oxen, food, ammo_dollars, clothing, misc: int) -> string {
	if oxen < 200 {return "NOT ENOUGH"}
	if oxen > 300 {return "TOO MUCH"}
	if food < 0 || ammo_dollars < 0 || clothing < 0 || misc < 0 {return "NO LESS THAN NOTHING"}
	left := 700 - oxen - food - ammo_dollars - clothing - misc
	if left < 0 {return "YOU OVERSPENT - YOU ONLY HAD $700 TO SPEND. TRY AGAIN"}
	g.a = {0, oxen, food, 50 * ammo_dollars, clothing, misc, left}
	clear_msgs(g)
	start_turn(g)
	return ""
}

date :: proc(g: ^Game) -> string {
	if g.t < 1 || g.t > len(DATES) {return ""}
	return DATES[g.t - 1]
}

ack_then :: proc(g: ^Game, next: Stage) {
	g.need = .Ack
	g.after_ack = next
}

// Lines 360 to 490.
start_turn :: proc(g: ^Game) {
	if g.a[MISC] < 0 {die_supplies(g); return}
	if g.a[FOOD] < 0 {die(g, "YOU RAN OUT OF FOOD AND STARVED TO DEATH"); return}
	g.t += 1
	if g.t > 20 {
		die(g, "YOU HAVE BEEN ON THE TRAIL TOO LONG ----- YOUR FAMILY DIES IN THE FIRST BLIZZARD OF WINTER.")
		return
	}
	for i in 1 ..= 6 {if g.a[i] < 0 {g.a[i] = 0}}
	say(g, "", g.f == -1 ? .Fort : .Trail)
	if g.a[FOOD] < 13 {say(g, "YOU'D BETTER DO SOME HUNTING OR BUY FOOD !!!")}
	// line 530
	if g.m > GOAL {arrive(g); return}
	g.need = .Action
}

fort_here :: proc(g: ^Game) -> bool {return g.f == -1}

// Lines 560 to 600: 1 hunt, 2 continue, 3 the fort (only on a fort turn).
action :: proc(g: ^Game, x: int) {
	if g.need != .Action {return}
	clear_msgs(g)
	choice := x
	if choice < 1 || choice > 3 || (choice == 3 && !fort_here(g)) {choice = 2}
	if choice == 1 && g.a[BULLETS] <= 40 {
		say(g, "SORRY -- YOU NEED MORE BULLETS TO GO HUNTING")
		return
	}
	g.f = -g.f
	switch choice {
	case 1:
		g.m -= 15
		start_shot(g, .Hunt)
		say(g, "", .Hunt)
	case 2:
		post_action(g)
	case 3:
		g.fort_item = FOOD
		g.need = .Fort
	}
}

// Lines 610 to 750: what to spend on food, bullets, clothing and supplies in turn.
fort_buy :: proc(g: ^Game, d: int) -> string {
	if g.need != .Fort {return ""}
	n := max(d, 0)
	if g.a[CASH] - n < 0 {return "YOU DON'T HAVE THAT MUCH - KEEP YOUR SPENDING DOWN"}
	g.a[CASH] -= n
	switch g.fort_item {
	case FOOD, CLOTHING, MISC:
		g.a[g.fort_item] += n * 2 / 3
	case BULLETS:
		g.a[BULLETS] += n * 33
	}
	g.fort_item += 1
	if g.fort_item > MISC {
		g.m -= 25
		clear_msgs(g)
		post_action(g)
	}
	return ""
}

start_shot :: proc(g: ^Game, why: Shot_For) {
	g.shot_for = why
	g.word = WORDS[rnd(g, 4) - 1] // line 2170: R = (RND(4) - 1) * 4 + 1
	g.need = .Shoot
}

// Turns of the loop allowed for the shot (line 2190).
shot_limit :: proc(g: ^Game) -> int {return 50 * g.s}

// Line 2140 onwards: typed is what was typed before the space bar (or "" if too slow), tt the
// turns of the loop it took. Sets X as the listing does: 0 a good shot, 4 too slow, 5 a miss.
shot :: proc(g: ^Game, typed: string, tt: int, too_slow: bool) {
	if g.need != .Shoot {return}
	clear_msgs(g)
	x := 0
	if too_slow {
		x = 4
		say(g, "SORRY -- YOU WHERE TOO SLOW")
	} else if typed != g.word {
		x = 5
		say(g, "YOU MISSED")
	}
	t := min(tt, shot_limit(g))
	switch g.shot_for {
	case .Hunt:
		hunt_result(g, x, t)
	case .Riders:
		riders_attack(g, x, t)
	case .Bandits:
		bandits(g, x, t)
	case .Animals:
		animals(g, x, t)
	}
}

// Lines 800 to 870.
hunt_result :: proc(g: ^Game, x, tt: int) {
	if x > 3 || rnd(g, 100) < tt / 4 || rnd(g, 10) < g.s {
		say(g, "YOU MISSED---AND YOUR DINNER GOT AWAY.....")
	} else if tt < 45 {
		say(g, "RIGHT BETWEEN THE EYES --- YOU GOT A BIG ONE FULL BELLIES TONIGHT!!")
		g.a[FOOD] += 52 + rnd(g, 10)
		g.a[BULLETS] -= 10 + rnd(g, 8)
	} else {
		say(g, "BULLS-EYE -- GOOD EATIN' TONIGHT !!")
		g.a[FOOD] += 50 - tt / 75
		g.a[BULLETS] -= 10 + tt / 5
	}
	ack_then(g, .Post_Action)
}

// Line 880.
post_action :: proc(g: ^Game) {
	if g.a[FOOD] < 15 {
		die(g, "YOU RAN OUT OF FOOD AND STARVED TO DEATH")
		return
	}
	g.need = .Eat
}

// Lines 900 to 950: 1 poorly, 2 moderately, 3 well. "" when done.
eat :: proc(g: ^Game, e: int) -> string {
	if g.need != .Eat || e < 1 || e > 3 {return ""}
	x := g.a[FOOD] - 5 * (e + 1) - rnd(g, 10)
	if x < 0 {return "*** YOU CAN'T EAT THAT WELL ***"}
	clear_msgs(g)
	g.e = e
	g.a[FOOD] = x
	g.m += 200 - (220 - g.a[OXEN]) / 3 + rnd(g, 10)
	riders(g)
	return ""
}

// Line 970's chance of riders, in 100.
riders_chance :: proc(m: int) -> f64 {
	d := f64(400 - m)
	return 10 * (5.2 - abs(d) / 90 + sqrt_pos((d / 900) * d / 90))
}

@(private)
sqrt_pos :: proc(v: f64) -> f64 {
	if v <= 0 {return 0}
	x := v
	for _ in 0 ..< 40 {x = 0.5 * (x + v / x)}
	return x
}

// Lines 960 to 1040.
riders :: proc(g: ^Game) {
	if g.m > PLAINS || f64(rnd(g, 100)) > riders_chance(g.m) {
		hazards(g)
		return
	}
	g.f1 = -1
	if rnd(g, 10) < 6 {g.f1 = 1}
	say(g, g.f1 == 1 ? "RIDERS APPROACHING. THEY DON'T LOOK HOSTILE" : "RIDERS APPROACHING. THEY LOOK HOSTILE", .Riders)
	g.need = .Tactics
}

// Lines 1050 to 1250: 1 run, 2 attack, 3 continue, 4 circle the wagons.
tactics :: proc(g: ^Game, x1: int) {
	if g.need != .Tactics || x1 < 1 || x1 > 4 {return}
	clear_msgs(g)
	if rnd(g, 5) == 1 {g.f1 = -g.f1}
	switch x1 {
	case 1:
		g.m += 20
		g.a[OXEN] -= 20
		if g.f1 == 1 {
			riders_outcome(g)
			return
		}
		g.a[BULLETS] -= 100
		say(g, "WHAT A FIGHT -- BUT YOU ESCAPED.")
		ack_then(g, .Hazards)
	case 2:
		start_shot(g, .Riders)
	case 3:
		riders_outcome(g)
	case 4:
		g.m -= 20
		if g.f1 == 1 {
			say(g, "THEY DIDN'T ATTACK")
		} else {
			say(g, "YOU DROVE THEM OFF")
			g.a[BULLETS] -= 100
		}
		ack_then(g, .Hazards)
	}
}

// Lines 1120 to 1180.
riders_attack :: proc(g: ^Game, x, tt: int) {
	g.a[BULLETS] -= 120 + tt / 3
	if x > 3 {
		say(g, "LOUSY SHOT --- YOU GOT KNIFED  YOU HAVE TO SEE OL' DOC BLANCHARD")
		g.a[CASH] -= 20
		if g.a[CASH] < 0 {
			g.f3 = 1
			die_doctor(g)
			return
		}
		ack_then(g, .Hazards)
		return
	}
	if tt < g.s * 28 {
		say(g, "NICE SHOOTING --- YOU DROVE THEM OFF")
		ack_then(g, .Hazards)
		return
	}
	say(g, "YOU NEED PRACTICE WITH YOUR COLT .45")
	riders_outcome(g)
}

// Lines 1190 to 1220.
riders_outcome :: proc(g: ^Game) {
	if g.f1 == 1 {
		say(g, "RIDERS WHERE FRIENDLY")
		ack_then(g, .Hazards)
		return
	}
	g.a[BULLETS] -= 150
	g.m -= 15
	g.a[OXEN] -= 10
	g.a[FOOD] -= 25
	g.a[CLOTHING] = int(f64(g.a[CLOTHING]) / 1.5)
	if g.a[BULLETS] < 0 {
		die(g, "RIDERS WERE HOSTILE. YOU RAN OUT OF AMMUNITION AND THE RIDERS KILLED YOU AND YOUR FAMILY")
		return
	}
	say(g, "RIDERS WERE HOSTILE --- CHECK FOR LOSSES")
	ack_then(g, .Hazards)
}

// Lines 1260 to 1600: one mishap, or none.
hazards :: proc(g: ^Game) {
	r1 := rnd(g, 85)
	switch {
	case r1 < 7:
		say(g, "BROKEN WAGON WHEEL -- YOU MUST STOP AND USE SUPPLIES TO FIX IT.", .Trail)
		g.m -= 5 + rnd(g, 5)
		g.a[MISC] -= 8
	case r1 < 12:
		say(g, "OX INJURES A LEG --- HE WILL SLOW YOU DOWN THE REST OF THE TRIP.", .Trail)
		g.a[OXEN] -= 15 + rnd(g, 10)
	case r1 < 14:
		say(g, rnd(g, 2) == 1 ? "YOUR SON BROKE HIS ARM -- YOU HAVE TO STOP AND MAKE A SLING." : "YOUR DAUGHTER BROKE HER ARM -- YOU HAVE TO STOP AND MAKE A SLING.", .Trail)
		g.m -= 5 + rnd(g, 5)
		g.a[MISC] -= 5
	case r1 < 16:
		say(g, "AN OX WANDERS OFF -- YOU MUST SPEND HALF A DAY LOOKING FOR IT.", .Trail)
		g.m -= 20
	case r1 < 18:
		x := rnd(g, 5)
		who := x < 3 ? "SON" : (x < 4 ? "DOG" : "DAUGHTER")
		him := x < 4 ? "HIM" : "HER"
		say(g, fmt.tprintf("YOUR %s WANDERS AWAY FROM THE WAGON -- YOU MUST SPEND TIME LOOKING FOR %s.", who, him), .Trail)
		g.m -= 10 + rnd(g, 10)
	case r1 < 23:
		say(g, "BAD WATER -- YOU MUST SPEND TIME LOOKING FOR A CLEAN SPRING.", .Trail)
		g.m -= 10 + rnd(g, 10)
	case r1 < 26:
		say(g, "BANDITS ATTACK", .Bandits)
		start_shot(g, .Bandits)
		return
	case r1 < 28:
		say(g, "THERE IS A FIRE IN YOUR WAGON -- FOOD, CLOTHING AND SUPPLIES ARE DAMAGED.", .Fire)
		g.a[FOOD] -= rnd(g, 80)
		g.a[BULLETS] -= rnd(g, 500)
		g.a[CLOTHING] -= rnd(g, 30)
		g.a[MISC] -= rnd(g, 10)
		g.m -= 25
	case r1 < 33:
		say(g, "YOU GET LOST IN HEAVY FOG.", .Trail)
		g.m -= 10 + rnd(g, 5)
	case r1 < 35:
		g.a[BULLETS] -= 10
		if rnd(g, 4) < 4 {
			say(g, "YOU KILL A POISONOUS SNAKE AFTER IT BITES YOU!", .Trail)
			g.a[MISC] -= 5
			if g.a[MISC] < 0 {
				die(g, "YOU HAVE RUN OUT OF MEDICINE - SO YOU DIE OF SNAKEBITE!")
				return
			}
		} else {
			say(g, "YOU KILL A POISONOUS SNAKE", .Trail)
		}
	case r1 < 45:
		say(g, "YOUR WAGON GETS SWAMPED FORDING A RIVER  YOU LOSE FOOD AND CLOTHING.", .River)
		g.a[FOOD] -= rnd(g, 30)
		g.a[CLOTHING] -= rnd(g, 20)
		g.m -= 15 + rnd(g, 10)
	case r1 < 55:
		say(g, "WILD ANIMALS ATTACK!!", .Animals)
		start_shot(g, .Animals)
		return
	case r1 < 61:
		say(g, "FRIENDLY INDIANS HELP YOU FIND MORE FOOD.", .Trail)
		g.a[FOOD] += rnd(g, 30)
	case r1 < 66:
		say(g, "HAIL STORM -- YOUR OXEN ARE INJURED AND YOUR WAGON DAMAGED!", .Rain)
		g.a[OXEN] -= rnd(g, 10)
		g.a[MISC] -= rnd(g, 10)
	case:
		rain(g, r1)
		return
	}
	ack_then(g, .Rain)
	g.rain_r1 = r1
}

// Lines 1390 to 1450 (with line 1440 read as 1970).
bandits :: proc(g: ^Game, x, tt: int) {
	g.a[BULLETS] -= tt
	shot_at := false
	if g.a[BULLETS] < 0 {
		say(g, "YOU RAN OUT OF BULLETS -- THEY GOT MOST OF YOUR MONEY.")
		g.a[CASH] = int(f64(g.a[CASH]) / 1.5)
		shot_at = rnd(g, 4) == 1
	} else {
		shot_at = x >= 3
	}
	if shot_at {
		limb := rnd(g, 2) == 1 ? "ARM" : "LEG"
		say(g, fmt.tprintf("THEY SHOT YOU IN THE %s AND TOOK ONE OF YOUR OXEN  BETTER HAVE THE DOC LOOK AT YOUR WOUND!", limb))
		g.f3 = 1
		g.a[MISC] -= 5
		g.a[OXEN] -= 20
		g.a[CASH] -= 20
		if g.a[CASH] < 0 {
			die_doctor(g)
			return
		}
	} else if g.a[BULLETS] >= 0 {
		say(g, "FASTEST DRAW IN THE WEST !!  YOU CHASED 'EM AWAY!")
	}
	g.rain_r1 = 25
	ack_then(g, .Rain)
}

// Lines 1540 to 1570.
animals :: proc(g: ^Game, x, tt: int) {
	g.a[BULLETS] -= tt / 2
	if g.a[BULLETS] < 0 {
		say(g, "YOU ARE TOO LOW ON BULLETS -- THE WOLVES OVERPOWER YOU!")
		g.a[FOOD] -= rnd(g, 20)
		g.a[MISC] -= 10
		if g.a[MISC] < 0 {
			g.f3 = 1
			die_supplies(g)
			return
		}
	} else if x > 3 {
		say(g, "THEY GOT AT YOUR FOOD AND CLOTHING!")
		g.a[FOOD] -= rnd(g, 20)
		g.a[CLOTHING] -= rnd(g, 10)
	} else {
		say(g, "NICE SHOOTIN' PARDNER -- THEY DIDN'T GET ANYTHING!")
	}
	g.rain_r1 = 54
	ack_then(g, .Rain)
}

// Lines 1620 and 1630.
rain :: proc(g: ^Game, r1: int) {
	if g.m <= 900 && r1 > 76 {
		say(g, "HEAVY RAIN -- YOU MUST STOP AND WAIT IT OUT.", .Rain)
		g.m -= 10 + rnd(g, 20)
		g.a[MISC] -= rnd(g, 10)
		g.f3 = 1
		ack_then(g, .Illness)
		return
	}
	illness(g)
}

// Lines 1640 to 1730.
illness :: proc(g: ^Game) {
	chance := [4]int{0, 26, 20, 13}
	if rnd(g, 100) >= chance[clamp(g.e, 1, 3)] {
		mountains(g)
		return
	}
	limit := (1 << uint(g.e)) + 1 // 2[E]+1: [ is the TRS-80's up arrow
	if rnd(g, 9) < limit {
		say(g, "MILD SICKNESS -- MEDICINE USED.")
		g.m -= 5
		g.a[MISC] -= 5
	} else if rnd(g, 10) < limit {
		say(g, "VERY BAD ILLNESS -- YOU MUST STOP AND RECOVER.")
		g.m -= 20
		g.a[MISC] -= 10
	} else {
		say(g, "SERIOUS ILLNESS -- YOU MUST STOP TO SEE A DOCTOR!")
		g.m -= 30
		g.a[MISC] -= 10
		g.a[CASH] -= 20
		if g.a[CASH] < 0 {
			die_doctor(g)
			return
		}
	}
	if g.a[MISC] < 0 {
		die_supplies(g)
		return
	}
	ack_then(g, .Mountains)
}

// Lines 1740 to 1830.
mountains :: proc(g: ^Game) {
	if g.m < MOUNTAINS {
		start_turn(g)
		return
	}
	r1 := rnd(g, 10)
	if r1 >= 5 {
		snow(g)
		return
	}
	g.a[OXEN] -= rnd(g, 5)
	switch r1 {
	case 1:
		say(g, "*** RUGGED MOUNTAINS ***  YOU GOT LOST -- YOU LOSE A DAY TRYING TO FIND THE TRAIL!", .Mountains)
		g.m -= 45
	case 2:
		say(g, "*** RUGGED MOUNTAINS ***  WAGON BREAKS DOWN -- YOU MUST USE SUPPLIES TO FIX IT.", .Mountains)
		g.m -= 15 + rnd(g, 20)
		g.a[MISC] -= 5
	case 3:
		say(g, "*** RUGGED MOUNTAINS ***  STEEP TRAILS SLOW YOU DOWN.", .Mountains)
		g.m -= 20 + rnd(g, 20)
	case 4:
		cold := g.a[CLOTHING] < 20
		say(g, cold ? "*** RUGGED MOUNTAINS ***  BRRRRRRRRRR!!!  *** COLD WEATHER ***  YOU DON'T HAVE ENOUGH CLOTHING." : "*** RUGGED MOUNTAINS ***  BRRRRRRRRRR!!!  *** COLD WEATHER ***  YOU HAVE ENOUGH CLOTHING.", .Mountains)
		if cold {
			die(g, "YOU AND YOUR FAMILY FREEZE TO DEATH!!")
			return
		}
	}
	ack_then(g, .Snow)
}

// Lines 1850 to 1950.
snow :: proc(g: ^Game) {
	snowed := false
	if g.f2 == 0 && rnd(g, 10) < 9 {
		g.f2 = 1
		snowed = true
	} else if (g.m < 1700 && rnd(g, 10) < 8) || rnd(g, 10) < 3 {
		// line 1910
		snowed = !(g.f2 == 1 && rnd(g, 10) < 11 - g.t)
		if !snowed {
			start_turn(g)
			return
		}
	}
	if !snowed {
		say(g, g.f2 == 0 ? "YOU MADE IT THROUGH SOUTH PASS  *** NO SNOW ***" : "YOU MADE IT THROUGH THE PASS  *** NO SNOW ***", .Mountains)
		g.f2 = 1
		ack_then(g, .Turn)
		return
	}
	say(g, "SNOW IN MOUNTAIN PASS -- TIME AND SUPPLIES LOST.", .Snow)
	g.a[OXEN] -= 5
	g.a[FOOD] -= 5
	g.a[MISC] -= rnd(g, 10)
	g.m -= 40 + rnd(g, 40)
	if g.a[CLOTHING] < 20 {
		die(g, "YOU DON'T HAVE ENOUGH WARM CLOTHING -- YOU AND YOUR FAMILY FREEZE TO DEATH!")
		return
	}
	ack_then(g, .Turn)
}

// Line 1970.
die_doctor :: proc(g: ^Game) {
	say(g, "YOU CAN'T AFFORD A DOCTOR  YOU DIED FROM LACK OF MEDICAL ATTENTION.")
	die_supplies(g)
}

// Lines 1980 to 2010.
die_supplies :: proc(g: ^Game) {
	die(g, g.f3 == 1 ? "YOU RAN OUT OF MEDICAL SUPPLIES.  YOU DIED OF INJURIES" : "YOU RAN OUT OF MEDICAL SUPPLIES.  YOU DIED OF PNEUMONIA.")
}

die :: proc(g: ^Game, why: string) {
	say(g, why, .Blank)
	g.died = true
	ack_then(g, .Dead)
}

// Line 2110.
arrive :: proc(g: ^Game) {
	g.arrived = true
	say(g, fmt.tprintf("YOU FINALLY ARRIVED AT OREGON CITY AFTER %d LONG MILES --- HOORAY!!!", g.m), .Trail)
	say(g, "*** CONGRATULATIONS ***")
	say(g, "WE WISH YOU A GOOD LIFE IN YOUR NEW HOME.")
	g.need = .Over
}

ack :: proc(g: ^Game) {
	if g.need != .Ack {return}
	clear_msgs(g)
	switch g.after_ack {
	case .Turn:
		start_turn(g)
	case .Post_Action:
		post_action(g)
	case .Hazards:
		hazards(g)
	case .Rain:
		rain(g, g.rain_r1)
	case .Illness:
		illness(g)
	case .Mountains:
		mountains(g)
	case .Snow:
		snow(g)
	case .Dead:
		g.need = .Funeral
	case .None:
	}
}

// Lines 2040 to 2090.
funeral :: proc(g: ^Game, yes: bool) {
	if g.need != .Funeral {return}
	g.need = .Kin
}

kin :: proc(g: ^Game, yes: bool) {
	if g.need != .Kin {return}
	clear_msgs(g)
	if yes {say(g, "THAT WILL BE $4.50 FOR THE TELEGRAPH CHARGE.")}
	say(g, "SORRY YOU DIDN'T MAKE IT TO OREGON. BETTER LUCK NEXT TIME.")
	g.need = .Over
}
