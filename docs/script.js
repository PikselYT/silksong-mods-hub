// Lista po lewej wybiera mod po prawej, miniatury wybierają zrzut. Na telefonie i bez JavaScriptu widać wszystkie mody po kolei.
document.documentElement.classList.add("js");
const pozycje = [...document.querySelectorAll(".poz")];
const mody = [...document.querySelectorAll(".mod")];

function pokaz(id) {
  if (!mody.some(m => m.id === id)) id = mody[0].id;
  mody.forEach(m => { m.classList.toggle("widoczny", m.id === id); });
  pozycje.forEach(p => p.setAttribute("aria-pressed", String(p.dataset.mod === id)));
}
pozycje.forEach((p, i) => {
  p.addEventListener("click", () => { pokaz(p.dataset.mod); history.replaceState(null, "", "#" + p.dataset.mod); });
  p.addEventListener("keydown", e => {
    const krok = { ArrowDown: 1, ArrowUp: -1 }[e.key];
    if (!krok) return;
    e.preventDefault();
    const n = pozycje[(i + krok + pozycje.length) % pozycje.length];
    n.focus(); n.click();
  });
});
document.querySelectorAll(".miniatury button").forEach(b => b.addEventListener("click", () => {
  const duzy = b.closest(".mod").querySelector(".duzy"), mini = b.querySelector("img");
  duzy.src = mini.src; duzy.alt = b.getAttribute("aria-label");
  b.closest(".mod").querySelector(".podpis").textContent = duzy.alt;
  b.parentElement.querySelectorAll("button").forEach(x => x.setAttribute("aria-pressed", String(x === b)));
}));
pokaz(location.hash.slice(1));
document.querySelectorAll("[data-jezyk]").forEach(a => a.addEventListener("click", () => {
  a.hash = location.hash;
  try { localStorage.setItem("jezyk", a.dataset.jezyk); } catch (e) {}
}));
