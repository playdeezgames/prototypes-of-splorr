package towers_of_hanoi

// Towers of Hanoi. After "Towers of Hanoi" by Chet Kaczneski (SoftSide, December 1979); the puzzle
// is Edouard Lucas's (1883). From the listing: one to seven disks on the left needle, to go to the
// right one; name a disk, then a needle; its three refusals (lines 1090 to 1110); moves counted.
// New here: the fewest moves, undo, and a solver that can carry on from any position.
// Pure rules: no platform imports.

MAX :: 7
NEEDLES :: 3

Refusal :: enum {
	None,
	Below, // "THAT DISK IS BELOW ANOTHER!"
	Larger, // "CAN'T PLACE A LARGER DISK ON A SMALLER ONE"
	Illegal, // ". . . ILLEGAL ENTRY . . ."
}

Move :: struct {
	disk, from, to: int,
}

Puzzle :: struct {
	disks:   int,
	at:      [MAX + 1]int, // the needle (0 to 2) each disk is on; 1 is the smallest
	moves:   int,
	history: [dynamic; 512]Move,
	helped:  bool,
}

start :: proc(p: ^Puzzle, disks: int) {
	p^ = {disks = clamp(disks, 1, MAX)}
}

fewest :: proc(disks: int) -> int {return 1 << uint(disks) - 1}

// The top disk of a needle, or 0.
top :: proc(p: ^Puzzle, needle: int) -> int {
	for d in 1 ..= p.disks {if p.at[d] == needle {return d}}
	return 0
}

can_lift :: proc(p: ^Puzzle, disk: int) -> Refusal {
	if disk < 1 || disk > p.disks {return .Illegal}
	return top(p, p.at[disk]) == disk ? .None : .Below
}

can_place :: proc(p: ^Puzzle, disk, needle: int) -> Refusal {
	if r := can_lift(p, disk); r != .None {return r}
	if needle < 0 || needle >= NEEDLES || needle == p.at[disk] {return .Illegal}
	t := top(p, needle)
	return t != 0 && t < disk ? .Larger : .None
}

move :: proc(p: ^Puzzle, disk, needle: int) -> Refusal {
	if r := can_place(p, disk, needle); r != .None {return r}
	if len(p.history) == cap(p.history) {ordered_remove(&p.history, 0)}
	append(&p.history, Move{disk, p.at[disk], needle})
	p.at[disk] = needle
	p.moves += 1
	return .None
}

// Takes back the last move, and its count.
undo :: proc(p: ^Puzzle) -> bool {
	if len(p.history) == 0 {return false}
	m := pop(&p.history)
	p.at[m.disk] = m.from
	p.moves -= 1
	return true
}

solved :: proc(p: ^Puzzle) -> bool {
	for d in 1 ..= p.disks {if p.at[d] != NEEDLES - 1 {return false}}
	return true
}

// The next move of the shortest way from here to the right needle.
next_move :: proc(p: ^Puzzle) -> (m: Move, ok: bool) {
	goal := NEEDLES - 1
	for d := p.disks; d >= 1; d -= 1 {
		if p.at[d] == goal {continue}
		m = {d, p.at[d], goal}
		ok = true
		goal = 3 - p.at[d] - goal // everything smaller must first be out of the way
	}
	return
}
