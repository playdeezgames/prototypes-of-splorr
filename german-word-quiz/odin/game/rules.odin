package germanquiz

// German Word Quiz. After "German Word Quiz" by Computer Graphics (SoftSide, June 1979), a rewrite
// of a quiz program. From the listing: one subject (English and German, 126 pairs) and five ways
// to take the test:
//   1. Drill: each pair is shown; then you type the English for the German and the German for the
//      English, and a wrong answer must be done again (lines 3000 to 3090).
//   2. Multiple choice: four answers to pick from, a chosen number of questions, asking for the
//      German, the English or either at random (lines 4000 to 4960).
//   3. True or false: "X, ENGLISH IS Y", true half the time (lines 5000 to 5730).
//   4. Matching: ten English words beside their German shuffled; pair them by number (6000-6420).
//   5. Fill in the blank: type the missing word; a wrong one shows the answer, which you then
//      type (lines 7000 to 7400).
// A word is not asked twice in one test (the C() marks). At the end the rights and wrongs, then
// redo the quiz or pick another.
// New here: points, with a bonus for a streak; a best score per test; words you miss come back
// more often; the words you have typed right each way are counted; umlauts may be typed as AE, OE
// and UE (and a plain vowel is let by with a reminder).
// Pure rules: no platform imports.

import "core:strings"

Mode :: enum {
	Drill,
	Choice,
	True_False,
	Matching,
	Fill,
}

Ask :: enum {
	For_German, // shows English
	For_English, // shows German
	Mixed,
}

MATCH :: 10

Question :: struct {
	word:      int,
	for_german: bool, // the answer is the German
	options:   [4]int, // multiple choice: word indexes, one of them `word`
	answer:    int, // the option that is right
	shown:     int, // true or false: the word whose other half is shown
	truth:     bool,
}

Quiz :: struct {
	mode:      Mode,
	ask:       Ask,
	count:     int,
	q:         [N_WORDS]Question,
	at:        int,
	drill_half: int, // drill: 0 asks the English, 1 the German
	retry:     bool, // drill and fill: a miss must be typed right before going on
	right, wrong: int,
	streak, best_streak: int,
	points:    int,
	// matching
	left:      [MATCH]int, // words
	right_col: [MATCH]int, // a shuffle of the same words
	matched:   [MATCH]bool, // left rows used
	right_used_mask: u32, // right rows used
	tries:     int,
	done:      bool,
}

Progress :: struct {
	trouble:  [N_WORDS]u8, // misses not yet made good; picked more often
	typed:    [N_WORDS][2]bool, // typed right: [0] the German, [1] the English
}

rng: u64 = 1

seed_random :: proc(seed: u64) {
	rng = seed | 1
	for _ in 0 ..< 4 {next_random()}
}

next_random :: proc() -> f32 {
	x := rng
	x ~= x << 13
	x ~= x >> 7
	x ~= x << 17
	rng = x
	return f32(x >> 40) / f32(1 << 24)
}

rand_int :: proc(n: int) -> int {
	return min(n - 1, int(next_random() * f32(n)))
}

// Picks n different words, the troublesome ones more likely.
pick :: proc(p: ^Progress, n: int, out: []int) {
	used: [N_WORDS]bool
	for i in 0 ..< n {
		total := 0
		for w in 0 ..< N_WORDS {if !used[w] {total += 1 + 3 * int(min(p.trouble[w], 3))}}
		r := rand_int(total)
		for w in 0 ..< N_WORDS {
			if used[w] {continue}
			r -= 1 + 3 * int(min(p.trouble[w], 3))
			if r < 0 {
				used[w] = true
				out[i] = w
				break
			}
		}
	}
}

ask_german :: proc(a: Ask) -> bool {
	switch a {
	case .For_German:
		return true
	case .For_English:
		return false
	case .Mixed:
		return rand_int(2) == 0
	}
	return true
}

other_word :: proc(w: int) -> int {
	for {
		o := rand_int(N_WORDS)
		if o != w {return o}
	}
}

start :: proc(z: ^Quiz, p: ^Progress, mode: Mode, ask: Ask, count: int) {
	z^ = {}
	z.mode = mode
	z.ask = ask
	z.count = clamp(count, 1, N_WORDS)
	if mode == .Matching {z.count = MATCH}
	words: [N_WORDS]int
	if mode == .Drill && z.count == N_WORDS {
		// the listing's drill: every pair, in order
		for i in 0 ..< N_WORDS {words[i] = i}
	} else {
		pick(p, z.count, words[:z.count])
	}
	if mode == .Drill {
		// shown in the list's (alphabetical) order, as the listing does
		for i in 1 ..< z.count {
			for j := i; j > 0 && words[j - 1] > words[j]; j -= 1 {words[j - 1], words[j] = words[j], words[j - 1]}
		}
	}
	for i in 0 ..< z.count {
		q := &z.q[i]
		q.word = words[i]
		q.for_german = ask_german(ask)
		switch mode {
		case .Drill, .Fill:
		case .Choice:
			// line 4100: three other words, none twice
			q.options[0] = q.word
			for k in 1 ..< 4 {
				for {
					o := other_word(q.word)
					dup := false
					for m in 0 ..< k {if q.options[m] == o {dup = true}}
					if !dup {q.options[k] = o; break}
				}
			}
			r := rand_int(4)
			q.options[0], q.options[r] = q.options[r], q.options[0]
			q.answer = r
		case .True_False:
			q.truth = rand_int(2) == 0
			q.shown = q.truth ? q.word : other_word(q.word)
		case .Matching:
		}
	}
	if mode == .Matching {
		for i in 0 ..< MATCH {
			z.left[i] = words[i]
			z.right_col[i] = words[i]
		}
		for i := MATCH - 1; i > 0; i -= 1 {
			j := rand_int(i + 1)
			z.right_col[i], z.right_col[j] = z.right_col[j], z.right_col[i]
		}
	}
}

current :: proc(z: ^Quiz) -> ^Question {
	return &z.q[min(z.at, z.count - 1)]
}

// The words a question shows and wants, as the drill and fill-in modes ask them.
prompt_word :: proc(z: ^Quiz) -> (shown, wanted: string, wants_german: bool) {
	q := current(z)
	wants_german = q.for_german
	if z.mode == .Drill {wants_german = z.drill_half == 1}
	w := WORDS[q.word]
	if wants_german {return w.en, w.de, true}
	return w.de, w.en, false
}

BASE := [Mode]int {
	.Drill      = 5,
	.Choice     = 10,
	.True_False = 5,
	.Matching   = 10,
	.Fill       = 20,
}

score_right :: proc(z: ^Quiz) -> int {
	z.right += 1
	z.streak += 1
	z.best_streak = max(z.best_streak, z.streak)
	got := BASE[z.mode] + 2 * min(z.streak - 1, 10)
	z.points += got
	return got
}

score_wrong :: proc(z: ^Quiz) {
	z.wrong += 1
	z.streak = 0
}

advance :: proc(z: ^Quiz) {
	z.retry = false
	if z.mode == .Drill && z.drill_half == 0 {
		z.drill_half = 1
		return
	}
	z.drill_half = 0
	z.at += 1
	if z.at >= z.count {z.done = true}
}

// ---- typed answers ----

Verdict :: enum {
	Wrong,
	Right,
	Right_But_Umlaut, // typed A for Ä and so on
}

// Capitals, single spaces, umlauts as AE OE UE and the sharp s as SS.
fold :: proc(s: string, bare_vowels := false, allocator := context.temp_allocator) -> string {
	b := strings.builder_make(allocator)
	space := false
	for r in strings.to_upper(strings.trim_space(s), context.temp_allocator) {
		switch r {
		case ' ', '\t':
			space = true
			continue
		}
		if space && strings.builder_len(b) > 0 {strings.write_byte(&b, ' ')}
		space = false
		switch r {
		case 'Ä', 'ä':
			strings.write_string(&b, bare_vowels ? "A" : "AE")
		case 'Ö', 'ö':
			strings.write_string(&b, bare_vowels ? "O" : "OE")
		case 'Ü', 'ü':
			strings.write_string(&b, bare_vowels ? "U" : "UE")
		case 'ß', 'ẞ':
			strings.write_string(&b, "SS")
		case:
			strings.write_rune(&b, r)
		}
	}
	return strings.to_string(b)
}

check :: proc(typed, wanted: string) -> Verdict {
	t := fold(typed)
	if len(t) == 0 {return .Wrong}
	if t == fold(wanted) {return .Right}
	// GAME (MEAT) and the like: the part before the bracket is enough
	if i := strings.index_byte(wanted, '('); i > 0 && t == fold(wanted[:i]) {return .Right}
	if fold(typed, true) == fold(wanted, true) {return .Right_But_Umlaut}
	return .Wrong
}

// A typed answer to the drill or fill-in question in hand. Returns the points won (0 on a miss or
// on a retry). After a miss the same question stays until it is typed right (lines 3030, 7120).
answer_typed :: proc(z: ^Quiz, p: ^Progress, typed: string) -> (v: Verdict, got: int) {
	_, wanted, wants_german := prompt_word(z)
	v = check(typed, wanted)
	q := current(z)
	if v == .Wrong {
		if !z.retry {
			score_wrong(z)
			p.trouble[q.word] = min(p.trouble[q.word] + 1, 9)
		}
		z.retry = true
		return
	}
	if !z.retry {
		got = score_right(z)
		p.typed[q.word][wants_german ? 0 : 1] = true
		if p.trouble[q.word] > 0 {p.trouble[q.word] -= 1}
	}
	advance(z)
	return
}

answer_choice :: proc(z: ^Quiz, p: ^Progress, option: int) -> (right: bool, got: int) {
	q := current(z)
	right = option == q.answer
	if right {
		got = score_right(z)
		if p.trouble[q.word] > 0 {p.trouble[q.word] -= 1}
	} else {
		score_wrong(z)
		p.trouble[q.word] = min(p.trouble[q.word] + 1, 9)
	}
	advance(z)
	return
}

answer_true_false :: proc(z: ^Quiz, p: ^Progress, says_true: bool) -> (right: bool, got: int) {
	q := current(z)
	right = says_true == q.truth
	if right {
		got = score_right(z)
	} else {
		score_wrong(z)
		p.trouble[q.word] = min(p.trouble[q.word] + 1, 9)
	}
	advance(z)
	return
}

// Matching: left row i with right row j (both 0-based). Either way both rows are used up, as the
// listing blanks them (line 6410).
answer_match :: proc(z: ^Quiz, p: ^Progress, i, j: int) -> (right: bool, got: int) {
	if i < 0 || i >= MATCH || j < 0 || j >= MATCH || z.matched[i] || right_used(z, j) {return false, 0}
	right = z.left[i] == z.right_col[j]
	z.matched[i] = true
	z.right_used_mask |= 1 << uint(j)
	if right {
		got = score_right(z)
		if p.trouble[z.left[i]] > 0 {p.trouble[z.left[i]] -= 1}
	} else {
		score_wrong(z)
		p.trouble[z.left[i]] = min(p.trouble[z.left[i]] + 1, 9)
	}
	z.tries += 1
	if z.tries >= MATCH {z.done = true}
	return
}

right_used :: proc(z: ^Quiz, j: int) -> bool {
	return z.right_used_mask & (1 << uint(j)) != 0
}

typed_count :: proc(p: ^Progress, german: bool) -> int {
	n := 0
	for w in 0 ..< N_WORDS {if p.typed[w][german ? 0 : 1] {n += 1}}
	return n
}
