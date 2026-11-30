const query = new URLSearchParams(location.search);
const preview = {
  id: "home",
  homeId: "home",
  homeScroll: 0,
  seenGrowth: new Set(),
  width: query.get("width") === "320" ? 320 : 390,
  scale: [150, 200].includes(Number(query.get("scale"))) ? Number(query.get("scale")) : 100,
  data: {},
};

function phone(id, data = {}, width = 390, scale = 100) {
  const screen = screens[id];
  const back = (id === "souvenir" ? data.souvenirFrom ?? "shelf" : screen.back) ?? "home";
  const headerLead = screen.dock === "home" || screen.root
    ? `<span class="phone-mark" aria-hidden="true">${icon("heartFill")}${icon("heart")}</span>`
    : screen.dock ? "" : `<button class="icon-button" type="button" data-target="${back}" aria-label="Назад">${icon("back")}</button>`;
  const dock = screen.dock ? phoneDock(screen.dock) : "";
  const stars = data.shopBalance ?? screen.balance;
  return `<article class="phone" data-screen="${id}" data-scale="${scale}" data-width="${width}" aria-label="${screen.label}"
    style="${phoneStyle(width, scale)}">
    <header class="phone-header">
      ${headerLead}<div class="phone-title">${screen.title}</div>
      ${screen.balance ? balance(stars) : ""}
    </header>
    <div class="phone-body">${screen.content(data)}</div>
    ${dock}
  </article>`;
}

function phoneDock(active) {
  const tabs = [["home", "Домик", "home"], ["pair", "Для пары", "pair"]];
  return `<nav class="phone-dock" aria-label="Основные разделы">${tabs.map(([id, label, glyph]) =>
    `<button type="button" data-target="${id}" ${id === active ? 'aria-current="page"' : ""}>
      <span>${icon(glyph)}</span><strong>${label}</strong></button>`).join("")}</nav>`;
}

function phoneStyle(width, scale) {
  const larger = (scale - 100) / 100;
  const height = query.get("height") === "568" ? 568 : width === 320 ? 640 : 844;
  return `--phone-width:${width}px;--phone-height:${height}px;--type:${scale / 100};--title-type:${1 + larger * .39};--subhead-type:${1 + larger * .62}`;
}

const boards = [
  ["Главный экран FML", "Домик, вход в разделы для пары и общий альбом.", ["home", "pair", "album"], "compact-artboard"],
  ["Первые шаги", "Приглашение по имени FMLBot и общий домик после связывания аккаунтов.",
    ["unpaired", "pair_invite", "empty"]],
  ["Квиз дня", "Карточка остаётся первым блоком во всех четырёх состояниях.", ["home", "home_turn", "home_wait", "home_ready"], "quiz-artboard"],
  ["Сказка в домике", "Карточка занятия ведёт в ожидание, сборку или чтение сохранённой сказки.",
    ["home_story_wait", "home_story_generating", "home_story_ready"], "activity-artboard"],
  ["Твой ход в занятиях", "Под статусом видны имя партнёра и решение, которое ждёт текущего игрока.",
    [["home_activity_turns", 390, 100, {}, "Ужин и прогулка"], ["home_turn", 390, 100, {}, "Сказка"],
      ["home_lighthouse_turn", 390, 100, {}, "Приключение"]], "activity-artboard"],
  ["Предметы в сцене", "Нажатие на мяч запускает игру. Светильник открывает путь к сказке. На лежанке лисёнок спит.",
    ["home_ball_carry", "home_evening", "home_sleep"], "scene-artboard"],
  ["Поглаживание", "Лисёнок реагирует во время жеста. «День заботы» появляется после двух подтверждённых отметок.",
    [["home", 390, 100, {}, "Первое знакомство с жестом"], ["home_ready", 390, 100, {}, "День заботы засчитан"],
      ["home_care_new_day", 390, 100, {}, "Новый игровой день"]], "scene-artboard"],
  ["Взросление и карта", "Подросший лисёнок приносит карту для прогулки. Во взрослом возрасте на старой карте проступает дорога к маяку.",
    ["growth", "adult_growth"], "scene-artboard growth-artboard"],
  ["Сувениры на полке", "Нажатие на выставленный предмет открывает дату и историю. Полный список доступен из альбома.",
    ["home_furnished", ["souvenir", 390, 100, { propId: "glowing_shell", souvenirFrom: "home_furnished" }], "shelf"],
    "scene-artboard shelf-artboard"],
  ["Ужин вдвоём", "Тарелка от первого участника, способ и добавка от второго, общий результат.",
    ["dinner_base", "dinner_topping", "dinner_done"], "medium-artboard"],
  ["Три финала одной тарелки", "Орехи и крошка исполняют пожелание о хрусте. Медовый тост даёт другую реакцию.",
    ["dinner_done", "dinner_oven", "dinner_honey"], "medium-artboard"],
  ["Сказка на ночь", "Первый ход сохранён. После второго начинается генерация. При сбое можно повторить.",
    ["story_wait", "story_generating", "story_retry"]],
  ["Чтение сказки", "Один текст на двоих. Увеличенный шрифт переносит текст по ширине экрана.",
    ["story_ready", ["story_ready", 320, 200]], "reader-artboard"],
  ["Аватар пары", "Готовый портрет или своё фото. Результат виден в профиле и в парных состояниях.",
    ["pair_profile", "avatar_picker", "avatar_crop"], "medium-artboard"],
  ["Результат квиза и покупки", "Квиз раскрывает общие ответы. Магазин показывает действие и цену каждой покупки.",
    ["quiz_reveal", "shop", "purchase"], "results-artboard"],
  ["Узкий экран и крупный текст", "320 × 568 dp, шрифт 200%. Квиз виден целиком до прокрутки.",
    [["home", 320, 200], ["home_turn", 320, 200], ["home_wait", 320, 200], ["home_ready", 320, 200]], "fold-artboard"],
];

function renderBoards() {
  document.body.classList.add("print-mode");
  document.body.innerHTML = boards.map(([title, sub, cases, css = ""]) => `<section class="board">
    <h1>${title}</h1><p>${sub}</p>
    <div class="board-grid ${css}">${cases.map(item => {
      const [id, width = 390, scale = 100, data = {}, caption] = Array.isArray(item) ? item : [item];
      const label = caption ?? (css === "reader-artboard" ? `${width} dp · ${scale}%` : screens[id].label);
      return `<figure class="board-card" style="--card-width:${width}px"><figcaption>${label}</figcaption>${phone(id, data, width, scale)}</figure>`;
    }).join("")}</div></section>`).join("") + avatarBoard() + characterBoard() + collectiblesBoard();
}

function characterBoard() {
  const stages = [["egg", "Яйцо"], ["baby", "Малыш"], ["grown", "Подросший"], ["adult", "Взрослый"]];
  return `<section class="board asset-board">
    <h1>Лисёнок в трёх возрастах</h1><p>Перламутровое яйцо и фиолетовый лисёнок FML.</p>
    <div class="character-line">${stages.map(([id, label]) => `<figure class="sprite-figure">
      <div class="sprite-frame">${art(foxSprites[id].file)}</div>
      <figcaption>${label}</figcaption>
    </figure>`).join("")}</div>
    <p class="board-note">Прозрачные кадры 768 × 768 px. Общая опора лап и гнезда · (384, 684).</p>
    <div class="room-guide">${room("grown", { diagram: true, items: roomItems, souvenirs: ["map_fragment", "glowing_shell"] })}
      <section><h2>Размещение в домике</h2>
        <ol class="compact-list"><li>Лапы и гнездо на ковре</li><li>Три места на полке</li><li>Мяч на полу</li></ol>
        <p>Координаты в layout.json.</p></section>
    </div>
  </section>`;
}

function avatarBoard() {
  return `<section class="board asset-board">
    <h1>Аватары FML</h1><p>Шесть WebP 512 × 512 px. Портреты в круглой маске на 80, 32 и 24 dp.</p>
    <div class="avatar-contact">${avatarPresets.map(([id, label]) => `<figure>
      ${avatar("me", { myAvatar: id }, 80)}<figcaption><code>${id}</code><span>${label}</span></figcaption>
      <div>${avatar("me", { myAvatar: id }, 32)}${avatar("me", { myAvatar: id }, 24)}</div></figure>`).join("")}</div>
  </section>`;
}

function collectiblesBoard() {
  const sets = [
    ["После дождя", ["glowing_shell", "paper_boat", "tiny_lantern", "wind_bell", "map_fragment"]],
    ["Подарки у маяка и награда квиза", ["glass_light", "boat_coin", "star_garland"]],
    ["Магазин", ["ball", "bed", "star_lamp"]],
  ];
  return `<section class="board asset-board">
    <h1>Предметы домика и полки</h1><p>Прозрачные кадры 384 × 384 px с общей опорой (192, 345).</p>
    ${sets.map(([title, ids]) => `<section class="collection-set"><h2>${title}</h2>
      <div class="collection-art">${ids.map(id => `<figure>${art(id)}<figcaption>${(memories[id] ?? shopItems[id])[0]}</figcaption></figure>`).join("")}</div>
    </section>`).join("")}
  </section>`;
}

async function renderAudit() {
  const wrapper = document.createElement("div");
  wrapper.className = "stage";
  wrapper.style.cssText = "position:absolute;visibility:hidden;width:500px;padding:0;border:0";
  document.body.replaceChildren(wrapper);
  const failures = [];
  const files = new Set();
  const fold = {};
  let measurements = 0;
  for (const width of [320, 390]) {
    for (const scale of [100, 150, 200]) {
      for (const id of Object.keys(screens)) {
        wrapper.innerHTML = phone(id, {}, width, scale);
        const article = wrapper.firstElementChild;
        if (width === 320) article.style.setProperty("--phone-height", "568px");
        const boundaries = article.getBoundingClientRect();
        const body = article.querySelector(".phone-body");
        const horizontalOverflow = body.scrollWidth > body.clientWidth + 1;
        const outside = [...body.querySelectorAll("button, textarea, p, h2, h3, h4")].filter(el => !el.closest(".room"))
          .find(el => {
            if (!el.getClientRects().length) return false;
            const rect = el.getBoundingClientRect();
            return rect.left < boundaries.left || rect.right > boundaries.right;
          });
        const clippedControl = [...article.querySelectorAll("button")].find(control => {
          if (control.closest(".room") || !control.getClientRects().length) return false;
          const box = control.getBoundingClientRect();
          const content = document.createRange();
          content.selectNodeContents(control);
          return [...content.getClientRects()].some(rect => rect.height > 0 && (rect.top < box.top - 1 || rect.bottom > box.bottom + 1));
        });
        for (const image of article.querySelectorAll("img")) files.add(image.src);
        const quiz = body.querySelector("[data-home-quiz]");
        if (quiz && width === 320 && scale === 200 && ["home", "home_turn", "home_wait", "home_ready"].includes(id)) {
          const area = body.getBoundingClientRect();
          const card = quiz.getBoundingClientRect();
          fold[id] = { top: Math.round(card.top - boundaries.top), bottom: Math.round(card.bottom - boundaries.top),
            roomBeforeScroll: Math.round(area.bottom - body.querySelector(".room").getBoundingClientRect().top),
            complete: body.firstElementChild === quiz && card.top >= area.top && card.bottom <= area.bottom };
        }
        if (horizontalOverflow || outside || clippedControl || Math.round(boundaries.width) !== width) {
          failures.push({ id, width, scale, horizontalOverflow, text: (outside ?? clippedControl)?.textContent.trim() });
        }
        measurements += 1;
      }
    }
  }
  const missingImages = [];
  await Promise.all([...files].map(async src => {
    const bitmap = new Image();
    bitmap.src = src;
    try { await bitmap.decode(); } catch { missingImages.push(src); }
  }));
  const report = document.createElement("pre");
  report.id = "audit-result";
  report.textContent = JSON.stringify({ screens: Object.keys(screens).length, measurements, failures, fold,
    referencedImages: files.size, missingImages });
  document.body.replaceChildren(report);
}

function updateStoryButton() {
  const submit = document.querySelector("[data-story-send]");
  if (!submit) return;
  submit.disabled = [...document.querySelectorAll("[data-story-field]")].some(field => !field.value.trim());
}

function show(id, focus = false) {
  if (!Object.hasOwn(screens, id)) return;
  const screen = screens[id];
  const stage = document.querySelector("#stage");
  if (id !== preview.id && preview.id === preview.homeId) {
    preview.homeScroll = stage.querySelector(".phone-body")?.scrollTop ?? 0;
  }
  if (screen.dock === "home" && preview.homeId !== id) {
    preview.homeId = id;
    preview.homeScroll = 0;
  }
  if (id === "avatar_picker" && preview.id !== "avatar_crop") delete preview.data.draftAvatar;
  preview.id = id;
  const group = screen.group;
  const states = document.querySelector("#states");
  document.querySelector("#sections").innerHTML = groups.map(item => `<button type="button" data-group="${item.id}"
    ${item.id === group ? 'aria-current="page"' : ""}>${icon(item.icon)}<span>${item.label}</span></button>`).join("");
  states.innerHTML = Object.entries(screens).filter(([, screen]) => screen.group === group)
    .map(([key, screen]) => `<option value="${key}">${screen.label}</option>`).join("");
  states.value = id;
  stage.innerHTML = phone(id, { ...preview.data, skipGrowthAnimation: preview.seenGrowth.has(id) }, preview.width, preview.scale);
  if (screen.growth) preview.seenGrowth.add(id);
  document.querySelector("#notes").innerHTML = `<h2>Для интеграции</h2>
    <ul>${screens[id].notes.map(note => `<li>${note}</li>`).join("")}</ul>
    <a class="notes-link" href="PET_VISUAL_HANDOFF.md">Памятка мобильщику</a>
    <a class="notes-link" href="FML-Pet-makety.pdf">Все макеты в PDF</a>`;
  updateSizeButtons();
  if (focus) {
    const frame = stage.firstElementChild;
    frame.tabIndex = -1;
    frame.focus({ preventScroll: true });
    frame.scrollIntoView({ block: "nearest" });
    if (screen.dock === "home") frame.querySelector(".phone-body").scrollTop = preview.homeScroll;
  }
  if (id === "avatar_crop") setupCrop();
  if (id === "dinner_base") updateDinnerBase();
  updateStoryButton();
}

function updateSizeButtons() {
  for (const control of document.querySelectorAll("button[data-width], button[data-scale]")) {
    const chosen = control.dataset.width ? preview.width : preview.scale;
    control.setAttribute("aria-pressed", Number(control.dataset.width ?? control.dataset.scale) === chosen);
  }
}

function selected(group) {
  return [...document.querySelectorAll(`[data-choice="${group}"][aria-pressed="true"]`)];
}

function changeChoice(control) {
  const list = selected(control.dataset.choice);
  if (control.dataset.limit) {
    const wasSelected = list.includes(control);
    if (!wasSelected && list.length >= Number(control.dataset.limit)) return;
    control.setAttribute("aria-pressed", !wasSelected);
  } else {
    list.forEach(item => item.setAttribute("aria-pressed", "false"));
    control.setAttribute("aria-pressed", "true");
  }
  if (["quiz", "quiz-guess"].includes(control.dataset.choice)) {
    const needsGuess = preview.id === "quiz_guess";
    document.querySelector("[data-quiz-next]").disabled = !selected("quiz").length || (needsGuess && !selected("quiz-guess").length);
  }
  if (["dinner-base", "dinner-ingredients"].includes(control.dataset.choice)) updateDinnerBase();
  if (control.dataset.choice === "dinner-method") {
    const addition = dinner.finish[control.dataset.value];
    document.querySelector("[data-dinner-additions]").innerHTML = choices(
      dinner.additions.filter(([id]) => id === addition), "dinner-addition", addition,
    );
  }
}

function updateDinnerBase() {
  const base = selected("dinner-base")[0].dataset.value;
  const ingredients = selected("dinner-ingredients").map(option => option.dataset.value);
  preview.data.dinnerBase = base;
  preview.data.dinnerIngredients = ingredients;
  document.querySelector("[data-ingredients]").innerHTML = dinnerSlots(base, ingredients);
  document.querySelector("[data-plate-pieces]").innerHTML = dinnerPieces(base, ingredients);
  document.querySelector("[data-dinner-hint]").textContent = base === "rye_toast"
    ? "Для ржаного тоста подойдут яблоко и груша." : "Для овсяного тоста подойдут яблоко и слива.";
  document.querySelector("[data-dinner=base]").disabled = !dinner.plates[base].every(id => ingredients.includes(id));
}

function submitDinner(turn) {
  if (turn === "base") {
    preview.data.dinnerState = "wait";
    show("dinner_wait", true);
  } else {
    preview.data.dinnerResult = selected("dinner-method")[0].dataset.value;
    preview.data.dinnerState = "ready";
    show("dinner_done", true);
  }
}

function redrawScene(focusSelector) {
  const scroll = document.querySelector("#stage .phone-body").scrollTop;
  const restoreFocus = document.activeElement?.matches(focusSelector);
  show(preview.id);
  document.querySelector("#stage .phone-body").scrollTop = scroll;
  if (restoreFocus) document.querySelector(focusSelector)?.focus({ preventScroll: true });
}

const strokeDistance = 12;
let strokeReactionTimer;
let strokeReceiptTimer;

function reactToStroke(scene) {
  clearTimeout(strokeReactionTimer);
  scene.classList.remove("petted");
  void scene.offsetWidth;
  scene.classList.add("petted");
  strokeReactionTimer = setTimeout(() => scene.classList.remove("petted"), 520);
}

function confirmStroke(scene) {
  if (strokeReceiptTimer !== undefined) return;
  preview.data.hasStroked = true;
  const wasAsleep = scene.dataset.resting === "true";
  strokeReceiptTimer = setTimeout(() => {
    strokeReceiptTimer = undefined;
    preview.data.careDone = true;
    const current = document.querySelector("#stage .room:has([data-pet])");
    if (wasAsleep || current?.dataset.resting === "true") {
      preview.data.resting = false;
      if (current) {
        preview.data.woke = true;
        redrawScene("[data-pet]");
        delete preview.data.woke;
      }
      return;
    }
    if (current) {
      const marks = document.querySelector("[data-care-people]");
      const partnerDone = marks.dataset.partnerDone === "true";
      document.querySelector("#stage .care-hint").hidden = true;
      marks.innerHTML = careMarks(preview.data, true, partnerDone);
      document.querySelector("[data-care-summary]").innerHTML = careSummary(true, partnerDone, false);
    }
  }, 320);
}

function activateStroke(area) {
  const scene = area.closest(".room");
  if (scene.classList.contains("ball-playing")) return;
  reactToStroke(scene);
  confirmStroke(scene);
}

const mouth = {
  fox_baby: [354, 533], fox_grown: [302, 444], fox_adult: [299, 354],
};

function playBall(control) {
  const scene = control.closest(".room");
  const status = document.querySelector("[data-ball-status]");
  const fox = scene.querySelector(".room-pose");
  const ball = scene.querySelector(".room-ball");
  const reduced = matchMedia("(prefers-reduced-motion: reduce)").matches;
  const finish = () => {
    if (!scene.isConnected) return;
    preview.data.ballReturned = true;
    scene.classList.remove("ball-playing");
    scene.classList.add("ball-returned");
    control.disabled = false;
    status.hidden = false;
    status.textContent = "Луми принёс мячик обратно";
  };
  if (reduced) return finish();
  control.disabled = true;
  scene.classList.remove("ball-returned");
  scene.classList.add("ball-playing");
  status.hidden = false;
  status.textContent = "Луми бежит за мячиком";
  const { width, height } = scene.getBoundingClientRect();
  const current = fox.querySelector(".pet-art:last-of-type").getAttribute("src").split("/").pop().replace(".webp", "");
  const [mouthX, mouthY] = mouth[current];
  const floorX = 0.225 * width;
  const floorY = 0.887 * height - (146 / 384) * 0.145 * width;
  const carryX = (0.48 + (mouthX / 768 - 0.5) * 0.6944 - 0.036) * width;
  const carryY = (0.857 + (mouthY / 768 - 0.890625) * 0.96) * height;
  const run = -0.228 * width;
  const rolled = -0.104 * width;
  const lift = carryY - floorY;
  const carrying = carryX - floorX;
  const frame = (offset, x = 0, y = 0) => ({ offset, translate: `${x}px ${y}px` });
  const timing = { duration: 1760, easing: "linear" };
  fox.animate([frame(0), frame(.20), frame(.52, run), frame(.61, run), frame(.89), frame(1)], timing);
  ball.querySelector("img").animate([{ rotate: "0deg", scale: 1 }, { offset: .25, rotate: "-165deg", scale: 1 },
    { offset: .52, rotate: "-165deg", scale: 1 }, { offset: .61, rotate: "-165deg", scale: .82 },
    { offset: .89, rotate: "-165deg", scale: .82 }, { rotate: "-240deg", scale: 1 }], timing);
  ball.animate([frame(0), frame(.25, rolled), frame(.52, rolled), frame(.61, carrying + run, lift),
    frame(.89, carrying, lift), frame(.94, carrying * .62, -0.07 * height), frame(1)], timing).finished.then(finish);
}

function roomAction(control) {
  if (control.dataset.roomAction === "ball") return playBall(control);
  if (control.dataset.roomAction === "lamp") {
    preview.data.lighting = control.getAttribute("aria-pressed") === "true" ? "day" : "evening";
    redrawScene("[data-room-action=lamp]");
  } else {
    preview.data.resting = true;
    redrawScene("[data-room-action=bed]");
  }
}

function hatch(control) {
  const reduce = matchMedia("(prefers-reduced-motion: reduce)").matches;
  if (reduce) {
    show("name", true);
    return;
  }
  control.disabled = true;
  const scene = document.querySelector(".room");
  scene.classList.add("hatching");
  setTimeout(() => {
    if (!scene.isConnected) return;
    scene.querySelector(".pet-art").src = assetRoot + "fox_baby.webp";
    scene.querySelector(".pet-art").alt = "Фиолетовый лисёнок";
    scene.classList.add("hatched");
  }, 690);
  setTimeout(() => {
    if (scene.isConnected) show("name", true);
  }, 1100);
}

function advanceQuiz(control, skipped) {
  const index = Number(control.dataset.quizSkip ?? control.dataset.quizNext);
  if (index + 1 === quizCards.length) {
    if (skipped) show("quiz_submit", true);
    else submitQuiz();
    return;
  }
  preview.data.quizIndex = index + 1;
  preview.data.justSkipped = skipped;
  show(preview.id === "quiz_guess" ? "quiz_guess" : skipped ? "quiz_skip" : "quiz_play", true);
}

function submitQuiz() {
  const second = preview.data.quizSecondTurn === true;
  preview.data.quizState = second ? "ready" : "wait";
  show(second ? "quiz_reveal" : "quiz_wait", true);
}

function handleChapter(control) {
  const key = control.dataset.chapter;
  const value = selected("chapter")[0]?.dataset.value;
  if (!value) return;
  if (control.dataset.turn === "1") {
    preview.data.enteredChapter = true;
    preview.data.firstChoice = { ...preview.data.firstChoice, [key]: value };
    show(key, true);
    return;
  }
  if (key === "lighthouse_tower") {
    preview.data.lighthouseDawn = value;
    show("lighthouse_result", true);
    return;
  }
  preview.data.chapterAt = Math.max(preview.data.chapterAt ?? 1, chapters[key].chapter + 1);
  show("lighthouse_chapters", true);
}

function buy(id) {
  const price = shopItems[id][1];
  const funds = preview.data.shopBalance ?? 420;
  const purchased = preview.data.purchased ?? [];
  if (funds >= price && !purchased.includes(id)) {
    preview.data.shopBalance = funds - price;
    preview.data.purchased = [...purchased, id];
  }
  show("shop", true);
}

function chooseAvatar(id) {
  preview.data.draftAvatar = id;
  document.querySelectorAll("[data-avatar-choice]").forEach(control => {
    control.setAttribute("aria-pressed", control.dataset.avatarChoice === id);
    if (control.dataset.avatarChoice === "initials") {
      control.querySelector(".icon").outerHTML = icon(id === "initials" ? "check" : "circle");
    }
  });
  document.querySelector("[data-avatar-preview] .avatar").outerHTML = avatar("me", { ...preview.data, myAvatar: id }, 56);
}

function photoError(message) {
  const error = document.querySelector("[data-photo-error]");
  if (!error) return;
  error.textContent = message;
  error.hidden = !message;
}

async function openCrop(file) {
  if (!file) return;
  if (file.size > 5 * 1024 * 1024) return photoError("Фото должно быть не тяжелее 5 МиБ.");
  if (!/\.(jpe?g|png|webp)$/i.test(file.name) && !/^image\/(jpeg|png|webp)$/.test(file.type)) {
    return photoError("Выбери файл JPEG, PNG или WebP.");
  }
  const url = URL.createObjectURL(file);
  const image = new Image();
  image.src = url;
  try {
    await image.decode();
  } catch {
    URL.revokeObjectURL(url);
    return photoError("Не удалось открыть фото. Выбери другой файл.");
  }
  if (Math.max(image.naturalWidth, image.naturalHeight) > 4096) {
    URL.revokeObjectURL(url);
    return photoError("Размеры фото должны быть не больше 4096 × 4096 пикселей.");
  }
  if (preview.data.cropPhoto && preview.data.cropPhoto !== preview.data.savedPhoto?.src) {
    URL.revokeObjectURL(preview.data.cropPhoto);
  }
  preview.data.cropPhoto = url;
  show("avatar_crop", true);
}

function setupCrop() {
  preview.crop = { zoom: 1, x: 0, y: preview.data.cropPhoto ? 0 : .12 };
  const image = document.querySelector("[data-crop-image]");
  if (image.complete && image.naturalWidth) placeCrop();
  else image.addEventListener("load", placeCrop, { once: true });
}

function placeCrop() {
  const frame = document.querySelector("[data-crop-frame]");
  if (!frame) return;
  const image = frame.querySelector("img");
  if (!image.naturalWidth) return;
  const size = frame.clientWidth;
  const { naturalWidth, naturalHeight } = image;
  const crop = preview.crop;
  const ratio = size / Math.min(naturalWidth, naturalHeight) * crop.zoom;
  const width = naturalWidth * ratio;
  const height = naturalHeight * ratio;
  const limitX = Math.max(0, (width - size) / 2);
  const limitY = Math.max(0, (height - size) / 2);
  crop.x = Math.max(-limitX / size, Math.min(crop.x, limitX / size));
  crop.y = Math.max(-limitY / size, Math.min(crop.y, limitY / size));
  const left = (size - width) / 2 + crop.x * size;
  const top = (size - height) / 2 + crop.y * size;
  Object.assign(image.style, { width: `${width}px`, height: `${height}px`, left: `${left}px`, top: `${top}px` });
  return { src: image.getAttribute("src"), left: left / size * 100, top: top / size * 100,
    width: width / size * 100, height: height / size * 100 };
}

function saveCrop() {
  const photo = placeCrop();
  if (!photo) return;
  const previous = preview.data.savedPhoto?.src;
  if (previous?.startsWith("blob:") && previous !== photo.src) URL.revokeObjectURL(previous);
  preview.data.savedPhoto = photo;
  preview.data.myAvatar = "upload";
  show("pair_profile", true);
}

let activePointer;

function startPointer(event) {
  if (activePointer || !event.isPrimary || event.button !== 0) return;
  const area = event.target.closest("[data-pet], [data-crop-frame]");
  if (!area) return;
  activePointer = { id: event.pointerId, area, scene: area.closest(".room"), x: event.clientX, y: event.clientY, reacted: false };
  area.setPointerCapture(event.pointerId);
}

function movePointer(event) {
  if (!activePointer || event.pointerId !== activePointer.id) return;
  const { area, x, y } = activePointer;
  if (area.hasAttribute("data-crop-frame")) {
    const size = area.clientWidth;
    preview.crop.x += (event.clientX - x) / size;
    preview.crop.y += (event.clientY - y) / size;
    activePointer.x = event.clientX;
    activePointer.y = event.clientY;
    placeCrop();
  } else if (!activePointer.reacted && Math.hypot(event.clientX - x, event.clientY - y) >= strokeDistance) {
    activePointer.reacted = true;
    reactToStroke(activePointer.scene);
  }
}

function endPointer(event) {
  if (!activePointer || event.pointerId !== activePointer.id) return;
  const { scene, x, y, reacted } = activePointer;
  activePointer = undefined;
  if (event.type !== "pointerup" || !scene?.isConnected) return;
  if (!reacted && Math.hypot(event.clientX - x, event.clientY - y) < strokeDistance) return;
  if (!reacted) reactToStroke(scene);
  confirmStroke(scene);
}

function selectScreen(id) {
  clearTimeout(strokeReceiptTimer);
  strokeReceiptTimer = undefined;
  activePointer = undefined;
  for (const name of ["careDone", "hasStroked", "resting", "lighting", "ballReturned", "storyState",
    "dinnerState", "quizIndex", "justSkipped", "quizState", "quizSecondTurn"]) delete preview.data[name];
  preview.seenGrowth.delete(id);
  show(id);
}

function handleClick(event) {
  const pet = event.target.closest("[data-pet]");
  if (event.detail === 0 && pet) return activateStroke(pet);
  const control = event.target.closest("button");
  if (!control || control.disabled) return;
  const data = control.dataset;
  if (data.width || data.scale) {
    if (data.width) preview.width = Number(data.width);
    if (data.scale) preview.scale = Number(data.scale);
    const frame = document.querySelector("#stage .phone");
    frame.style.cssText = phoneStyle(preview.width, preview.scale);
    frame.dataset.width = preview.width;
    frame.dataset.scale = preview.scale;
    placeCrop();
    updateSizeButtons();
  } else if (data.group) {
    const [first] = Object.entries(screens).find(([, screen]) => screen.group === data.group);
    selectScreen(first);
  } else if (data.target) {
    if (data.target === "walk_result") {
      preview.data.walkPlace = "pond";
      preview.data.walkSignal = "light";
    }
    if (data.target === "quiz_play") {
      delete preview.data.quizIndex;
      delete preview.data.justSkipped;
      preview.data.quizSecondTurn = control.closest(".home-quiz")?.dataset.homeQuiz === "turn";
    }
    if (data.target === "dinner_base") {
      delete preview.data.dinnerBase;
      delete preview.data.dinnerIngredients;
    }
    if (preview.id === "home_activity_turns" && data.target === "walk_next") preview.data.walkPlace = "pond";
    if (preview.id === "home_lighthouse_turn" && data.target === "lighthouse_pier") {
      preview.data.firstChoice = { ...preview.data.firstChoice, lighthouse_pier: "keeper" };
    }
    show(data.target === "home" ? preview.homeId : data.target, true);
  } else if (data.roomAction) {
    roomAction(control);
  } else if (data.avatarChoice) {
    chooseAvatar(data.avatarChoice);
  } else if (data.savePreset !== undefined) {
    if (preview.data.draftAvatar) preview.data.myAvatar = preview.data.draftAvatar;
    show("pair_profile", true);
  } else if (data.pickPhoto !== undefined) {
    document.querySelector("#photo-file").click();
  } else if (data.savePhoto !== undefined) {
    saveCrop();
  } else if (data.hatch !== undefined) {
    hatch(control);
  } else if (data.choice) {
    changeChoice(control);
  } else if (data.dinner) {
    submitDinner(data.dinner);
  } else if (data.ideaFor) {
    document.querySelector(`[data-story-field="${data.ideaFor}"]`).value = control.textContent.trim();
    updateStoryButton();
  } else if (data.storySend) {
    preview.data.storyState = data.storySend === "1" ? "wait" : "generating";
    show(data.storySend === "1" ? "story_wait" : "story_generating", true);
  } else if (data.storyRetry !== undefined) {
    preview.data.storyState = "generating";
    show("story_generating", true);
  } else if (data.quizStart !== undefined) {
    delete preview.data.quizIndex;
    delete preview.data.justSkipped;
    preview.data.quizSecondTurn = false;
    show("quiz_play", true);
  } else if (data.quizSubmit !== undefined) {
    submitQuiz();
  } else if (data.quizNext || data.quizSkip) {
    advanceQuiz(control, data.quizSkip !== undefined);
  } else if (data.walkPlace) {
    preview.data.walkPlace = data.walkPlace;
    show("walk_next", true);
  } else if (data.walkResult !== undefined) {
    preview.data.walkSignal = selected("signal")[0]?.dataset.value ?? "light";
    show("walk_result", true);
  } else if (data.openChapter) {
    preview.data.enteredChapter = true;
    show(data.openChapter, true);
  } else if (data.chapter) {
    handleChapter(control);
  } else if (data.buy) {
    preview.data.buyId = data.buy;
    show("purchase", true);
  } else if (data.buyConfirm) {
    buy(data.buyConfirm);
  } else if (data.prop) {
    preview.data.propId = data.prop;
    preview.data.propRoute = data.mapRoute !== undefined;
    preview.data.souvenirFrom = preview.id;
    show("souvenir", true);
  } else if (data.shelfChange) {
    preview.data.shelfFlags = { ...preview.data.shelfFlags, [data.shelfChange]: control.getAttribute("aria-pressed") !== "true" };
    show("souvenir", true);
  }
}

if (query.has("print")) {
  renderBoards();
} else if (query.has("audit")) {
  renderAudit();
} else {
  if (query.has("solo")) document.body.classList.add("solo-mode");
  document.querySelector("#states").addEventListener("change", event => selectScreen(event.target.value));
  document.querySelector("#photo-file").addEventListener("change", event => {
    openCrop(event.target.files[0]);
    event.target.value = "";
  });
  document.addEventListener("click", handleClick);
  document.addEventListener("submit", event => {
    if (!event.target.matches("[data-pair-invite]")) return;
    event.preventDefault();
    const name = event.target.elements.partner;
    if (name.value.trim()) {
      show("pair_invite_sent", true);
    } else {
      name.setCustomValidity("Введи имя партнёра.");
      name.reportValidity();
    }
  });
  document.addEventListener("pointerdown", startPointer);
  document.addEventListener("pointermove", movePointer);
  document.addEventListener("pointerup", endPointer);
  document.addEventListener("pointercancel", endPointer);
  document.addEventListener("lostpointercapture", endPointer);
  document.addEventListener("keydown", event => {
    if (event.target.matches("[data-pet]") && [" ", "Enter"].includes(event.key)) {
      event.preventDefault();
      if (!event.repeat) activateStroke(event.target);
    }
    if (event.target.matches("[data-crop-frame]")) {
      const offset = { ArrowLeft: [-1, 0], ArrowRight: [1, 0], ArrowUp: [0, -1], ArrowDown: [0, 1] }[event.key];
      if (!offset) return;
      event.preventDefault();
      preview.crop.x += offset[0] * .03;
      preview.crop.y += offset[1] * .03;
      placeCrop();
    }
  });
  document.addEventListener("input", event => {
    if (event.target.matches("#partner-name")) event.target.setCustomValidity("");
    if (event.target.matches("[data-story-field]")) updateStoryButton();
    if (event.target.matches("[data-photo-zoom]")) {
      preview.crop.zoom = Number(event.target.value);
      placeCrop();
    }
  });
  window.addEventListener("resize", placeCrop);
  const screenId = query.get("screen");
  show(Object.hasOwn(screens, screenId) ? screenId : "home");
}
