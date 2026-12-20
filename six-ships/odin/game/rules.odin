package six_ships

// Six Ships (a working name). After "Battleship" by John M. Delaney (SoftSide, October 1979);
// the game's name is a trademark, so it is not used. From the listing: each side places six
// ships on a 10 by 10 grid by their top or leftmost point and H or V (lines 410 to 810): the
// cruiser (5), the battleship (4), submarines #1 and #2 (3), destroyers #1 and #2 (2); no ship
// may run off the grid or cross another. The TRS-80 places its own at random in the same order
// (lines 850 to 1060). Shots alternate one at a time, the player first (lines 160 to 190),
// whether or not they hit; a cell already fired at is fired at again (line 1130). A miss is M,
// a hit *, and a ship sunk shows its letters (lines 350 to 390, 1210 to 1260). The first to
// sink all six wins (line 1270), and the TRS-80's fleet is shown at the end (line 2390).
// The TRS-80's shots (lines 1390 to 1990): it looks down the columns for a hit not yet sunk
// that it has found fewer than 16 times; from there it walks up, then right, then down, then
// left past its hits to the first empty cell and fires there, giving up a direction (for that
// hit, for good) when the walk meets the edge, a miss or a sunk ship. With no such hit it
// fires at a random empty cell that has an empty neighbour.
// Pure rules: no platform imports.

N :: 10
SHIPS :: 6

// The listing's L numbers (lines 1320 to 1370): 1 S1, 2 S2, 3 D1, 4 D2, 5 B, 6 C.
Ship :: enum u8 {
	None,
	Sub1,
	Sub2,
	Destroyer1,
	Destroyer2,
	Battleship,
	Cruiser,
}

SIZE := [Ship]int {
	.None       = 0,
	.Sub1       = 3,
	.Sub2       = 3,
	.Destroyer1 = 2,
	.Destroyer2 = 2,
	.Battleship = 4,
	.Cruiser    = 5,
}

LETTER := [Ship]u8 {
	.None       = ' ',
	.Sub1       = 'S',
	.Sub2       = 'S',
	.Destroyer1 = 'D',
	.Destroyer2 = 'D',
	.Battleship = 'B',
	.Cruiser    = 'C',
}

NAME := [Ship]string {
	.None       = "",
	.Sub1       = "SUBMARINE #1",
	.Sub2       = "SUBMARINE #2",
	.Destroyer1 = "DESTROYER #1",
	.Destroyer2 = "DESTROYER #2",
	.Battleship = "BATTLESHIP",
	.Cruiser    = "CRUISER",
}

// The order ships are placed in (lines 410 to 640).
ORDER := [SHIPS]Ship{.Cruiser, .Battleship, .Sub1, .Sub2, .Destroyer1, .Destroyer2}

Shot :: enum u8 {
	None,
	Miss,
	Hit,
}

Board :: struct {
	ship: [N][N]Ship, // [x][y]
	shot: [N][N]Shot,
	hits: [Ship]int, // H(L, K)
	sunk: [Ship]bool,
	sunk_count: int, // F(K)
}

Result :: enum {
	Again, // fired there before (C$ = "G")
	Miss,
	Hit,
	Sunk,
}

// What the TRS-80 knows of the player's board (GG$): blank, M, *, or a sunk ship's letter.
Know :: enum u8 {
	Blank,
	Miss,
	Hit,
	Sunk,
}

Game :: struct {
	board:  [2]Board, // 0 the player's, 1 the TRS-80's
	know:   [N][N]Know,
	found:  [N][N]int, // C9
	dir:    [N][N]int, // UU: the direction the walk from a hit is on
	turn:   int, // 0 the player, 1 the TRS-80
	over:   bool,
	winner: int,
	rng:    u64,
}

next_random :: proc(g: ^Game) -> f32 {
	x := g.rng
	x ~= x << 13
	x ~= x >> 7
	x ~= x << 17
	g.rng = x
	return f32(x >> 40) / f32(1 << 24)
}

rand_int :: proc(g: ^Game, n: int) -> int {
	return min(n - 1, int(next_random(g) * f32(n)))
}

init :: proc(g: ^Game, seed: u64) {
	g^ = {}
	g.rng = seed | 1
	for _ in 0 ..< 4 {next_random(g)}
	random_fleet(g, 1)
}

// Lines 660 to 810: whether the ship fits from (x, y) going right (horiz) or down.
fits :: proc(b: ^Board, s: Ship, x, y: int, horiz: bool) -> bool {
	for i in 0 ..< SIZE[s] {
		cx := horiz ? x + i : x
		cy := horiz ? y : y + i
		if cx < 0 || cx >= N || cy < 0 || cy >= N {return false}
		if b.ship[cx][cy] != .None {return false}
	}
	return true
}

place :: proc(g: ^Game, side: int, s: Ship, x, y: int, horiz: bool) -> bool {
	b := &g.board[side]
	if !fits(b, s, x, y, horiz) {return false}
	for i in 0 ..< SIZE[s] {
		if horiz {b.ship[x + i][y] = s} else {b.ship[x][y + i] = s}
	}
	return true
}

clear_fleet :: proc(g: ^Game, side: int) {
	g.board[side].ship = {}
}

// Lines 850 to 1060 (also offered to the player, which the listing did not).
random_fleet :: proc(g: ^Game, side: int) {
	clear_fleet(g, side)
	for s in ORDER {
		for {
			x := rand_int(g, N)
			y := rand_int(g, N)
			horiz := rand_int(g, 2) == 0
			if place(g, side, s, x, y, horiz) {break}
		}
	}
}

placed :: proc(g: ^Game, side: int, s: Ship) -> bool {
	b := &g.board[side]
	for x in 0 ..< N {for y in 0 ..< N {if b.ship[x][y] == s {return true}}}
	return false
}

// Fires at the given side's board (lines 350 to 390, 1150 to 1270).
fire :: proc(g: ^Game, side, x, y: int) -> (r: Result, s: Ship) {
	b := &g.board[side]
	if b.shot[x][y] != .None {return .Again, .None}
	s = b.ship[x][y]
	if s == .None {
		b.shot[x][y] = .Miss
		if side == 0 {g.know[x][y] = .Miss}
		return .Miss, .None
	}
	b.shot[x][y] = .Hit
	if side == 0 {g.know[x][y] = .Hit}
	b.hits[s] += 1
	if b.hits[s] < SIZE[s] {return .Hit, s}
	b.sunk[s] = true
	b.sunk_count += 1
	if side == 0 {
		for cx in 0 ..< N {for cy in 0 ..< N {if b.ship[cx][cy] == s {g.know[cx][cy] = .Sunk}}}
	}
	if b.sunk_count == SHIPS {
		g.over = true
		g.winner = 1 - side
	}
	return .Sunk, s
}

// A turn: the side to move fires at the other. Again leaves the turn where it is.
shoot :: proc(g: ^Game, x, y: int) -> (r: Result, s: Ship) {
	if g.over {return .Again, .None}
	r, s = fire(g, 1 - g.turn, x, y)
	if r != .Again && !g.over {g.turn = 1 - g.turn}
	return
}

blank :: proc(g: ^Game, x, y: int) -> bool {
	return x >= 0 && x < N && y >= 0 && y < N && g.know[x][y] == .Blank
}

DX := [4]int{0, 1, 0, -1} // up, right, down, left (UU 0 to 3)
DY := [4]int{-1, 0, 1, 0}

// The TRS-80's next shot (lines 1390 to 1990).
computer_target :: proc(g: ^Game) -> (x, y: int) {
	for x1 in 0 ..< N {
		for y1 in 0 ..< N {
			if g.know[x1][y1] != .Hit {continue}
			g.found[x1][y1] += 1
			if g.found[x1][y1] > 15 {continue}
			for g.dir[x1][y1] < 4 {
				d := g.dir[x1][y1]
				x2, y2 := x1, y1
				for {
					x2 += DX[d]
					y2 += DY[d]
					if x2 < 0 || x2 >= N || y2 < 0 || y2 >= N {break}
					if g.know[x2][y2] == .Hit {continue}
					if g.know[x2][y2] == .Blank {return x2, y2}
					break
				}
				g.dir[x1][y1] += 1
			}
		}
	}
	// Lines 1410 to 1480: a random cell with an empty neighbour, not fired at before.
	for _ in 0 ..< 5000 {
		rx := rand_int(g, N)
		ry := rand_int(g, N)
		if !blank(g, rx, ry) {continue}
		if blank(g, rx, ry - 1) || blank(g, rx + 1, ry) || blank(g, rx, ry + 1) || blank(g, rx - 1, ry) {
			return rx, ry
		}
	}
	// (a lone empty cell can be all that is left; the listing would search for ever)
	for rx in 0 ..< N {for ry in 0 ..< N {if blank(g, rx, ry) {return rx, ry}}}
	return 0, 0
}
