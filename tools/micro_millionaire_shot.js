// Run in Micro Millionaire's page by rt_shot.mjs: runs a careful house for some months from what it keeps, and stops
// at the desk with its programs. See save() in micro-millionaire/odin/game/rules.odin for the numbers.
(async () => {
  const press = async (key, n = 1) => {
    for (let i = 0; i < n; i++) {
      dispatchEvent(new KeyboardEvent("keydown", { key }));
      dispatchEvent(new KeyboardEvent("keyup", { key }));
    }
    await new Promise((r) => setTimeout(r, 4));
  };
  const state = () => {
    const v = localStorage.getItem(Object.keys(localStorage).find((k) => k.endsWith("house"))).trim().split(" ").map(Number);
    const offers = [], list = [];
    for (let i = 0; i < v[18]; i++) offers.push({ rating: v[28 + i * 8 + 4] });
    for (let i = 0; i < v[19]; i++) {
      const p = v.slice(28 + v[18] * 8 + i * 22);
      list.push({ clean: p[9], stock: p[10], due: p[11], coming: p[12], ads: p.slice(18, 22) });
    }
    return { month: v[2], cash: v[3], week: v[4], minutes: v[5], takers: v[7], offers, list };
  };
  const COPIES = [10, 25, 50, 100, 250, 500, 1000, 2500, 5000];
  let amount = 0;
  await press("2");
  await press("Enter");
  for (;;) {
    let s = state();
    await press("3");
    await press("ArrowUp", 5);
    const week = s.cash > 15000 ? 60 : s.cash > 8000 ? 40 : 20;
    await press(week > s.week ? "ArrowRight" : "ArrowLeft", Math.abs(week - s.week) / 20);
    if (s.list.reduce((a, p) => a + p.coming, 0) > s.takers * 2000 + s.minutes / 3 && s.cash > 5000) {
      await press("ArrowDown");
      await press("ArrowRight");
    }
    await press("2");
    for (let i = 0; i < s.offers.length && state().list.length < 6; i++) {
      await press("ArrowUp", 3);
      await press("ArrowDown", i);
      await press("l", 2);
      if (state().offers[i].rating < 72) continue;
      await press("p");
      await press("Enter");
      await press("2");
    }
    await press("1");
    for (let i = 0; i < state().list.length; i++) {
      await press("ArrowUp", 8);
      await press("ArrowDown", i);
      while (state().list[i].clean < 720 && state().minutes > 840) await press("t").then(() => press("q"));
      const p = state().list[i], need = (p.due + p.coming / 2 - p.stock) * 1.1;
      if (need <= 0) continue;
      const w = COPIES.findIndex((c) => c >= need);
      await press("c");
      await press(w > amount ? "ArrowRight" : "ArrowLeft", Math.abs(w - amount));
      amount = w;
      await press("b");
    }
    s = state();
    if (s.month >= 13 && s.list.length > 4 || s.month > 30) return;
    const each = Math.max(0, (s.cash - 900 - s.takers * 1120) * 0.55) / Math.max(1, s.list.length);
    for (let i = 0; i < s.list.length; i++) {
      await press("ArrowUp", 8);
      await press("ArrowDown", i);
      let left = each;
      for (const [m, most] of [[2, 5000], [1, 10000], [0, 20000]]) {
        await press("p");
        await press("a", m + 1);
        const want = Math.min(left, most / s.list.length);
        for (let z = 0; z < 20; z++) {
          const a = state().list[i].ads[m];
          if (a + (a < 500 ? 100 : a < 1000 ? 250 : a < 3000 ? 500 : 1000) <= want) await press("ArrowRight");
          else if (a > want) await press("ArrowLeft");
          else break;
        }
        left -= state().list[i].ads[m];
      }
    }
    await press("Enter", 2);
  }
})()
