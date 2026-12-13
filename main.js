// BetterFlix site — tiny, no dependencies.
document.documentElement.classList.add("js");

const nav = document.getElementById("nav");
const navToggle = document.getElementById("navToggle");

navToggle?.addEventListener("click", () => {
  const open = nav.classList.toggle("is-open");
  navToggle.setAttribute("aria-expanded", String(open));
});

nav?.querySelectorAll(".nav-links a").forEach((link) => {
  link.addEventListener("click", () => {
    nav.classList.remove("is-open");
    navToggle?.setAttribute("aria-expanded", "false");
  });
});

const onScroll = () => nav?.classList.toggle("is-stuck", window.scrollY > 8);
onScroll();
window.addEventListener("scroll", onScroll, { passive: true });

// Reveal on scroll - progressive enhancement: content is visible by default.
const targets = [...document.querySelectorAll(".reveal")];
const motionOk = !matchMedia("(prefers-reduced-motion: reduce)").matches;
if (targets.length && "IntersectionObserver" in window && motionOk) {
  document.documentElement.classList.add("reveal-ready");

  // Stagger siblings so grids cascade instead of popping in all at once.
  const groups = new Map();
  for (const el of targets) {
    const list = groups.get(el.parentElement) || [];
    list.push(el);
    groups.set(el.parentElement, list);
  }
  for (const list of groups.values()) {
    list.forEach((el, i) => { el.dataset.revealDelay = String(Math.min(i, 5) * 70); });
  }

  const io = new IntersectionObserver(
    (entries) => {
      for (const entry of entries) {
        if (!entry.isIntersecting) continue;
        const el = entry.target;
        const delay = Number(el.dataset.revealDelay) || 0;
        if (delay) el.style.transitionDelay = `${delay}ms`;
        el.classList.add("in");
        // Drop the delay afterwards so it never slows later transitions.
        window.setTimeout(() => { el.style.transitionDelay = ""; }, 900 + delay);
        io.unobserve(el);
      }
    },
    { rootMargin: "0px 0px -10% 0px", threshold: 0.08 }
  );
  targets.forEach((el) => io.observe(el));
}

// 3D card tilt — the real app screenshot follows the pointer like a card.
// Left/right maps to the Y axis, up/down to X. Disabled for touch and when the
// visitor prefers reduced motion; the screenshot stays fully visible regardless.
const tiltCard = document.getElementById("tiltCard");
const tiltWrap = document.getElementById("mockWrap");
const reducedMotion = matchMedia("(prefers-reduced-motion: reduce)");
const finePointer = matchMedia("(pointer: fine)");
if (
  tiltCard &&
  tiltWrap &&
  finePointer.matches &&
  !reducedMotion.matches
) {
  const MAX = 9; // degrees
  const reset = () => {
    tiltCard.style.setProperty("--rx", "-1.2deg");
    tiltCard.style.setProperty("--ry", "-3deg");
  };
  reset();
  tiltWrap.addEventListener("pointermove", (event) => {
    const rect = tiltCard.getBoundingClientRect();
    const px = (event.clientX - rect.left) / rect.width - 0.5; // -0.5 .. 0.5
    const py = (event.clientY - rect.top) / rect.height - 0.5;
    tiltCard.style.setProperty("--ry", (px * MAX * 2).toFixed(2) + "deg");
    tiltCard.style.setProperty("--rx", (-py * MAX * 2).toFixed(2) + "deg");
  });
  tiltWrap.addEventListener("pointerleave", reset);
}

// Pinned hero scroll-through ------------------------------------------------
// While the page scrolls, the screenshot frame stays put and the tall capture
// inside it glides to its last visible row; only then does the page move on.
// The region gets exactly the height it needs, so the pin ends where the
// image ends. Active on desktop, phones and tablets without reduced motion.
const pinRegion = document.getElementById("mockRegion");
const pinSticky = document.getElementById("mockWrap");
const pinViewport = document.getElementById("shotScroll");
const pinTarget = pinViewport?.querySelector("img");
const pinFrame = pinViewport?.closest(".shot-frame");
let pinTravel = 0;
let pinSpan = 0;
let pinStickyTop = 0;
let pinActive = false;
let pinQueued = false;

const measurePin = () => {
  pinActive = Boolean(pinRegion && pinSticky && pinViewport && pinTarget) &&
              !reducedMotion.matches;
  if (!pinActive) {
    pinTravel = 0;
    pinRegion?.style.removeProperty("height");
    pinTarget?.style.removeProperty("--sy");
    pinFrame?.classList.add("is-end");
    return;
  }
  pinTravel = Math.max(0, pinTarget.offsetHeight - pinViewport.offsetHeight);
  // Phones flick-scroll much faster than a wheel, so the glide gets a longer
  // span there: the screenshot moves slower and the pin ends less abruptly.
  pinSpan = pinTravel * (window.innerWidth <= 1040 ? 1.4 : 1);

  // On desktop the pinned screenshot sits in the middle of the viewport
  // instead of hugging the top edge. Phones keep their compact offset.
  if (window.innerWidth >= 1041) {
    const centered = Math.round((window.innerHeight - pinSticky.offsetHeight) / 2);
    pinSticky.style.top = Math.max(92, centered) + "px";
  } else {
    pinSticky.style.removeProperty("top");
  }
  pinStickyTop = parseFloat(getComputedStyle(pinSticky).top) || 0;

  // If the sticky top pushes the frame down on load, add that shift to the
  // region so the image glide and the unpin finish at the same moment.
  const regionTop = pinRegion.getBoundingClientRect().top + window.scrollY;
  const shift = Math.max(0, pinStickyTop - regionTop);
  pinRegion.style.height = pinTravel > 0
    ? `${pinSticky.offsetHeight + pinSpan + shift}px`
    : "";
};

const applyPin = () => {
  pinQueued = false;
  if (!pinActive || !pinTravel) {
    pinFrame?.classList.add("is-end");
    return;
  }
  const y = window.scrollY;
  const top = pinRegion.getBoundingClientRect().top + y;
  const start = Math.max(0, top - pinStickyTop);
  const raw = Math.min(1, Math.max(0, (y - start) / (pinSpan || 1)));
  // On phones ease the curve (smoothstep): the glide starts gently, keeps its
  // speed in the middle and settles softly instead of stopping dead.
  const p = window.innerWidth <= 1040 ? raw * raw * (3 - 2 * raw) : raw;
  pinTarget.style.setProperty("--sy", (-p * pinTravel).toFixed(2) + "px");
  pinFrame?.classList.toggle("is-end", p >= 0.995);
};

const queuePin = () => {
  if (pinQueued) return;
  pinQueued = true;
  requestAnimationFrame(applyPin);
};

if (pinRegion && pinSticky && pinViewport && pinTarget) {
  measurePin();
  applyPin();
  window.addEventListener("scroll", queuePin, { passive: true });
  window.addEventListener("resize", () => { measurePin(); queuePin(); });
  window.addEventListener("load", () => { measurePin(); queuePin(); });
  pinTarget.addEventListener("load", () => { measurePin(); queuePin(); });
  document.fonts?.ready.then(() => { measurePin(); queuePin(); });
  reducedMotion.addEventListener("change", () => { measurePin(); queuePin(); });
  if ("ResizeObserver" in window) {
    // Fonts, breakpoints and scrollbar changes all resize the sticky frame.
    new ResizeObserver(() => { measurePin(); queuePin(); }).observe(pinSticky);
  }
}

// Fluent-style reveal --------------------------------------------------------
// Feed the pointer position of the hovered control to CSS, where a soft
// radial light follows it across buttons, cards and nav items.
if (matchMedia("(hover: hover)").matches) {
  const revealTargets = document.querySelectorAll(
    ".btn, .nav-toggle, .nav-links a, .footer-links a, " +
    ".feature, .dl-card, .portable, .closing, .ul-list, " +
    ".stat, .sha, .sync-note, .faq-item"
  );
  for (const el of revealTargets) {
    el.addEventListener("pointermove", (event) => {
      const rect = el.getBoundingClientRect();
      el.style.setProperty("--px", (((event.clientX - rect.left) / rect.width) * 100).toFixed(2) + "%");
      el.style.setProperty("--py", (((event.clientY - rect.top) / rect.height) * 100).toFixed(2) + "%");
    }, { passive: true });
    el.addEventListener("pointerleave", () => {
      el.style.removeProperty("--px");
      el.style.removeProperty("--py");
    });
  }
}

// Reading progress + pointer spotlight --------------------------------------
const progress = document.querySelector(".scroll-progress");
let chromeQueued = false;

const applyChrome = () => {
  chromeQueued = false;
  if (progress) {
    const max = document.documentElement.scrollHeight - window.innerHeight;
    progress.style.setProperty("--progress", max > 0 ? (window.scrollY / max).toFixed(4) : "0");
  }
};

const queueChrome = () => {
  if (chromeQueued) return;
  chromeQueued = true;
  requestAnimationFrame(applyChrome);
};

applyChrome();
window.addEventListener("scroll", queueChrome, { passive: true });
window.addEventListener("resize", queueChrome);

// The soft light follows the pointer over the whole page, not just the hero.
if (finePointer.matches && !reducedMotion.matches) {
  window.addEventListener("pointermove", (event) => {
    const root = document.documentElement;
    root.style.setProperty("--mx", event.clientX.toFixed(0) + "px");
    root.style.setProperty("--my", event.clientY.toFixed(0) + "px");
  }, { passive: true });
}

// Copy checksum buttons (there is one per download).
document.querySelectorAll(".sha-copy").forEach((btn) => {
  const row = btn.closest(".sha");
  const code = row?.querySelector(".sha-value");
  btn.addEventListener("click", async () => {
    if (!code) return;
    const value = code.textContent.trim();
    try {
      await navigator.clipboard.writeText(value);
      const original = btn.textContent;
      btn.textContent = "Copied";
      setTimeout(() => (btn.textContent = original), 1600);
    } catch {
      const range = document.createRange();
      range.selectNodeContents(code);
      const sel = window.getSelection();
      sel.removeAllRanges();
      sel.addRange(range);
    }
  });
});

// Smooth FAQ accordion ------------------------------------------------------
// Questions are real buttons and the answers animate between 0 and their
// natural height. Nothing is left to the native <details> toggle, so a click
// can only ever open or close the item the visitor picked.
document.querySelectorAll(".faq-item").forEach((item) => {
  const question = item.querySelector(".faq-q");
  const answer = item.querySelector(".faq-a");
  if (!question || !answer) return;

  let animating = false;
  let open = false;
  let lastToggle = -1000;

  const settle = (next) => {
    animating = false;
    open = next;
    item.classList.toggle("is-open", next);
    question.setAttribute("aria-expanded", String(next));
    // Open falls back to the natural height; closed stays pinned at zero so
    // a skipped transition or a background tab can never leave a gap.
    answer.style.height = next ? "" : "0px";
  };

  const toggle = (next) => {
    const now = performance.now();
    // Ignore double taps and clicks that arrive while the previous glide is
    // still settling, so one press can never open and immediately close again.
    if (animating || now - lastToggle < 360) return;
    lastToggle = now;
    const from = answer.getBoundingClientRect().height;
    animating = true;
    open = next;
    item.classList.toggle("is-open", next);
    question.setAttribute("aria-expanded", String(next));

    // Pin the current height, force a style flush, then glide to the target.
    answer.style.height = from + "px";
    answer.offsetHeight;
    answer.style.height = next ? answer.scrollHeight + "px" : "0px";

    const onEnd = (event) => {
      if (event.target !== answer) return;
      answer.removeEventListener("transitionend", onEnd);
      settle(next);
    };
    answer.addEventListener("transitionend", onEnd);
    // Safety net for skipped transitions (background tabs, reduced motion).
    setTimeout(() => {
      answer.removeEventListener("transitionend", onEnd);
      if (animating) settle(next);
    }, 360);
  };

  question.addEventListener("click", () => toggle(!open));
});

// Footer year
const year = document.getElementById("year");
if (year) year.textContent = String(new Date().getFullYear());
