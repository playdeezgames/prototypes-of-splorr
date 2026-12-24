// Run in Far Survey's page by rt_shot.mjs: charts a good part of space from the kept survey, goes where two or
// more raiders are, and fires at them. See save() in far-survey/odin/game/rules.odin for the numbers.
(async () => {
  const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
  const press = async (key) => {
    dispatchEvent(new KeyboardEvent("keydown", { key }));
    await sleep(30);
    dispatchEvent(new KeyboardEvent("keyup", { key }));
    await sleep(30);
  };
  const state = () => {
    const v = localStorage.getItem(Object.keys(localStorage).find((k) => k.endsWith("survey"))).trim().split(" ").map(Number);
    return { at: v[2], regions: v.slice(21, 21 + 192).map((k, i) => ({
      i, raiders: k % 10, bases: Math.floor(k / 10) % 10, planets: Math.floor(k / 1000) % 10,
      safe: Math.floor(k / 10000) % 10 < 4, seen: Math.floor(k / 200000) % 2, been: Math.floor(k / 400000) % 2 })) };
  };
  const place = (i) => [i % 8, Math.floor(i / 8) % 8, Math.floor(i / 64)];
  const far = (a, b) => Math.hypot(...place(a).map((v, k) => v - place(b)[k]));
  const jump = async (from, to) => {
    const [a, b] = [place(from), place(to)];
    await press("j");
    for (let z = a[2]; z != b[2]; z += Math.sign(b[2] - z)) await press(b[2] > z ? "x" : "z");
    for (let x = a[0]; x != b[0]; x += Math.sign(b[0] - x)) await press(b[0] > x ? "ArrowRight" : "ArrowLeft");
    for (let y = a[1]; y != b[1]; y += Math.sign(b[1] - y)) await press(b[1] > y ? "ArrowDown" : "ArrowUp");
    await press("Enter");
  };
  await press("2");
  await press("Enter");
  for (let n = 0; n < 40; n++) {
    await press("s");
    const { at, regions } = state();
    const seen = regions.filter((r) => r.seen);
    const fight = seen.filter((r) => r.raiders > 1 && r.planets && r.i != at).sort((a, b) => far(at, a.i) - far(at, b.i))[0];
    if (seen.length > 75 && fight) {
      await press("a");
      await press("a");
      await jump(at, fight.i);
      await sleep(1500);
      await press("f");
      return;
    }
    const fresh = (r) => regions.filter((q) => !q.seen && place(q.i).every((v, k) => Math.abs(v - place(r.i)[k]) < 2)).length;
    const next = seen.filter((r) => r.safe && !r.raiders && !r.been).sort((a, b) => fresh(b) - fresh(a) || far(at, a.i) - far(at, b.i))[0];
    if (!next) return;
    await jump(at, next.i);
  }
})()
