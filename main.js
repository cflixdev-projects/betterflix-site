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

// Copy checksum
const copyBtn = document.getElementById("copySha");
const sha = document.getElementById("shaValue");
copyBtn?.addEventListener("click", async () => {
  if (!sha) return;
  try {
    await navigator.clipboard.writeText(sha.textContent.trim());
    copyBtn.textContent = "Copied";
    setTimeout(() => (copyBtn.textContent = "Copy"), 1600);
  } catch {
    const range = document.createRange();
    range.selectNodeContents(sha);
    const sel = window.getSelection();
    sel.removeAllRanges();
    sel.addRange(range);
  }
});

// Footer year
const year = document.getElementById("year");
if (year) year.textContent = String(new Date().getFullYear());
