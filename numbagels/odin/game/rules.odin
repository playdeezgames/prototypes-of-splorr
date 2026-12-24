// Numbagels: a new take on "Numbagels" by Peter Krisch (SoftSide, June 1980; written December 1978).
//
// The computer picks a number with no two digits alike and never a 0 in front. After each guess it says how many
// digits are in their place (C) and how many belong elsewhere (R). As the listing has it: five digits, 24 turns,
// and a number not found counts as 24 turns in the average.
// Readings and changes: a repeated digit, which cost a turn, and a 0 in front, which gave the game up (as did any
// letter pressed there), are refused; giving up is an order of its own. Added: numbers of three and four digits,
// and the game turned round, with the computer guessing yours.
//
// Pure rules: no platform imports.
package numbagels

MOST :: 5
MAX_TURNS :: 24

Size :: enum {
	Three,
	Four,
	Five,
}

DIGITS := [Size]int{.Three = 3, .Four = 4, .Five = 5}
TURNS := [Size]int{.Three = 12, .Four = 16, .Five = 24}

Code :: [MOST]int

Clue :: struct {
	right, elsewhere: int,
}

End :: enum {
	Going,
	Found,
	Out_Of_Turns,
	Given_Up,
	Muddled, // the computer guessing: no number fits all the answers
}

Turn :: struct {
	code: Code,
	clue: Clue,
}

Game :: struct {
	size:     Size,
	reversed: bool, // the computer guesses, the player answers
	secret:   Code,
	turns:    [dynamic; MAX_TURNS]Turn,
	next:     Code, // the computer's guess, reversed
	end:      End,
	rng:      u64,
}

rand :: proc(g: ^Game) -> u64 {
	g.rng += 0x9E3779B97F4A7C15
	z := g.rng
	z = (z ~ (z >> 30)) * 0xBF58476D1CE4E5B9
	z = (z ~ (z >> 27)) * 0x94D049BB133111EB
	return z ~ (z >> 31)
}

start :: proc(g: ^Game, size: Size, reversed: bool, seed: u64) {
	g^ = {size = size, reversed = reversed, rng = seed}
	if reversed {
		think(g)
	} else {g.secret = pick(g)}
}

lawful :: proc(size: Size, c: Code) -> bool {
	n := DIGITS[size]
	if c[0] == 0 {return false}
	for i in 0 ..< n {
		if c[i] < 0 || c[i] > 9 {return false}
		for j in 0 ..< i {if c[i] == c[j] {return false}}
	}
	return true
}

pick :: proc(g: ^Game) -> (c: Code) {
	for {
		for i in 0 ..< DIGITS[g.size] {c[i] = int(rand(g) % 10)}
		if lawful(g.size, c) {return}
	}
}

compare :: proc(size: Size, secret, guess: Code) -> (c: Clue) {
	n := DIGITS[size]
	for i in 0 ..< n {
		for j in 0 ..< n {
			if secret[i] == guess[j] {
				if i == j {c.right += 1} else {c.elsewhere += 1}
			}
		}
	}
	return
}

guess :: proc(g: ^Game, c: Code) -> bool {
	if g.end != .Going || g.reversed || !lawful(g.size, c) {return false}
	clue := compare(g.size, g.secret, c)
	append(&g.turns, Turn{c, clue})
	if clue.right == DIGITS[g.size] {g.end = .Found} else if len(g.turns) == TURNS[g.size] {g.end = .Out_Of_Turns}
	return true
}

give_up :: proc(g: ^Game) {if g.end == .Going {g.end = .Given_Up}}

fits :: proc(g: ^Game, c: Code) -> bool {
	for t in g.turns {if compare(g.size, c, t.code) != t.clue {return false}}
	return true
}

// Walks every number, in order. first: the k-th of those that still fit.
walk :: proc(g: ^Game, k: int) -> (count: int, first: Code) {
	n := DIGITS[g.size]
	low := 1
	for _ in 1 ..< n {low *= 10}
	for v in low ..< low * 10 {
		c: Code
		r := v
		for i := n - 1; i >= 0; i -= 1 {
			c[i] = r % 10
			r /= 10
		}
		if !lawful(g.size, c) || !fits(g, c) {continue}
		if count == k {first = c}
		count += 1
	}
	return
}

left :: proc(g: ^Game) -> int {
	n, _ := walk(g, -1)
	return n
}

// The computer's guess: any number that agrees with all it has been told.
think :: proc(g: ^Game) {
	n := left(g)
	if n == 0 {
		g.end = .Muddled
		return
	}
	_, g.next = walk(g, int(rand(g) % u64(n)))
}

// Can the clue be true at all? (All but one in place leaves nowhere for the last to go.)
possible :: proc(size: Size, c: Clue) -> bool {
	n := DIGITS[size]
	return c.right >= 0 && c.elsewhere >= 0 && c.right + c.elsewhere <= n && !(c.right == n - 1 && c.elsewhere == 1)
}

answer :: proc(g: ^Game, c: Clue) -> bool {
	if g.end != .Going || !g.reversed || !possible(g.size, c) {return false}
	append(&g.turns, Turn{g.next, c})
	if c.right == DIGITS[g.size] {
		g.end = .Found
	} else if len(g.turns) == TURNS[g.size] {
		g.end = .Out_Of_Turns
	} else {think(g)}
	return true
}

// What the game adds to the average.
counts :: proc(g: ^Game) -> int {return g.end == .Found ? len(g.turns) : TURNS[g.size]}
