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
const shotScroll = document.getElementById("shotScroll");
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

// Scroll parallax — as the page scrolls past the hero, the catalogue inside the
// screenshot glides upward (Now Watching → Im Trend → Adult Animation) and the
// card tips a few degrees, like looking into the app at an angle. Kept gentle
// and rounded to 2 decimals so it repaints cheaply on every frame.
let parallaxMax = 0;
let parallaxQueued = false;

const measureParallax = () => {
  if (!shotScroll) return;
  const img = shotScroll.querySelector("img");
  if (!img) return;
  // Only the vertical overflow of the tall image can glide inside the frame.
  parallaxMax = Math.max(0, img.offsetHeight - shotScroll.clientHeight);
};

const applyParallax = () => {
  parallaxQueued = false;
  if (!tiltCard || !tiltWrap || reducedMotion.matches) return;
  const rect = tiltWrap.getBoundingClientRect();
  const absoluteTop = rect.top + window.scrollY;
  const vh = window.innerHeight || 800;
  // Progress starts once the hero settles near the top of the viewport and
  // completes roughly one viewport later, so the effect plays while it is seen.
  const start = Math.max(0, absoluteTop - vh * 0.55);
  const end = start + vh * 0.9;
  const p = Math.min(1, Math.max(0, (window.scrollY - start) / (end - start)));

  if (parallaxMax > 0) {
    shotScroll.style.setProperty("--sy", (-p * parallaxMax).toFixed(2) + "px");
  }
  // A subtle tip: rotate X up to 3.2deg and drift the whole card up to 10px.
  tiltCard.style.setProperty("--srx", (p * 3.2).toFixed(2) + "deg");
  tiltCard.style.setProperty("--scy", (-p * 10).toFixed(2) + "px");
};

const queueParallax = () => {
  if (parallaxQueued) return;
  parallaxQueued = true;
  requestAnimationFrame(applyParallax);
};

if (tiltCard && tiltWrap && shotScroll && !reducedMotion.matches) {
  measureParallax();
  applyParallax();
  window.addEventListener("scroll", queueParallax, { passive: true });
  window.addEventListener("resize", () => {
    measureParallax();
    queueParallax();
  });
  shotScroll.querySelector("img")?.addEventListener("load", () => {
    measureParallax();
    queueParallax();
  });
  if ("ResizeObserver" in window) {
    new ResizeObserver(() => {
      measureParallax();
      queueParallax();
    }).observe(shotScroll);
  }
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
