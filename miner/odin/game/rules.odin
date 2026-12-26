package miner

// Miner, after Phillip Case (SoftSide, February 1981). A claim of 1859 on its side: earth, a shaft with an elevator at
// the right, a bank above. Every square dug costs $5; the prospects cost nothing to try and hold gold, or worse.

W :: 28
H :: 15
SURFACE :: -2
TOPSOIL :: -1 // too loose to dig
BANK :: 20 // the bank's door on the surface
DIG :: 5
GOAL :: 7000
MONEY :: 500

Cell :: enum u8 {Earth, Open, Prospect, Rock, Water}
Level :: enum u8 {Rich, Listing, Poor}
PROSPECTS := [Level]int{.Rich = 44, .Listing = 35, .Poor = 29}
Event :: enum u8 {None, Walk, Dig, Lift, Blocked, Gold, Spring, Cave_In, Lost_Gold, Sandstone, Rock, Banked, Won, Broke, Quit}

Game :: struct {
	level:    Level,
	cell:     [H][W]Cell,
	at:       [2]int, // x = W is the elevator
	car:      int, // the elevator's row, SURFACE to H-1
	drowned:  int, // the shaft is under water from this row down
	money:    int,
	gold:     int, // ounces carried
	price:    int,
	found:    int, // the last nugget
	paid:     int, // what the bank last paid
	total:    int, // ounces found
	steps:    int,
	left:     int, // prospects not tried
	over:     bool,
	won:      bool,
	rng:      u64,
}

rnd :: proc(g: ^Game, n: int) -> int {
	g.rng ~= g.rng << 13
	g.rng ~= g.rng >> 7
	g.rng ~= g.rng << 17
	return int((g.rng >> 11) % u64(n))
}

start :: proc(g: ^Game, level: Level, seed: u64) {
	g^ = {level = level, rng = seed | 1, money = MONEY, car = SURFACE, at = {W - 3, SURFACE}, drowned = H}
	for _ in 0 ..< 8 {rnd(g, 2)}
	for g.left < PROSPECTS[level] {
		c := &g.cell[rnd(g, H)][rnd(g, W)]
		if c^ == .Earth {c^ = .Prospect; g.left += 1}
	}
	set_price(g)
}

set_price :: proc(g: ^Game) {g.price = 501 + rnd(g, 300)}
in_car :: proc(g: ^Game) -> bool {return g.at.x == W}

move :: proc(g: ^Game, d: [2]int) -> Event {
	if g.over {return .None}
	if in_car(g) {
		if d.y != 0 {
			y := g.car + d.y
			if y < SURFACE || y >= H || y >= g.drowned {return .Blocked}
			g.car = y
			g.at.y = y
			g.steps += 1
			return .Lift
		}
		if g.car == TOPSOIL {return .Blocked}
	}
	p := g.at + d
	if p.x < 0 || p.x > W || p.y >= H {return .Blocked}
	if p.x == W {
		if p.y >= g.drowned {return .Blocked}
		g.car = p.y // it comes when called
		g.at = p
		g.steps += 1
		return .Lift
	}
	if g.at.y == SURFACE {
		if p.y != SURFACE || p.x < BANK {return .Blocked}
		g.at = p
		g.steps += 1
		if p.x == BANK && g.gold > 0 {
			g.paid = g.gold * g.price
			g.money += g.paid
			g.gold = 0
			if g.money >= GOAL {g.over, g.won = true, true; return .Won}
			return .Banked
		}
		return .Walk
	}
	if p.y <= TOPSOIL {return .Blocked}
	c := &g.cell[p.y][p.x]
	switch c^ {
	case .Rock, .Water:
		return .Blocked
	case .Open:
		g.at = p
		g.steps += 1
		return .Walk
	case .Earth:
		c^ = .Open
		g.at = p
		g.steps += 1
		g.money -= DIG
		if g.money <= 0 {g.over = true; return .Broke}
		return .Dig
	case .Prospect:
		g.steps += 1
		g.left -= 1
		set_price(g)
		switch rnd(g, 5) {
		case 0:
			c^ = .Open
			g.found = 1 + rnd(g, 3)
			g.gold += g.found
			g.total += g.found
			return .Gold
		case 1:
			flood(g, p)
			return .Spring
		case 2:
			c^ = .Earth
			for y in max(p.y - 1, 0) ..= min(p.y + 1, H - 1) {
				for x in max(p.x - 4, 0) ..= min(p.x + 4, W - 1) {
					if g.cell[y][x] == .Open && g.at != {x, y} {g.cell[y][x] = .Earth}
				}
			}
			if g.gold > 0 && rnd(g, 5) == 0 {g.gold = 0; return .Lost_Gold}
			return .Cave_In
		case 3:
			c^ = .Open
			return .Sandstone
		case 4:
			c^ = .Rock
			return .Rock
		}
	}
	return .None
}

// Water runs sideways and down through whatever is open, the shaft too, but never up.
flood :: proc(g: ^Game, p: [2]int) {
	todo: [dynamic; W * H + 8][2]int
	g.cell[p.y][p.x] = .Water
	append(&todo, p)
	for len(todo) > 0 {
		q := pop(&todo)
		for d in ([3][2]int{{-1, 0}, {1, 0}, {0, 1}}) {
			n := q + d
			if n.x == W && q.x == W - 1 && n.y < g.drowned {
				old := g.drowned
				g.drowned = n.y
				g.car = min(g.car, n.y - 1) // it is hauled up out of the wet
				for y in n.y ..< old {if g.cell[y][W - 1] == .Open {g.cell[y][W - 1] = .Water; append(&todo, [2]int{W - 1, y})}}
			}
			if n.x < 0 || n.x >= W || n.y >= H || g.cell[n.y][n.x] != .Open {continue}
			g.cell[n.y][n.x] = .Water
			append(&todo, n)
		}
	}
}

// Whether there is no way left to the dry part of the shaft, digging or not.
trapped :: proc(g: ^Game) -> bool {
	if g.at.y == SURFACE {return false}
	if in_car(g) {return false}
	seen: [H][W]bool
	todo: [dynamic; W * H][2]int
	append(&todo, g.at)
	seen[g.at.y][g.at.x] = true
	for len(todo) > 0 {
		q := pop(&todo)
		if q.x == W - 1 && q.y < g.drowned {return false}
		for d in ([4][2]int{{-1, 0}, {1, 0}, {0, 1}, {0, -1}}) {
			n := q + d
			if n.x < 0 || n.x >= W || n.y < 0 || n.y >= H || seen[n.y][n.x] {continue}
			if c := g.cell[n.y][n.x]; c == .Water || c == .Rock {continue}
			seen[n.y][n.x] = true
			append(&todo, n)
		}
	}
	return true
}

quit :: proc(g: ^Game) {g.over = true}
