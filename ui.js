// UI showcase - static mock with a few live bits (device switch, poster pick,
// episode controls). Everything else is intentionally a no-op.

const POSTERS = [
  { img: "assets/posters/p01.jpg", title: "Zero", show: "4 Blocks", rating: "8,3" },
  { img: "assets/posters/p02.jpg", title: "Blade Runner 2099", show: "Blade Runner", rating: "6,2" },
  { img: "assets/posters/p03.jpg", title: "Dexter: Wiedererwachen", show: "Dexter", rating: "8,5" },
  { img: "assets/posters/p04.jpg", title: "MobLand", show: "MobLand", rating: "8,7" },
  { img: "assets/posters/p05.jpg", title: "A Quiet Place", show: "A Quiet Place", rating: "7,1" },
  { img: "assets/posters/p06.jpg", title: "Family Guy", show: "Family Guy", rating: "7,4" },
  { img: "assets/posters/p07.jpg", title: "Die Simpsons", show: "Die Simpsons", rating: "8,0" },
  { img: "assets/posters/p08.jpg", title: "Dragon Ball Super", show: "Dragon Ball", rating: "9,6" },
  { img: "assets/posters/p09.jpg", title: "Breaking Bad", show: "Breaking Bad", rating: "9,0" },
  { img: "assets/posters/p10.jpg", title: "Der Herr der Ringe", show: "Die Ringe der Macht", rating: "7,2" },
  { img: "assets/posters/p11.jpg", title: "One Piece", show: "One Piece", rating: "8,4" },
  { img: "assets/posters/p12.jpg", title: "Avengers: Endgame", show: "Avengers", rating: "8,4" },
];

const ROWS = {
  continue: [0, 4, 2],
  cartoons: [5, 6, 7],
  disney: [11, 4, 10],
  onair: [8, 9, 1],
  kdrama: [2, 3, 7],
  trend: [1, 8, 9],
  adult: [5, 6, 7],
  history: [0, 11, 4],
};

let current = { index: 0, season: 1, episode: 1 };

function card(index) {
  const p = POSTERS[index];
  return `<button type="button" class="poster-card" data-poster="${index}">
    <img src="${p.img}" alt="" width="720" height="1040" loading="lazy">
    <span class="card-title">${p.title}</span>
    <span class="card-rating">★ ${p.rating}</span>
  </button>`;
}

for (const container of document.querySelectorAll("[data-row]")) {
  const indexes = ROWS[container.dataset.row] || [];
  container.innerHTML = indexes.map(card).join("");
}

function subtitle() {
  const p = POSTERS[current.index];
  return `S${current.season}E${current.episode} · ${p.show}`;
}

function renderNow() {
  const p = POSTERS[current.index];
  document.getElementById("nowPoster").src = p.img;
  document.getElementById("nowTitle").textContent = p.title;
  document.getElementById("nowSub").textContent = subtitle();
  document.getElementById("androidNowPoster").src = p.img;
  document.getElementById("androidNowTitle").textContent = p.title;
  document.getElementById("androidNowSub").textContent = subtitle();
}

function pick(index) {
  current = { index, season: 1, episode: 1 };
  for (const el of document.querySelectorAll(".poster-card")) {
    el.classList.toggle("is-picked", Number(el.dataset.poster) === index);
  }
  renderNow();
}

document.addEventListener("click", (event) => {
  const poster = event.target.closest(".poster-card");
  if (poster) {
    pick(Number(poster.dataset.poster));
    return;
  }
  const episode = event.target.closest("[data-ep]");
  if (episode) {
    const action = episode.dataset.ep;
    if (action === "next") current.episode += 1;
    if (action === "prev" && current.episode > 1) current.episode -= 1;
    if (action === "season") { current.season += 1; current.episode = 1; }
    renderNow();
  }
});

for (const button of document.querySelectorAll("[data-device]")) {
  button.addEventListener("click", () => {
    for (const other of document.querySelectorAll("[data-device]")) {
      const on = other === button;
      other.classList.toggle("is-active", on);
      other.setAttribute("aria-selected", String(on));
    }
    for (const view of document.querySelectorAll("[data-view]")) {
      const on = view.dataset.view === button.dataset.device;
      view.classList.toggle("is-active", on);
      view.hidden = !on;
    }
  });
}

document.getElementById("androidMode").addEventListener("click", (event) => {
  event.currentTarget.textContent =
    event.currentTarget.textContent === "Serien" ? "Filme" : "Serien";
});

// Auto-cycling trending card, like the real carousel.
const TRENDS = [
  { img: "assets/posters/p02.jpg", title: "Blade Runner 2099", rating: "6,2" },
  { img: "assets/posters/p05.jpg", title: "A Quiet Place", rating: "7,1" },
  { img: "assets/posters/p08.jpg", title: "Dragon Ball Super", rating: "9,6" },
];
let trendIndex = 0;
const trendCard = document.querySelector(".trend-card");
if (trendCard) {
  const trendImg = trendCard.querySelector("img");
  const trendTitle = trendCard.querySelector(".trend-meta strong");
  const trendRating = trendCard.querySelector(".trend-meta span");
  setInterval(() => {
    trendIndex = (trendIndex + 1) % TRENDS.length;
    const trend = TRENDS[trendIndex];
    trendCard.classList.add("is-switching");
    setTimeout(() => {
      trendImg.src = trend.img;
      trendTitle.textContent = trend.title;
      trendRating.textContent = "★ " + trend.rating;
      trendCard.classList.remove("is-switching");
    }, 220);
  }, 5000);
}

renderNow();
