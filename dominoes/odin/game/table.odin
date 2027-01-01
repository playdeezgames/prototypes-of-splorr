package dominoes

// Where the bones lie on a table 512 pixels wide. The chain grows left and right from the middle; at the rim it
// turns, up on the left and down on the right, and runs back.

Q :: 16 // half a bone
MID :: 168
RIM :: 12
WIDE :: 512

Laid :: struct {
	x, y:  int,
	a, b:  int, // the left or upper half, and the other
	lying: bool,
	side:  int, // the end it belongs to, or -1 for the first bone; each side in order, its open bone last
}

layout :: proc(g: ^Game, out: ^[28]Laid) -> (n: int) {
	if !g.set {return}
	cx := WIDE / 2
	twin := g.first[0] == g.first[1]
	out[0] = {twin ? cx - Q / 2 : cx - Q, twin ? MID - Q : MID - Q / 2, g.first[0], g.first[1], !twin, -1}
	n = 1
	for s in 0 ..< 2 {
		dir := s == 0 ? -1 : 1
		dx := dir
		x, y := cx + dir * (twin ? Q / 2 : Q), MID
		vx, vy: int
		turning := false
		for t in g.chain[s][:g.length[s]] {
			two := t[0] == t[1]
			l := two ? Q : 2 * Q // along the chain; doubles lie across it
			if !turning {
				room := dx > 0 ? WIDE - RIM - x : x - RIM
				if room >= (two ? 2 * Q : 4 * Q) {
					left := dx > 0 ? x : x - l
					out[n] = two ? {left, y - Q, t[0], t[1], false, s} : {left, y - Q / 2, dx > 0 ? t[0] : t[1], dx > 0 ? t[1] : t[0], true, s}
					n += 1
					x += dx * l
					continue
				}
				turning = true
				vx, vy = x + dx * Q / 2, y - dir * Q / 2
			}
			top := dir > 0 ? vy : vy - l
			out[n] = two ? {vx - Q, top, t[0], t[1], true, s} : {vx - Q / 2, top, dir > 0 ? t[0] : t[1], dir > 0 ? t[1] : t[0], false, s}
			n += 1
			vy += dir * l
			if (vy - y) * dir >= 40 {
				y = vy - dir * Q / 2
				dx = -dx
				x = vx + dx * (two ? Q : Q / 2)
				turning = false
			}
		}
	}
	return
}
