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

// Reveal on scroll — progressive enhancement: content is visible by default.
const targets = document.querySelectorAll(".reveal");
if ("IntersectionObserver" in window && !matchMedia("(prefers-reduced-motion: reduce)").matches) {
  const io = new IntersectionObserver(
    (entries) => {
      for (const entry of entries) {
        if (entry.isIntersecting) {
          // The class only plays a one-shot animation; remove it afterwards so
          // an interrupted or unsupported animation can never hide content.
          entry.target.classList.add("in");
          window.setTimeout(() => entry.target.classList.remove("in"), 800);
          io.unobserve(entry.target);
        }
      }
    },
    { rootMargin: "0px 0px -12% 0px", threshold: 0.08 }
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
// image ends. Only active on wide screens without reduced motion.
const pinRegion = document.getElementById("mockRegion");
const pinSticky = document.getElementById("mockWrap");
const pinViewport = document.getElementById("shotScroll");
const pinTarget = pinViewport?.querySelector("img");
const wideScreen = matchMedia("(min-width: 1041px)");
let pinTravel = 0;
let pinStickyTop = 0;
let pinActive = false;
let pinQueued = false;

const measurePin = () => {
  pinActive = Boolean(pinRegion && pinSticky && pinViewport && pinTarget) &&
              wideScreen.matches && !reducedMotion.matches;
  if (!pinActive) {
    pinTravel = 0;
    pinRegion?.style.removeProperty("height");
    pinTarget?.style.removeProperty("--sy");
    return;
  }
  pinTravel = Math.max(0, pinTarget.offsetHeight - pinViewport.offsetHeight);
  pinStickyTop = parseFloat(getComputedStyle(pinSticky).top) || 0;
  pinRegion.style.height = pinTravel > 0
    ? `${pinSticky.offsetHeight + pinTravel}px`
    : "";
};

const applyPin = () => {
  pinQueued = false;
  if (!pinActive || !pinTravel) return;
  const y = window.scrollY;
  const top = pinRegion.getBoundingClientRect().top + y;
  const p = Math.min(1, Math.max(0, (y - (top - pinStickyTop)) / pinTravel));
  pinTarget.style.setProperty("--sy", (-p * pinTravel).toFixed(2) + "px");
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
  wideScreen.addEventListener("change", () => { measurePin(); queuePin(); });
  reducedMotion.addEventListener("change", () => { measurePin(); queuePin(); });
  if ("ResizeObserver" in window) {
    // Fonts, breakpoints and scrollbar changes all resize the sticky frame.
    new ResizeObserver(() => { measurePin(); queuePin(); }).observe(pinSticky);
  }
}

// Mobile hero screenshot -----------------------------------------------------
// On phones and tablets the tall capture is a swipeable scroll area. The
// bottom fade hides once the visitor has reached the last row.
const shotScroller = document.getElementById("shotScroll");
const shotFrame = shotScroller?.closest(".shot-frame");
if (shotScroller && shotFrame) {
  const syncShotFade = () => {
    const atEnd =
      shotScroller.scrollTop + shotScroller.clientHeight >=
      shotScroller.scrollHeight - 8;
    shotFrame.classList.toggle("is-end", atEnd);
  };
  shotScroller.addEventListener("scroll", syncShotFade, { passive: true });
  window.addEventListener("resize", syncShotFade);
  window.addEventListener("load", syncShotFade);
  shotScroller.querySelector("img")?.addEventListener("load", syncShotFade);
  syncShotFade();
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

// Footer year
const year = document.getElementById("year");
if (year) year.textContent = String(new Date().getFullYear());
