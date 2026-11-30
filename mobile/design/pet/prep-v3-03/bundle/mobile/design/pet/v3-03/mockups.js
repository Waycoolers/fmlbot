const params = new URLSearchParams(location.search);
const app = document.querySelector("#app");
const icons = {
  next: '<path d="m9 6 6 6-6 6"/>',
  back: '<path d="m15 6-6 6 6 6"/>',
  check: '<path d="m5 12 4 4L19 6"/>',
  star: '<path d="m12 3 2.9 5.9 6.5.9-4.7 4.6 1.1 6.5-5.8-3-5.8 3 1.1-6.5L2.6 9.8l6.5-.9L12 3Z"/>',
  bag: '<path d="M5 9h14l1 12H4L5 9Zm4 0V6a3 3 0 0 1 6 0v3"/>',
  ball: '<circle cx="9" cy="13" r="6"/><path d="M16 6h5m-2-2 2 2-2 2"/>',
  bed: '<path d="M20.7 15A9 9 0 0 1 9 3.3 9 9 0 1 0 20.7 15Z"/>',
  star_lamp: '<circle cx="12" cy="12" r="3.5"/><path d="M12 2v3m0 14v3M2 12h3m14 0h3M5 5l2 2m10 10 2 2M5 19l2-2M17 7l2-2"/>',
  book: '<path d="M12 6C9 4 6 4 3 5v14c3-1 6-1 9 1 3-2 6-2 9-1V5c-3-1-6-1-9 1Zm0 0v14"/>',
  trash: '<path d="M4 7h16M9 7V4h6v3M6 7l1 13h10l1-13M10 10v6m4-6v6"/>',
  image: '<rect x="4" y="4" width="16" height="16" rx="2"/><path d="m5 17 4-4 3 3 3-3 5 5M14 8h.01"/>',
};

const tabs = { scene: "Домик и магазин", decks: "Колоды", avatar: "Аватарка", dinner: "Ужин" };
const scenes = {
  day: "Светлый домик", carry: "Возвращает мячик", sleep: "Отдыхает",
  evening: "Вечерний свет", empty: "Вечер без сказки",
};
const shopPrice = { ball: 120, bed: 200, star_lamp: 320 };
const presets = { fox: "Рыжее каре", owl: "Круглые очки", cat: "Длинные волосы",
  bear: "Кудри и борода", rabbit: "Светлые волосы", raccoon: "Прямоугольные очки" };
const initialMeal = data.dinners.findIndex(item => item.result_id === "apple_berry_pie");
const state = {
  tab: Object.hasOwn(tabs, params.get("tab")) ? params.get("tab") : "scene",
  width: params.get("width") === "320" ? 320 : 390,
  scale: [150, 200].includes(Number(params.get("scale"))) ? Number(params.get("scale")) : 100,
  room: scenes[params.get("room")] ? params.get("room") : "day",
  sleeping: params.get("room") === "sleep",
  lamp: ["evening", "empty"].includes(params.get("room")),
  hasStory: params.get("room") !== "empty",
  ball: params.get("room") === "carry" ? "carrying" : "",
  shop: data.shop.find(item => item.id === params.get("item"))?.id ?? "",
  purchased: new Set(params.get("owned") === "yes" ? ["ball", "bed", "star_lamp"] : []),
  balance: 420,
  deck: data.decks.find(deck => deck.deck_id === params.get("deck"))?.deck_id ?? "",
  avatar: params.get("avatar") === "photo" ? "sample" : params.get("avatar") === "preset" ? "fox" : "",
  draft: "",
  remove: false,
  avatarNotice: "",
  meal: ["unknown", "broken"].includes(params.get("meal")) ? params.get("meal") : String(initialMeal),
};

function esc(value) {
  return String(value).replaceAll("&", "&amp;").replaceAll("<", "&lt;").replaceAll(">", "&gt;").replaceAll('"', "&quot;");
}

function icon(name) {
  return `<svg class="icon" aria-hidden="true" viewBox="0 0 24 24" fill="none" stroke="currentColor"
    stroke-width="1.75" stroke-linecap="round" stroke-linejoin="round">${icons[name]}</svg>`;
}

function asset(projectPath) {
  return projectPath.replace(/^mobile\//, "../../../");
}

function mockArt(name, css = "") {
  return `<img class="${css}" src="mock-assets/${name}.webp" alt="">`;
}

function button(label, action, style = "", glyph = "", attrs = "") {
  return `<button type="button" class="button ${style}" data-action="${action}" ${attrs}>
    ${glyph ? icon(glyph) : ""}<span>${esc(label)}</span></button>`;
}

function pill(label, tone = "", glyph = "") {
  return `<span class="pill ${tone}">${glyph ? icon(glyph) : ""}<span>${esc(label)}</span></span>`;
}

function phone(id, title, contents, back = "") {
  return `<article class="phone" data-screen="${id}">
    <header class="phone-header">${back ? `<button type="button" class="icon-only" data-action="${back}" aria-label="Назад">${icon("back")}</button>` : ""}<h2>${esc(title)}</h2></header>
    <div class="phone-body">${contents}</div></article>`;
}

const roomGeometry = {
  ball: [21.4, 80.4, 18, 24, 20, 23],
  bed: [85.5, 80, 17.5, 27, 41, 24],
  star_lamp: [90.3, 32.4, 17, 29, 36.5, 21],
};

function sceneAction(id, active, staticBoard) {
  const [x, y, w, h, mx, my] = roomGeometry[id];
  const label = data.shop.find(item => item.id === id).room_accessibility_label;
  const style = `--x:${x}%;--y:${y}%;--w:${w}%;--h:${h}%;--mx:${mx}%;--my:${my}%`;
  const glyph = `<span class="marker">${icon(id)}</span>`;
  if (staticBoard) return `<span class="room-action" aria-hidden="true" style="${style}">${glyph}</span>`;
  const pressed = id === "star_lamp" ? `aria-pressed="${active}"` : "";
  return `<button type="button" class="room-action" style="${style}" data-action="room"
    data-object="${id}" ${pressed} aria-label="${esc(label)}">${glyph}</button>`;
}

function sceneView({ sleeping, lamp, ball }, staticBoard = false) {
  const prop = (image, x, y, size) => `<span class="prop ${image}" style="--x:${x}%;--y:${y}%;--side:${size}%">${mockArt(image)}</span>`;
  const mood = sleeping ? "is-sleep" : lamp ? "is-evening" : "";
  const carrying = ball === "carrying";
  return `<figure class="scene ${mood} ${carrying ? "is-carry" : ""}">
    ${mockArt("home_room", "backdrop")}
    ${lamp ? '<span class="lamp-glow" aria-hidden="true"></span>' : ""}
    ${prop("star_lamp",92.1,43.6,12)}
    ${sleeping ? "" : prop("bed",72,90.4,41)}
    <div class="fox">${mockArt(sleeping ? "fox_sleep_bed" : "fox_grown")}</div>
    ${prop("ball",22.5,88.7,14.5)}
    ${sleeping ? "" : sceneAction("ball", false, staticBoard) + sceneAction("bed", false, staticBoard)}
    ${sceneAction("star_lamp",lamp,staticBoard)}
    ${sleeping && !staticBoard ? '<div class="wake-area" tabindex="0" role="button" aria-label="Погладить, чтобы разбудить"></div>' : ""}
  </figure>`;
}

function roomPage() {
  if (state.storyOpen) {
    return phone("last-story", "Последняя сказка",
      '<section class="surface"><h3>Сон для голубя</h3><p>Луми вернул голубю потерянный сон, и в лунной пекарне до утра стояла тишина.</p></section>', "back-room");
  }
  const status = state.sleeping ? "Луми спит на лежанке"
    : state.ball === "returned" ? "Луми принёс мячик" : state.ball === "carrying" ? "Луми несёт мячик" : "";
  const lampCopy = data.shop.find(item => item.id === "star_lamp");
  const story = state.lamp ? state.hasStory
    ? button(lampCopy.last_story_title, "last-story", "story-link", "book")
    : `<p class="hint room-note">${icon("book")}<span>${esc(lampCopy.last_story_empty_text)}</span></p>` : "";
  return phone("room", "Домик", `<section class="room-card">
    ${sceneView(state)}
    <div class="room-caption"><div class="row"><h3>Луми</h3>${pill("Подросший")}</div>
      <p class="hint" data-room-status role="status" ${status ? "" : "hidden"}>${status}</p>
    </div></section>${story}`);
}

function shopDetail(item, purchased, balance) {
  const buy = purchased ? "" : button("Купить", "buy", "primary", "bag",
    `data-item="${item.id}" ${balance < shopPrice[item.id] ? "disabled" : ""}`);
  return phone("shop-detail", "Магазин", `<section class="surface">
    <div class="detail-art">${mockArt(item.id)}</div>
    <h3>${esc(item.title)}</h3><p>${esc(item.description)}</p>
    <div class="row">${pill(shopPrice[item.id] + " ★")}${purchased ? pill("Куплено", "positive", "check") : ""}</div>
    ${buy}</section>`, "shop-list");
}

function shopPage() {
  const selected = data.shop.find(item => item.id === state.shop);
  if (selected) return shopDetail(selected, state.purchased.has(selected.id), state.balance);
  return phone("shop", "Магазин", `<div class="row">${pill(state.balance + " ★")}<span class="hint">Общий баланс</span></div>
    <div class="list">${data.shop.map(item => `<button type="button" class="list-button has-picture" data-action="shop-detail" data-item="${item.id}">
      ${mockArt(item.id, "list-art")}
      <span class="stack"><strong>${esc(item.title)}</strong><span class="hint">${shopPrice[item.id]} ★</span>
      ${state.purchased.has(item.id) ? pill("Куплено","positive","check") : ""}</span>${icon("next")}</button>`).join("")}</div>`);
}

function deckList(decks = data.decks) {
  return phone("decks", "Колоды квиза", `<p class="hint">${esc(data.deck_intro)}</p>
    <div class="list">${decks.map(deck => `<button type="button" class="list-button" data-action="read-deck" data-deck="${deck.deck_id}">
      <span class="stack"><span class="row"><strong>${esc(deck.title)}</strong>${deck.adult_only ? pill("18+", "adult") : ""}</span>
      <span class="hint">${esc(deck.description)}</span></span>${icon("next")}</button>`).join("")}</div>`);
}

function deckReader(deck, limit = deck.questions.length) {
  return phone("reader", "Читать вопросы", `<section class="surface">
    <div class="row"><h3>${esc(deck.title)}</h3>${deck.adult_only ? pill("18+", "adult") : ""}</div>
    <p class="hint">${esc(deck.description)}</p></section>
    <ul class="questions">${deck.questions.slice(0,limit).map(question => `<li>${esc(question)}</li>`).join("")}</ul>`, "all-decks");
}

function avatarArt(id, size = 76) {
  return `<span class="avatar ${id === "sample" ? "profile-photo" : ""}" style="--avatar-size:${size}px" aria-hidden="true">
    ${id ? mockArt("avatar_" + id) : "ЛМ"}</span>`;
}

function avatarPage(current, compact = false) {
  const label = current === "sample" ? "Своё фото" : current ? "Готовый портрет" : "Инициалы";
  const confirm = state.remove && !compact ? `<section class="surface confirm" aria-labelledby="remove-title">
    <h3 id="remove-title">Удалить аватарку?</h3><p>После удаления в профиле будут видны твои инициалы.</p>
    ${button("Удалить", "confirm-remove", "danger", "trash")}${button("Отмена", "cancel-remove")}</section>` : "";
  const controls = compact ? "" : `<section class="surface">
    <h3>Готовые портреты</h3><div class="preset-grid">${Object.entries(presets).map(([id,name]) =>
      `<button type="button" class="preset" data-action="choose-avatar" data-preset="${id}" aria-label="${esc(name)}"
        aria-pressed="${(state.draft || current) === id}">${avatarArt(id,47)}</button>`).join("")}</div>
    ${button("Выбрать фото из галереи", "sample-photo", "", "image")}
    ${state.draft ? `<div class="row">${avatarArt(state.draft,42)}<p class="hint">Предпросмотр</p></div>` : ""}
    ${button("Сохранить", "save-avatar", "primary", "", state.draft ? "" : "disabled")}
    </section>`;
  return phone("avatar", "Аватарка", `<section class="surface avatar-current">
    <div class="row">${avatarArt(current)}<div class="stack"><h3>Лина М.</h3><p class="hint">${label}</p></div></div>
    ${current && (!state.remove || compact) ? button("Удалить аватарку", "ask-remove", "danger", "trash") : ""}
    ${state.avatarNotice && !compact ? `<p class="avatar-feedback" role="status">${state.avatarNotice}</p>` : ""}
    </section>${confirm}${controls}`);
}

function mealPic(path, broken = false) {
  return `<div class="meal-art"><img data-meal src="${broken ? 'mock-assets/missing-example.webp' : esc(asset(path))}" alt=""></div>`;
}

function dinnerPage() {
  const selected = data.dinners[Number(state.meal)];
  const broken = state.meal === "broken";
  const dish = broken ? data.dinners[initialMeal] : selected;
  return phone("dinner", "Ужин вдвоём", `<section class="surface">
    ${mealPic(dish?.image_path ?? data.fallback,broken)}
    ${pill("Ужин готов","positive","check")}<h3 class="meal-title">${esc(dish?.title ?? "Готовая подача")}</h3>
    ${dish?.presentation ? `<p>${esc(dish.presentation)}</p>` : ""}
    ${dish?.ingredients ? `<div class="row">${dish.ingredients.map(ingredient => pill(ingredient)).join("")}${pill(dish.addition)}</div>` : ""}
    ${dish?.reaction ? `<p class="meal-text">${esc(dish.reaction)}</p>` : ""}
    </section>`);
}

function setRoom(mode) {
  state.room = mode;
  state.sleeping = mode === "sleep";
  state.lamp = ["evening", "empty"].includes(mode);
  state.hasStory = mode !== "empty";
  state.ball = mode === "carry" ? "carrying" : "";
  state.storyOpen = false;
}

function intro() {
  return `<header class="review-head"><div class="review-name"><span class="brand" aria-hidden="true">fml</span>
    <div><p class="overline">Визуальный пакет v3</p><h1>Домик FML</h1></div></div>
    <div class="head-links"><a href="?board">Обзор макетов</a><a href="?contact">Контактный лист блюд</a></div></header>`;
}

function smallSwitch(label, name, value, active) {
  return `<button type="button" data-action="${name}" data-value="${value}" aria-pressed="${active}">${label}</button>`;
}

function reviewControls() {
  if (state.tab === "scene") return `<div class="review-scene" aria-label="Состояния домика">${Object.entries(scenes)
    .map(([id,label]) => smallSwitch(label,"scene-mode",id,state.room === id)).join("")}</div>`;
  if (state.tab === "avatar") return `<div class="review-scene" aria-label="Состояния аватарки">
    ${Object.entries({"":"Инициалы","fox":"Пресет","sample":"Своё фото"}).map(([id,label]) =>
      smallSwitch(label,"avatar-mode",id,state.avatar === id)).join("")}</div>`;
  if (state.tab === "dinner") return `<label>Результат
    <select id="meal-select">${data.dinners.map((item,index) => `<option value="${index}" ${String(index) === state.meal ? "selected" : ""}>
      ${esc(item.title)}${item.catalog_version === 2 ? " · v2 · " + esc(item.base) : item.catalog_version === 1 ? " · v1" : ""}</option>`).join("")}
      <option value="unknown" ${state.meal === "unknown" ? "selected" : ""}>Неизвестный результат</option>
      <option value="broken" ${state.meal === "broken" ? "selected" : ""}>Ошибка загрузки изображения</option>
    </select></label>`;
  return "";
}

function render() {
  const selectedDeck = data.decks.find(deck => deck.deck_id === state.deck);
  const content = {
    scene: () => roomPage() + shopPage(),
    decks: () => selectedDeck ? deckReader(selectedDeck) : deckList(),
    avatar: () => avatarPage(state.avatar),
    dinner: dinnerPage,
  }[state.tab]();
  const size = state.scale / 100;
  app.style.cssText = `--phone-width:${state.width}px;--phone-height:${state.width === 320 ? 568 : 750}px;--scale:${size};--head-scale:${1 + (size - 1) * .65}`;
  app.innerHTML = `${intro()}<nav class="review-tabs" aria-label="Макеты">${Object.entries(tabs)
    .map(([id,name]) => smallSwitch(name,"tab",id,state.tab === id)).join("")}</nav>
    <div class="review-controls">${reviewControls()}
      <div class="sizes" aria-label="Размер макета"><span>Ширина</span>
        ${[390,320].map(width => smallSwitch(width,"width",width,state.width === width)).join("")}
        <span>Текст</span>${[100,150,200].map(scale => smallSwitch(scale+"%","scale",scale,state.scale === scale)).join("")}
      </div></div><div class="review-stage ${state.tab === "scene" ? "" : "single"}">${content}</div>`;
}

function contact() {
  app.className = "contact";
  const card = item => `<figure class="dish-small">${mealPic(item.image_path)}
    <figcaption><h3>${esc(item.title)}</h3>
      ${item.base && item.catalog_version === 2 ? `<p class="base-name">${esc(item.base)}</p>` : ""}
      <code>${esc(item.variant_id)}<br>${esc(item.result_id)}</code>
    </figcaption></figure>`;
  const versions = [[3,"Действующие финалы v3"],[2,"Сохранённые финалы v2"],[1,"Классические рецепты v1"]];
  app.innerHTML = `<h1>Подача ужина FML</h1><p>Размер превью 116 × 116 px. Для v2 подписана основа тарелки.</p>
    ${versions.map(([version,title]) => `<section><h2>${title}</h2><div class="contact-grid">
      ${data.dinners.filter(item => item.catalog_version === version).map(card).join("")}</div></section>`).join("")}
    <section><h2>Резервная подача</h2><div class="contact-grid">${card({ image_path: data.fallback, title: "Готовый ужин",
      variant_id: "dinner_serving_fallback.webp", result_id: "неизвестное блюдо или ошибка загрузки" })}</div></section>`;
}

function board() {
  app.className = "board";
  const tile = (title, contents) => `<figure><figcaption>${title}</figcaption>${contents}</figure>`;
  const showcaseDecks = ["little_joys", "our_memories", "close_talk"].map(id => data.decks.find(deck => deck.deck_id === id));
  const bed = data.shop.find(item => item.id === "bed");
  app.innerHTML = `<h1>Домик FML · v3</h1><p>Предметы в сцене, магазин, чтение колод и аватарка.</p>
    <h2>Домик</h2><div class="board-strip">${["day","carry","sleep","evening"].map(mode =>
      tile(scenes[mode], sceneView({ sleeping: mode === "sleep", lamp: mode === "evening", ball: mode === "carry" ? "carrying" : "" }, true))).join("")}</div>
    <h2>Магазин и колоды</h2><div class="board-pages">
      ${tile("До покупки", shopDetail(bed,false,420))}
      ${tile("После покупки", shopDetail(bed,true,220))}
      ${tile("Список колод", deckList(showcaseDecks))}
      ${tile("Вопросы для чтения", deckReader(showcaseDecks[0],3))}
    </div><h2>Аватарка</h2><div class="board-pages">
      ${tile("Активный пресет",avatarPage("fox",true))}
      ${tile("Активное фото",avatarPage("sample",true))}
      ${tile("Без аватарки",avatarPage("",true))}
    </div>`;
}

function playBall(control) {
  const scene = control.closest(".scene");
  const fox = scene.querySelector(".fox");
  const ball = scene.querySelector(".prop.ball");
  const status = scene.parentElement.querySelector("[data-room-status]");
  const reduced = matchMedia("(prefers-reduced-motion: reduce)").matches;
  if (state.ball === "playing") return;
  const finish = () => {
    if (state.ball !== "playing") return;
    state.ball = "returned";
    if (scene.isConnected) render();
  };
  state.ball = "playing";
  if (reduced) return finish();
  scene.classList.remove("is-carry");
  control.classList.add("playing");
  control.disabled = true;
  status.hidden = false;
  status.textContent = "Луми бежит за мячиком";
  const { width, height } = scene.getBoundingClientRect();
  const timing = {duration: 1760, easing: "linear"};
  const frame = (offset, x = 0, y = 0) => ({offset, translate: `${x * width}px ${y * height}px`});
  fox.animate([frame(0),frame(.20),frame(.52,-.228),frame(.61,-.228),frame(.89),frame(1)], timing);
  ball.querySelector("img").animate([{rotate:"0deg"},{offset:.25,rotate:"-160deg"},{offset:.88,rotate:"-160deg"},{rotate:"-220deg"}],timing);
  ball.animate([frame(0),frame(.25,-.104),frame(.52,-.104),frame(.61,-.086,-.26),frame(.89,.142,-.26),frame(.94,.08,-.07),frame(1)],timing).finished.then(finish);
}

function wake() {
  state.sleeping = false;
  state.room = state.lamp ? state.hasStory ? "evening" : "empty" : "day";
  render();
}

function actions(event) {
  const button = event.target.closest("button[data-action]");
  if (!button || button.disabled) return;
  const {action,value,item,object,deck,preset} = button.dataset;
  switch (action) {
    case "tab":
      state.tab = value;
      break;
    case "width":
    case "scale":
      state[action] = Number(value);
      break;
    case "scene-mode":
      setRoom(value);
      break;
    case "room":
      if (object === "ball") return playBall(button);
      if (object === "bed") {
        state.sleeping = true;
        state.room = "sleep";
        state.ball = "";
      } else {
        state.lamp = !state.lamp;
        state.room = state.sleeping ? "sleep" : state.lamp ? state.hasStory ? "evening" : "empty" : "day";
      }
      break;
    case "last-story":
      state.storyOpen = true;
      break;
    case "back-room":
      state.storyOpen = false;
      break;
    case "shop-detail":
      state.shop = item;
      break;
    case "shop-list":
      state.shop = "";
      break;
    case "buy":
      if (state.purchased.has(item) || state.balance < shopPrice[item]) return;
      state.purchased.add(item);
      state.balance -= shopPrice[item];
      break;
    case "read-deck":
      state.deck = deck;
      break;
    case "all-decks":
      state.deck = "";
      break;
    case "avatar-mode":
      Object.assign(state,{avatar:value,draft:"",remove:false,avatarNotice:""});
      break;
    case "choose-avatar":
    case "sample-photo":
      Object.assign(state,{draft:preset ?? "sample",remove:false,avatarNotice:""});
      break;
    case "save-avatar":
      Object.assign(state,{avatar:state.draft,draft:"",avatarNotice:""});
      break;
    case "ask-remove":
      state.remove = true;
      break;
    case "confirm-remove":
      Object.assign(state,{avatar:"",draft:"",remove:false,avatarNotice:"Аватарка удалена"});
      break;
    case "cancel-remove":
      state.remove = false;
      break;
    default:
      return;
  }
  render();
}

app.addEventListener("error", event => {
  const image = event.target;
  if (image.matches("img[data-meal]") && !image.dataset.fallback) {
    image.dataset.fallback = "true";
    image.src = asset(data.fallback);
  }
}, true);

if (params.has("contact")) {
  contact();
} else if (params.has("board")) {
  board();
} else {
  let swipe;
  app.addEventListener("click", actions);
  app.addEventListener("change", event => {
    if (event.target.id !== "meal-select") return;
    state.meal = event.target.value;
    render();
  });
  app.addEventListener("pointerdown", event => {
    if (!event.target.matches(".wake-area") || !event.isPrimary || event.button !== 0) return;
    swipe = {id:event.pointerId,x:event.clientX,y:event.clientY,moved:false};
    event.target.setPointerCapture(event.pointerId);
  });
  app.addEventListener("pointermove", event => {
    if (swipe?.id === event.pointerId && Math.hypot(event.clientX - swipe.x,event.clientY - swipe.y) >= 12) swipe.moved = true;
  });
  app.addEventListener("pointerup", event => {
    if (swipe?.id !== event.pointerId) return;
    const moved = swipe.moved;
    swipe = undefined;
    if (moved) wake();
  });
  app.addEventListener("pointercancel", () => { swipe = undefined; });
  app.addEventListener("keydown", event => {
    if (!event.target.matches(".wake-area") || ![" ", "Enter"].includes(event.key)) return;
    event.preventDefault();
    wake();
  });
  render();
}
