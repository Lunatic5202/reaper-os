// Small moving parts for the page, in the spirit of the component libraries
// (Magic UI's terminal, hyper text and scroll progress, the scroll reveals of
// Aceternity and Motion), redrawn for a pixel graveyard: everything moves in
// whole steps, nothing glows, and all of it is off for people who asked for
// less motion. The page reads the same without any of this.
(() => {
  const reduced = matchMedia("(prefers-reduced-motion: reduce)").matches;
  document.documentElement.classList.add("bits");
  if (reduced) document.documentElement.classList.add("still");

  // ---- the wick: how far down the page you are, burned in 8 px steps ----
  const wick = document.createElement("div");
  wick.id = "wick";
  wick.setAttribute("aria-hidden", "true");
  wick.innerHTML = "<i></i>";
  document.body.appendChild(wick);
  const burn = wick.firstChild;
  let pending = false;
  function measure() {
    pending = false;
    const max = document.documentElement.scrollHeight - innerHeight;
    const p = max > 0 ? Math.min(1, Math.max(0, scrollY / max)) : 0;
    burn.style.width = Math.round((innerWidth * p) / 8) * 8 + "px";
  }
  addEventListener("scroll", () => { if (!pending) { pending = true; requestAnimationFrame(measure); } }, { passive: true });
  addEventListener("resize", measure);
  measure();

  // ---- things that wait until you reach them ----
  const once = new IntersectionObserver((list) => {
    for (const e of list) {
      if (!e.isIntersecting) continue;
      once.unobserve(e.target);
      e.target.classList.add("shown");
      if (e.target.dataset.hyper !== undefined) hyper(e.target);
      if (e.target.classList.contains("term")) type(e.target);
    }
  }, { rootMargin: "0px 0px -12% 0px" });

  document.querySelectorAll(".stats > div").forEach((el, i) => el.style.setProperty("--i", i));
  document.querySelectorAll(".panel, .panel figure, .stats > div, .two > div, .term").forEach((el) => {
    if (reduced) return;
    el.classList.add("rise");
    once.observe(el);
  });

  // ---- hyper text: a word settles out of dither, a letter at a time ----
  const SHADES = "░▒▓";
  function hyper(el) {
    el.style.visibility = "";
    const word = el.dataset.word || el.textContent;
    el.dataset.word = word;
    if (reduced) { el.textContent = word; return; }
    let n = 0;
    const steps = word.length * 3 + 2;
    const t = setInterval(() => {
      n++;
      let out = "";
      for (let i = 0; i < word.length; i++) {
        const left = n - i * 3;
        out += word[i] === " " || left >= 3 ? word[i] : left <= 0 ? SHADES[0] : SHADES[left];
      }
      el.textContent = out;
      if (n >= steps) { clearInterval(t); el.textContent = word; }
    }, 45);
  }
  document.querySelectorAll("[data-hyper]").forEach((el) => {
    if (reduced) return;
    const sr = document.createElement("span");
    sr.className = "sr";
    sr.textContent = el.textContent;
    const eye = document.createElement("span");
    eye.setAttribute("aria-hidden", "true");
    eye.textContent = el.textContent;
    el.textContent = "";
    el.append(sr, eye);
    eye.dataset.hyper = "";
    eye.style.visibility = "hidden";
    once.observe(eye);
  });

  // ---- the terminal: the rice install, typed out once you get there ----
  function type(term) {
    const lines = [...term.querySelectorAll("pre:not(.sr) [data-line]")];
    if (reduced) { lines.forEach((l) => l.classList.add("on", "done")); return; }
    // Each line keeps its full text in place, with the untyped part invisible,
    // so nothing below it moves while it types.
    for (const l of lines) {
      l.dataset.full = l.textContent;
      const typed = document.createElement("b"), rest = document.createElement("i");
      rest.textContent = l.dataset.full;
      l.textContent = "";
      l.append(typed, rest);
    }
    let li = 0, ci = 0;
    const step = () => {
      const l = lines[li];
      if (!l) { term.classList.add("idle"); return; }
      l.classList.add("on");
      const full = l.dataset.full;
      const isCmd = l.dataset.line === "cmd";
      // Commands are typed; what they print arrives a line at once.
      ci = isCmd ? ci + 1 : full.length;
      l.firstChild.textContent = full.slice(0, ci);
      l.lastChild.textContent = full.slice(ci);
      if (ci >= full.length) {
        l.classList.add("done");
        li++; ci = 0;
        setTimeout(step, isCmd ? 420 : 260);
      } else setTimeout(step, 24 + (full[ci] === " " ? 40 : 0));
    };
    setTimeout(step, 300);
  }
  document.querySelectorAll(".term").forEach((t) => {
    // Screen readers get the whole thing at once; the typing is for eyes only.
    const pre = t.querySelector("pre");
    const copy = document.createElement("pre");
    copy.className = "sr";
    copy.textContent = pre.textContent;
    pre.setAttribute("aria-hidden", "true");
    t.appendChild(copy);
    once.observe(t);
  });

  // ---- copy buttons ----
  document.querySelectorAll("[data-copy]").forEach((b) => {
    b.addEventListener("click", async () => {
      const src = document.querySelector(b.dataset.copy);
      const text = [...src.querySelectorAll('[data-line="cmd"]')].map((l) => l.dataset.full || l.textContent).join("\n");
      try { await navigator.clipboard.writeText(text); b.textContent = "Copied"; }
      catch (_) { b.textContent = "Select and copy"; }
      setTimeout(() => { b.textContent = "Copy"; }, 1600);
    });
  });
})();
