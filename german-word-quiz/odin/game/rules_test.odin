#+build !js
package germanquiz

import "core:testing"

@(test)
the_list_has_the_listings_126 :: proc(t: ^testing.T) {
	testing.expect_value(t, N_WORDS, 126)
	for i in 0 ..< N_WORDS {
		for j in i + 1 ..< N_WORDS {
			testing.expectf(t, WORDS[i].en != WORDS[j].en, "%s twice", WORDS[i].en)
			testing.expectf(t, WORDS[i].de != WORDS[j].de, "%s twice", WORDS[i].de)
		}
	}
}

@(test)
umlauts_may_be_spelled_out :: proc(t: ^testing.T) {
	testing.expect_value(t, check("säure", "SÄURE"), Verdict.Right)
	testing.expect_value(t, check("SAEURE", "SÄURE"), Verdict.Right)
	testing.expect_value(t, check("  saure ", "SÄURE"), Verdict.Right_But_Umlaut)
	testing.expect_value(t, check("SÜSSIGKEITEN", "SÜSSIGKEITEN"), Verdict.Right)
	testing.expect_value(t, check("süßigkeiten", "SÜSSIGKEITEN"), Verdict.Right)
	testing.expect_value(t, check("game", "GAME (MEAT)"), Verdict.Right)
	testing.expect_value(t, check("bill  of exchange", "BILL OF EXCHANGE"), Verdict.Right)
	testing.expect_value(t, check("SPIEL", "WILD"), Verdict.Wrong)
	testing.expect_value(t, check("", "EI"), Verdict.Wrong)
}

@(test)
no_word_twice_in_a_test :: proc(t: ^testing.T) {
	seed_random(5)
	p: Progress
	z: Quiz
	for mode in Mode {
		start(&z, &p, mode, .Mixed, 40)
		seen: [N_WORDS]bool
		for i in 0 ..< z.count {
			testing.expect(t, !seen[z.q[i].word])
			seen[z.q[i].word] = true
		}
	}
}

@(test)
multiple_choice_has_the_answer_once :: proc(t: ^testing.T) {
	seed_random(9)
	p: Progress
	z: Quiz
	start(&z, &p, .Choice, .For_German, 50)
	for i in 0 ..< z.count {
		q := z.q[i]
		testing.expect_value(t, q.options[q.answer], q.word)
		for a in 0 ..< 4 {
			for b in a + 1 ..< 4 {testing.expect(t, q.options[a] != q.options[b])}
		}
	}
}

@(test)
the_drill_asks_both_ways_and_waits_for_a_right_answer :: proc(t: ^testing.T) {
	seed_random(3)
	p: Progress
	z: Quiz
	start(&z, &p, .Drill, .Mixed, N_WORDS)
	testing.expect_value(t, z.q[0].word, 0) // ABANDONMENT, in order
	_, wanted, german := prompt_word(&z)
	testing.expect(t, !german)
	testing.expect_value(t, wanted, "ABANDONMENT")
	v, got := answer_typed(&z, &p, "ABANDON")
	testing.expect_value(t, v, Verdict.Wrong)
	testing.expect_value(t, z.at, 0)
	v, got = answer_typed(&z, &p, "abandonment")
	testing.expect_value(t, v, Verdict.Right)
	testing.expect_value(t, got, 0) // a retry scores nothing
	_, wanted, german = prompt_word(&z)
	testing.expect(t, german)
	testing.expect_value(t, wanted, "ABTRETUNG")
	_, got = answer_typed(&z, &p, "ABTRETUNG")
	testing.expect_value(t, got, BASE[.Drill])
	testing.expect_value(t, z.at, 1)
	testing.expect_value(t, z.wrong, 1)
	testing.expect(t, p.typed[0][0])
	testing.expect_value(t, p.trouble[0], 0)
}

@(test)
streaks_pay :: proc(t: ^testing.T) {
	seed_random(4)
	p: Progress
	z: Quiz
	start(&z, &p, .True_False, .Mixed, 10)
	total := 0
	for i in 0 ..< 3 {
		_, got := answer_true_false(&z, &p, z.q[i].truth)
		total += got
	}
	testing.expect_value(t, total, 5 + 7 + 9)
	answer_true_false(&z, &p, !z.q[3].truth)
	testing.expect_value(t, z.streak, 0)
	testing.expect_value(t, z.best_streak, 3)
}

@(test)
matching_uses_each_row_once :: proc(t: ^testing.T) {
	seed_random(8)
	p: Progress
	z: Quiz
	start(&z, &p, .Matching, .Mixed, 99)
	testing.expect_value(t, z.count, MATCH)
	for i in 0 ..< MATCH {
		j := 0
		for z.right_col[j] != z.left[i] {j += 1}
		right, _ := answer_match(&z, &p, i, j)
		testing.expect(t, right)
		again, _ := answer_match(&z, &p, i, j)
		testing.expect(t, !again)
	}
	testing.expect(t, z.done)
	testing.expect_value(t, z.right, MATCH)
}

@(test)
missed_words_come_back_more :: proc(t: ^testing.T) {
	seed_random(11)
	p: Progress
	for w in 0 ..< 10 {p.trouble[w] = 3}
	hits := 0
	out: [10]int
	for _ in 0 ..< 200 {
		pick(&p, 10, out[:])
		for w in out {if w < 10 {hits += 1}}
	}
	// ten of 126 words would be about 8% of picks; with weight 10 they are far more
	testing.expectf(t, hits > 200 * 10 / 4, "only %d", hits)
}
