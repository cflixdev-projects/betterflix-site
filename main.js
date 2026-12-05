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

// Pinned scroll-through -----------------------------------------------------
// While the page scrolls, the screenshot frame stays put and the capture
// inside it glides to its last row; only then does the page move on. The same
// routine drives the Windows hero and the Android phones. Each region gets
// exactly the height it needs, so the image ends where the pin ends.
const pins = [];
let pinsQueued = false;
const clamp01 = (value) => Math.min(1, Math.max(0, value));

const setupPin = (region, sticky, viewport, target) => {
  if (!region || !sticky || !viewport || !target) return;
  pins.push({ region, sticky, viewport, target, travel: 0, stickyTop: 0 });
};

setupPin(
  document.getElementById("mockRegion"),
  document.getElementById("mockWrap"),
  shotScroll,
  shotScroll?.querySelector("img")
);
document.querySelectorAll("[data-pin]").forEach((region) => {
  setupPin(
    region,
    region.querySelector(".phone"),
    region.querySelector(".phone-screen"),
    region.querySelector(".phone-scroll")
  );
});

let measuredWidth = 0;
const measurePins = () => {
  measuredWidth = window.innerWidth;
  for (const pin of pins) {
    // Only the overflow of the tall capture can glide inside the frame.
    pin.travel = Math.max(0, pin.target.offsetHeight - pin.viewport.offsetHeight);
    pin.stickyTop = parseFloat(getComputedStyle(pin.sticky).top) || 0;
    pin.region.style.height = pin.travel > 0
      ? `${pin.sticky.offsetHeight + pin.travel}px`
      : "";
  }
};

const applyPins = () => {
  pinsQueued = false;
  if (reducedMotion.matches) return;
  // Self-heal: a rotation or an iframe resize can change the layout without
  // delivering a resize event before the next frame.
  if (window.innerWidth !== measuredWidth) measurePins();
  const y = window.scrollY;
  for (const pin of pins) {
    if (!pin.travel) continue;
    // 0 when the region reaches the sticky offset, 1 when it lets go.
    const top = pin.region.getBoundingClientRect().top + y;
    const p = clamp01((y - (top - pin.stickyTop)) / pin.travel);
    pin.target.style.setProperty("--sy", (-p * pin.travel).toFixed(2) + "px");
  }
};

const queuePins = () => {
  if (pinsQueued) return;
  pinsQueued = true;
  requestAnimationFrame(applyPins);
};

if (pins.length && !reducedMotion.matches) {
  measurePins();
  applyPins();
  window.addEventListener("scroll", queuePins, { passive: true });
  window.addEventListener("resize", () => {
    measurePins();
    queuePins();
  });
  window.addEventListener("load", () => {
    measurePins();
    queuePins();
  });
  document.fonts?.ready.then(() => {
    measurePins();
    queuePins();
  });
  // A breakpoint change resizes the sticky frame itself; re-measure then too.
  if ("ResizeObserver" in window) {
    const ro = new ResizeObserver(() => {
      measurePins();
      queuePins();
    });
    for (const pin of pins) ro.observe(pin.sticky);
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
