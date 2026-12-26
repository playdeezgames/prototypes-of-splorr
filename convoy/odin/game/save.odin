package convoy

// A career between voyages, as numbers in a line.

import "core:fmt"
import "core:strconv"
import "core:strings"

save :: proc(g: ^Game) -> string {
	b := strings.builder_make(context.temp_allocator)
	fmt.sbprintf(&b, "1 %d %d %d %d %d %d %d", g.length, g.voyage, g.points, int(g.rank), g.fallen ? 1 : 0, u32(g.rng >> 32), u32(g.rng))
	for n in g.need {fmt.sbprintf(&b, " %d", n)}
	t := g.total
	for n in ([?]int{t.sailed, t.sunk, t.damaged, t.back, t.subs, t.planes, t.delivered}) {fmt.sbprintf(&b, " %d", n)}
	return strings.to_string(b)
}

restore :: proc(g: ^Game, s: string) -> bool {
	v: [23]u64
	rest := s
	n := 0
	for f in strings.split_iterator(&rest, " ") {
		x, ok := strconv.parse_u64(f)
		if !ok || n == len(v) {return false}
		v[n] = x
		n += 1
	}
	if n != len(v) || v[0] != 1 || v[1] < 1 || v[1] > CAREER || v[2] >= v[1] || v[4] > 4 {return false}
	g^ = {length = int(v[1]), voyage = int(v[2]), points = int(v[3]), rank = Rank(v[4]), fallen = v[5] == 1, rng = v[6] << 32 | v[7]}
	for &x, c in g.need {x = min(int(v[8 + int(c)]), 999)}
	g.total = {sailed = int(v[16]), sunk = int(v[17]), damaged = int(v[18]), back = int(v[19]), subs = int(v[20]), planes = int(v[21]), delivered = int(v[22])}
	begin(g)
	return true
}
