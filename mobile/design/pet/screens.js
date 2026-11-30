const assetRoot = "../../assets/pet/visual_v1/";
const avatarRoot = "../../assets/avatars/fml_v1/";

const icons = {
  back: '<path d="m14 6-6 6 6 6"/>',
  next: '<path d="m9 6 6 6-6 6"/>',
  home: '<path d="m3 10 9-7 9 7v10H3V10Z"/><path d="M9 20v-6h6v6"/>',
  heart: '<path d="M20.7 5.9a4.9 4.9 0 0 0-7 0L12 7.7l-1.7-1.8a4.9 4.9 0 0 0-7 7l1.8 1.8L12 21l6.9-6.3 1.8-1.8a4.9 4.9 0 0 0 0-7Z"/>',
  heartFill: '<path fill="currentColor" d="M20.7 5.9a4.9 4.9 0 0 0-7 0L12 7.7l-1.7-1.8a4.9 4.9 0 0 0-7 7l1.8 1.8L12 21l6.9-6.3 1.8-1.8a4.9 4.9 0 0 0 0-7Z"/>',
  star: '<path d="m12 3 2.9 5.9 6.5.9-4.7 4.6 1.1 6.5-5.8-3-5.8 3 1.1-6.5L2.6 9.8l6.5-.9L12 3Z"/>',
  spark: '<path d="M12 2c.8 5.9 3.1 8.2 9 9-5.9.8-8.2 3.1-9 9-.8-5.9-3.1-8.2-9-9 5.9-.8 8.2-3.1 9-9Z"/><path d="M20 15v6m-3-3h6"/>',
  book: '<path d="M12 6C9 4 6 4 3 5v14c3-1 6-1 9 1 3-2 6-2 9-1V5c-3-1-6-1-9 1Zm0 0v14"/>',
  meal: '<path d="M6 3v6m3-6v6M3 3v6c0 3 6 3 6 0M6 11v10m11-18c-3 2-4 5-4 10h4m0-10v18"/>',
  quiz: '<path d="M5 5h14v14H5zM9 9c0-3 7-3 6 1-.2 1.3-3 1.5-3 3m0 3h.01"/>',
  walk: '<path d="m3 18 6-9 3 4 3-6 6 11H3ZM16 3h3"/>',
  beacon: '<path d="M9 20h6M8 20l1.5-9h5l1.5 9M8 11h8V7H8zm0-4 4-4 4 4m3 2 3-1M5 9 2 8"/>',
  shelf: '<path d="M4 19h16M6 16v-6h5v6m2 0V5h5v11"/>',
  shop: '<path d="M5 9h14l1 12H4L5 9Zm4 1V6a3 3 0 0 1 6 0v4"/>',
  album: '<rect x="4" y="4" width="16" height="16" rx="2"/><path d="m5 17 4-4 3 3 3-3 5 5M14 8h.01"/>',
  check: '<path d="m5 12 4 4L19 6"/>',
  circle: '<circle cx="12" cy="12" r="7"/>',
  clock: '<circle cx="12" cy="12" r="8"/><path d="M12 7v5l3 2"/>',
  lock: '<rect x="6" y="10" width="12" height="10" rx="2"/><path d="M8 10V7a4 4 0 1 1 8 0v3m-4 4v2"/>',
  reload: '<path d="M20 10a8 8 0 1 0-.5 6M20 4v6h-6"/>',
  edit: '<path d="m5 16 11-11 3 3L8 19l-4 1 1-4Zm9-9 3 3"/>',
  sun: '<circle cx="12" cy="12" r="3.5"/><path d="M12 2v3m0 14v3M2 12h3m14 0h3M5 5l2 2m10 10 2 2M5 19l2-2M17 7l2-2"/>',
  map: '<path d="m3 6 6-2 6 2 6-2v14l-6 2-6-2-6 2V6Zm6-2v14m6-12v14"/>',
  moon: '<path d="M20.7 15A9 9 0 0 1 9 3.3 9 9 0 1 0 20.7 15Z"/>',
  roll: '<path d="M16 10h5m-3-3 3 3-3 3M3 12a6 6 0 1 0 12 0 6 6 0 0 0-12 0Z"/>',
  swipe: '<path d="M7 11 3 8l4-3m10 8 4 3-4 3M3 8h15M6 16h15"/>',
  pair: '<circle cx="9" cy="8" r="3"/><path d="M3 20v-2a5 5 0 0 1 5-5h2a5 5 0 0 1 5 5v2m0-15a3 3 0 0 1 0 6m2 3a4 4 0 0 1 4 4v2"/>',
  calendar: '<rect x="4" y="6" width="16" height="15" rx="2"/><path d="M8 3v6m8-6v6M4 11h16m-11 5h6"/>',
  upload: '<path d="M12 16V3M7 8l5-5 5 5M4 15v5a1 1 0 0 0 1 1h14a1 1 0 0 0 1-1v-5"/>',
};

const groups = [
  { id: "home", label: "Домик", icon: "home" },
  { id: "dinner", label: "Ужин вдвоём", icon: "meal" },
  { id: "story", label: "Сказка на ночь", icon: "book" },
  { id: "quiz", label: "Квиз дня", icon: "quiz" },
  { id: "journey", label: "Прогулка и маяк", icon: "beacon" },
  { id: "collection", label: "Коллекция", icon: "shelf" },
  { id: "pair", label: "Для пары и аватары", icon: "pair" },
];

function icon(id) {
  return `<svg class="icon" aria-hidden="true" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round">${icons[id]}</svg>`;
}

function art(file, css = "", alt = "", attrs = "") {
  return `<img src="${assetRoot}${file}.webp" class="${css}" alt="${alt}" ${attrs}>`;
}

function button(label, target, style = "primary", symbol = "", attrs = "") {
  const action = target ? `data-target="${target}"` : "";
  return `<button type="button" class="button ${style}" ${action} ${attrs}>${symbol ? icon(symbol) : ""}<span>${label}</span></button>`;
}

function pill(label, symbol, style = "neutral") {
  return `<span class="pill ${style}">${symbol ? icon(symbol) : ""}<span>${label}</span></span>`;
}

function balance(stars) {
  return `<span class="balance" aria-label="${stars} звёздочек">${icon("star")}${stars}</span>`;
}

function tile(title, caption, symbol, target, picture = "") {
  return `<button class="tile" type="button" data-target="${target}">
    <span class="tile-icon">${picture ? art(picture) : icon(symbol)}</span>
    <span class="tile-copy"><span class="tile-title">${title}</span>${caption ? `<span class="caption">${caption}</span>` : ""}</span>
    ${icon("next")}</button>`;
}

function sectionHead(title, caption = "") {
  return `<div class="section-head"><h2>${title}</h2>${caption ? `<p class="lead">${caption}</p>` : ""}</div>`;
}

function statusPanel(title, detail, symbol, actions, tone = "") {
  return `<section class="surface status-panel ${tone}">
    <span class="status-art">${icon(symbol)}</span><h2>${title}</h2><p class="lead">${detail}</p>${actions}
  </section>`;
}

const foxSprites = {
  egg: { file: "egg_nest" },
  baby: { file: "fox_baby", heart: [47, 44] },
  grown: { file: "fox_grown", heart: [43, 28] },
  adult: { file: "fox_adult", heart: [41, 17] },
  sleeping: { file: "fox_sleep_bed", heart: [63, 59] },
};

const strokeOutlines = {
  baby: [
    [279,304], [302,308], [349,341], [386,318], [430,317], [464,340], [472,356], [471,386],
    [531,389], [555,403], [544,463], [526,490], [496,511], [501,530], [495,539], [535,531],
    [559,538], [583,561], [595,617], [570,666], [538,678], [473,671], [450,680], [374,683],
    [292,679], [273,667], [266,642], [290,620], [293,573], [309,551], [251,512], [234,469],
    [259,446], [244,409], [244,371], [259,323],
  ],
  grown: [
    [234,172], [283,191], [313,219], [351,199], [381,205], [381,196], [396,199], [430,224],
    [439,265], [475,257], [539,264], [544,303], [523,356], [493,394], [465,409], [469,435],
    [434,467], [457,471], [448,491], [452,510], [481,512], [503,494], [509,469], [519,470],
    [505,449], [480,451], [485,427], [509,395], [537,383], [583,382], [622,402], [661,454],
    [673,502], [662,575], [627,626], [572,650], [512,638], [504,670], [489,679], [437,674],
    [434,658], [449,637], [418,619], [397,663], [383,672], [326,669], [302,682], [250,674],
    [250,653], [276,637], [294,588], [258,583], [233,563], [202,563], [189,545], [204,506],
    [239,492], [245,471], [268,454], [212,418], [185,377], [184,359], [210,339], [194,301],
    [194,244], [208,198],
  ],
  adult: [
    [201,69], [250,91], [288,123], [335,93], [334,85], [369,79], [399,86], [421,109],
    [428,106], [445,154], [522,138], [550,148], [552,184], [538,234], [505,290], [468,317],
    [475,339], [468,355], [428,380], [371,391], [388,403], [458,385], [462,395], [452,412],
    [458,430], [507,442], [522,428], [525,408], [533,416], [537,409], [515,383], [483,386],
    [485,363], [506,328], [542,309], [582,303], [641,321], [682,358], [711,403], [722,460],
    [710,540], [684,588], [653,617], [600,634], [554,626], [550,675], [491,677], [482,668],
    [483,651], [494,639], [486,604], [475,588], [448,575], [416,660], [401,669], [355,668],
    [344,658], [345,645], [374,625], [384,598], [383,584], [363,570], [330,676], [274,682],
    [258,674], [255,660], [284,619], [294,557], [289,545], [230,672], [181,676], [162,668],
    [164,644], [194,622], [210,566], [216,497], [207,433], [216,399], [250,371], [184,326],
    [160,289], [163,264], [184,253], [163,212], [160,151], [176,92],
  ],
  sleeping: [
    [72,355], [93,328], [142,307], [186,312], [213,282], [246,267], [286,267], [321,282],
    [349,249], [389,224], [416,226], [439,250], [451,282], [451,341], [483,334], [520,329],
    [562,336], [595,355], [624,392], [636,430], [637,477], [623,512], [604,544], [574,567],
    [536,584], [482,596], [433,599], [390,591], [349,578], [314,546], [279,548], [236,543],
    [209,526], [180,516], [165,492], [175,457], [146,446], [116,430], [89,409], [72,379],
  ],
};

const roomItems = ["ball", "bed", "star_lamp"];
const roomActions = {
  ball: { hit: [21.4, 80.4, 18, 24], mark: [20, 23] },
  bed: { hit: [85.5, 80, 17.5, 27], mark: [41, 24] },
  lamp: { hit: [90.3, 32.4, 17, 29], mark: [36.5, 21] },
};

const lighthouseRoute = "M166 228C175 211 185 214 200 209S217 190 199 187 162 175 164 155Q165 143 183 133";

function framedRoute(animate = false) {
  return `<span class="route-map ${animate ? "revealing" : ""}">
    ${art("map_fragment")}
    <svg viewBox="0 0 384 384" aria-hidden="true">
      <path class="route-line" pathLength="1" d="${lighthouseRoute}"/>
      <g class="route-beacon" transform="translate(183 129)">
        <circle r="17"/><path d="M-7 9h14M-4 8l1-9h6l1 9M-5-2v-5h10v5zm-1-5 6-5 6 5"/>
      </g>
    </svg></span>`;
}

function room(stage, {
  items = [], souvenirs = [], light = "day", resting = false, lampOn = false, afterBall = false, carryingBall = false,
  growingFrom = "", mapsToLighthouse = false, interactive = false, diagram = false,
} = {}) {
  const spriteKey = resting ? "sleeping" : stage;
  const sprite = foxSprites[spriteKey];
  const hasLamp = items.includes("star_lamp");
  const hasBall = items.includes("ball");
  const hasBed = items.includes("bed");
  const position = (x, y, width) => `style="--at-x:${x}%;--at-y:${y}%;--object-width:${width}%"`;
  const shelf = hasLamp ? [souvenirs[0], souvenirs[1], "star_lamp"] : souvenirs.slice(0, 3);
  const shelfSlots = [71.3, 81.3, 92.1];
  const shelfArt = shelf.map((item, index) => {
    if (!item) return "";
    const style = position(shelfSlots[index], 43.6, 12);
    return item === "map_fragment" && mapsToLighthouse
      ? `<span class="room-object shelf-object" ${style}>${framedRoute()}</span>`
      : art(item, "room-object shelf-object", "", style);
  }).join("");
  const shelfControls = interactive ? shelf.map((item, index) => {
    if (!memories[item]) return "";
    const label = memories[item][0];
    const hasRoute = item === "map_fragment" && mapsToLighthouse;
    return `<button class="shelf-hit" type="button" data-prop="${item}" ${hasRoute ? "data-map-route" : ""}
      style="--slot-x:${shelfSlots[index]}%" aria-label="Осмотреть: ${label}" title="${label}"></button>`;
  }).join("") : "";
  const action = (id, glyph, label, state = "") => {
    const { hit: [x, y, width, height], mark: [markX, markY] } = roomActions[id];
    return `<button type="button" class="prop-action" data-room-action="${id}" aria-label="${label}" title="${label}" ${state}
      style="--prop-x:${x}%;--prop-y:${y}%;--prop-w:${width}%;--prop-h:${height}%;--mark-x:${markX}%;--mark-y:${markY}%">
      <span>${icon(glyph)}</span></button>`;
  };
  const geometry = diagram ? `<svg class="room-geometry" viewBox="0 0 1106 800" aria-label="Точки опоры на ковре и на полке">
    <path d="M110 685H1015M725 349H1052" fill="none" stroke="#512839" stroke-width="3" stroke-dasharray="10 9"/>
    <g fill="#54263c" stroke="#fff9ef" stroke-width="3">
      <circle cx="531" cy="685" r="18"/><circle cx="788" cy="349" r="16"/><circle cx="899" cy="349" r="16"/>
      <circle cx="1019" cy="349" r="16"/><circle cx="249" cy="710" r="18"/>
    </g>
    <g fill="#fffaf8" font-family="system-ui" font-size="17" font-weight="700" text-anchor="middle">
      <text x="531" y="691">1</text><text x="788" y="355">2</text><text x="899" y="355">2</text>
      <text x="1019" y="355">2</text><text x="249" y="716">3</text>
    </g>
  </svg>` : "";
  const poseClass = resting ? "asleep" : stage === "egg" ? "" : "awake";
  const petLabel = stage === "egg" ? "Лавандовое яйцо в плетёном гнезде" : resting ? "Лисёнок спит на лежанке" : "Фиолетовый лисёнок";
  const hitArea = interactive && stage !== "egg" ? strokeOutlines[spriteKey].map(([x, y]) =>
    `${(x / 7.68).toFixed(2)}% ${(y / 7.68).toFixed(2)}%`).join(",") : "";
  return `<figure class="room light-${light} ${growingFrom ? "growing" : ""} ${afterBall ? "ball-returned" : ""} ${carryingBall ? "ball-carrying" : ""}" data-resting="${resting}">
    ${art("home_room", "room-backdrop")}
    ${lampOn && hasLamp ? '<span class="lamp-glow" aria-hidden="true"></span>' : ""}
    ${shelfArt}
    <span class="room-shadow" aria-hidden="true"></span>
    ${hasBed && !resting ? art("bed", "room-object room-bed", "", position(72, 90.4, 41)) : ""}
    <div class="room-pose ${poseClass}">
      ${growingFrom ? art(foxSprites[growingFrom].file, "pet-art grow-from") : ""}
      ${art(sprite.file, `pet-art ${growingFrom ? "grow-to" : ""}`, petLabel)}
      ${stage === "egg" ? `<svg class="egg-crack" viewBox="0 0 768 768" aria-hidden="true"><path d="m273 445 34 8 19-17 24 21 23-17 22 18 24-13 22 15 23-17 29 4"/></svg>` : ""}
    </div>
    ${growingFrom ? `<span class="growth-glint" aria-hidden="true">${icon("spark")}${icon("spark")}${icon("spark")}</span>` : ""}
    ${hasBall ? `<span class="room-object room-ball" ${position(22.5, 88.7, 14.5)}>${art("ball", "", "Мячик")}</span>` : ""}
    ${hitArea ? `<div class="room-pat ${poseClass}" data-pet role="button" tabindex="0"
      aria-label="${resting ? "Разбудить лисёнка поглаживанием" : "Погладить лисёнка"}"
      style="--stroke-mask:polygon(${hitArea})"></div>
      <span class="heart-float" aria-hidden="true" style="left:${sprite.heart[0]}%;top:${sprite.heart[1]}%">${icon("heartFill")}</span>` : ""}
    ${shelfControls}
    ${hasBall && interactive && !resting && !carryingBall ? action("ball", "roll", "Толкнуть мячик") : ""}
    ${hasBed && interactive && !resting ? action("bed", "moon", "Уложить Луми на лежанку") : ""}
    ${hasLamp && interactive ? action("lamp", "sun", "Вечерний свет", `aria-pressed="${lampOn}"`) : ""}
    ${resting ? `<span class="sleep-sign" aria-hidden="true">${icon("moon")}</span>` : ""}
    ${geometry}
  </figure>`;
}

function portrait(stage) {
  return `<div class="portrait-badge ${stage}" aria-hidden="true">${art(foxSprites[stage].file)}</div>`;
}

function pairMarks(mine, partner, verb) {
  return `<div class="care-line">
    <span class="care-label ${mine ? "done" : "pending"}" data-my-care>${icon(mine ? "check" : "circle")}
      <span>${mine ? "Ты · " + verb : "Ты · ещё нет"}</span></span>
    <span class="care-label ${partner ? "done" : "pending"}">${icon(partner ? "check" : "circle")}
      <span>${partner ? "Партнёр · " + verb : "Партнёр · ещё нет"}</span></span>
  </div>`;
}

const avatarPresets = [
  ["fox", "Рыжее каре"], ["owl", "Кудри и круглые очки"], ["cat", "Длинные тёмные волосы"],
  ["bear", "Кудри и борода"], ["rabbit", "Светлые волосы"], ["raccoon", "Короткая стрижка и тёмные очки"],
];

const samplePhoto = "sample-avatar-photo.webp";
const storyTitle = "Сон для голубя";
const names = { me: "Лина", partner: "Миша" };
const ageLabels = { baby: "Малыш", grown: "Подросший", adult: "Взрослый" };
const dailyQuiz = { title: "Маленькие радости", mode: "На одной волне" };

function avatar(who, context = {}, size = 28) {
  const isMe = who === "me";
  const preset = isMe ? context.myAvatar ?? "fox" : "bear";
  const photo = preset === "upload" ? context.savedPhoto : null;
  const src = preset === "upload" ? photo?.src
    : avatarPresets.some(([id]) => id === preset) ? `${avatarRoot}${preset}.webp` : "";
  const crop = photo ? `class="avatar-cropped" style="left:${photo.left}%;top:${photo.top}%;width:${photo.width}%;height:${photo.height}%"` : "";
  return `<span class="avatar" style="--avatar-size:${size}px" aria-hidden="true">
    ${src ? `<img src="${src}" alt="" ${crop}>` : names[who].slice(0, 1)}</span>`;
}

const homeQuizStates = {
  start: { label: "Начать квиз", target: "quiz_entry", glyph: "" },
  turn: { label: "Твой ход", target: "quiz_play", glyph: "", partner: true },
  wait: { label: "Ждём партнёра", target: "quiz_wait", glyph: "clock" },
  ready: { label: "Результат готов", target: "quiz_reveal", glyph: "check" },
};

function homeQuiz(state, context) {
  const quiz = homeQuizStates[state];
  return `<section class="home-quiz ${state}" data-home-quiz="${state}" aria-label="Квиз дня">
    <button type="button" class="quiz-card" data-target="${quiz.target}">
      <span class="quiz-emblem">${icon("quiz")}</span>
      <span class="quiz-copy"><span class="quiz-kicker">Квиз дня</span>
        <strong class="quiz-topic">${dailyQuiz.title}</strong>
        <span class="quiz-mode">${dailyQuiz.mode}</span>
        <span class="quiz-state">${quiz.glyph ? icon(quiz.glyph) : ""}<span>${quiz.label}</span></span>
        ${quiz.partner ? `<span class="quiz-actor">${avatar("partner", context, 24)}<span>Миша ответил</span></span>` : ""}
      </span><span class="quiz-arrow">${icon("next")}</span>
    </button>
  </section>`;
}

function careMarks(context, mine, partner) {
  const mark = (who, name, stroked) => `<span class="care-person ${stroked ? "done" : "pending"}">
    ${avatar(who, context, 28)}<span>${name}<span class="visually-hidden"> · ${stroked ? "поглажено сегодня" : "ещё без отметки"}</span></span>
    ${icon(stroked ? "check" : "circle")}</span>`;
  return `${mark("me", "Ты", mine)}${mark("partner", names.partner, partner)}`;
}

function sceneStatus({ resting, lampOn, lastStory, afterBall, carryingBall }) {
  const rest = resting ? `<p class="room-status" data-rest-status>${icon("moon")}
    <span>Луми спит на лежанке</span></p>` : "";
  const story = lampOn && lastStory ? `<button type="button" class="last-story" data-target="story_ready">
    ${icon("book")}<span><small>Последняя сказка</small><strong>${storyTitle}</strong></span>${icon("next")}</button>` : "";
  const emptyStory = lampOn && !lastStory && !resting
    ? `<p class="room-status">${icon("book")}<span>Готовая сказка появится здесь и в альбоме.</span></p>` : "";
  const ball = carryingBall ? "Луми несёт мячик" : afterBall ? "Луми принёс мячик обратно" : "";
  return `${rest}<p class="room-status" data-ball-status role="status" ${ball ? "" : "hidden"}>${ball}</p>${story}${emptyStory}`;
}

function activity(context, title, glyph, style, { target, status = "", detail = "", actor = false, tone = "" }) {
  const locked = !target;
  const statusLine = status ? `<small class="activity-status ${tone}">${status}</small>` : "";
  const detailLine = detail ? `<small class="activity-detail">${actor ? avatar("partner", context, 24) : ""}<span>${detail}</span></small>` : "";
  const contents = `<span class="activity-icon">${icon(glyph)}</span>
    <span class="activity-copy"><strong>${title}</strong>${statusLine}${detailLine}</span>
    ${icon(locked ? "lock" : "next")}`;
  return locked ? `<div class="activity ${style} locked">${contents}</div>`
    : `<button class="activity ${style}" type="button" data-target="${target}">${contents}</button>`;
}

const storyCardStates = {
  later: { detail: "В другой день" },
  available: { target: "story_one" },
  turn: { target: "story_two", status: "Твой ход", detail: "Миша ответил на свои вопросы", actor: true, tone: "turn" },
  wait: { target: "story_wait", status: "Ждём партнёра", tone: "wait" },
  generating: { target: "story_generating", status: "Собираем сказку", tone: "wait" },
  ready: { target: "story_ready", status: "Сказка готова", detail: storyTitle, tone: "ready" },
  retry: { target: "story_retry", status: "Можно повторить", tone: "retry" },
};

const dinnerCardStates = {
  later: { detail: "В другой день" },
  available: { target: "dinner_base" },
  turn: { target: "dinner_topping", status: "Твой ход", detail: "Миша собрал тарелку. Приготовь ужин.", actor: true, tone: "turn" },
  wait: { target: "dinner_wait", status: "Ждём партнёра", detail: "Тарелка у Миши", tone: "wait" },
  ready: { target: "dinner_done", status: "Ужин готов", tone: "ready" },
};

function homeActivities(context, { age, story = "later", dinner = "available", walkTurn, lighthouseTurn }) {
  const walk = walkTurn
    ? { target: "walk_next", status: "Твой ход", detail: "Миша выбрал пруд. Проверь огонёк или шорох.", actor: true, tone: "turn" }
    : age !== "baby" ? { target: "walk_start", detail: "После дождя" } : { detail: "Откроется позже" };
  const lighthouse = lighthouseTurn
    ? { target: "lighthouse_pier", status: "Твой ход", detail: "Миша выбрал смотрителя. Реши, как ему помочь.", actor: true, tone: "turn" }
    : age === "adult" ? { target: "lighthouse_chapters", detail: "История у маяка" } : { detail: "Откроется позже" };
  return `<section class="home-activities" aria-labelledby="activities-title">
    <h2 id="activities-title">Занятия вдвоём</h2>
    <div class="activity-list">
      ${activity(context, "Ужин вдвоём", "meal", "dinner", dinnerCardStates[context.dinnerState ?? dinner])}
      ${activity(context, "Сказка на ночь", "book", "story", storyCardStates[context.storyState ?? story])}
      ${activity(context, "Прогулка", "walk", "walk", walk)}
      ${activity(context, "Приключение", "beacon", "beacon", lighthouse)}
    </div></section>`;
}

function growthNotice(age, animate) {
  const grown = age === "grown";
  return `<section class="surface growth-notice" aria-label="Взросление">
    <div class="growth-map ${grown && animate ? "unfolding" : ""}">
      ${grown ? art("walk_map", "", "Бумажная карта с тропами к пруду и саду") : framedRoute(animate)}
    </div>
    <div class="growth-copy"><h3>${grown ? "Луми подрос!" : "Луми стал взрослым"}</h3>
      <p>${grown ? "Луми принёс карту для первой прогулки." : "На старой карте проступила дорога к маяку."}</p></div>
    ${button(grown ? "На прогулку" : "К маяку", grown ? "walk_start" : "lighthouse_chapters", "secondary", "next")}</section>`;
}

function careHint(resting, firstVisit) {
  const label = resting ? "Погладь, чтобы разбудить" : firstVisit ? "Проведи по лисёнку" : "";
  return `<p class="care-hint" ${label ? "" : "hidden"}>${label ? `${icon("swipe")}<span>${label}</span>` : ""}</p>`;
}

function careSummary(mine, completed, woke) {
  const today = mine ? `<span class="care-accepted">${icon("check")}Поглажено сегодня</span>` : "";
  const together = completed ? pill("День заботы", "heart", "positive") : "";
  const wake = woke ? `<span class="care-awake">${icon("sun")}Лисёнок проснулся</span>` : "";
  return `${wake}${today}${together}`;
}

function homeContent(context, {
  quiz = "start", age = "grown", items = [], light = "day", resting = false,
  done = false, partnerDone = true, firstVisit = false, lastStory = false, afterBall = false, carryingBall = false,
  growingFrom = "", souvenirs, story, dinner, walkTurn = false, lighthouseTurn = false,
} = {}) {
  const mine = context.careDone ?? done;
  const isResting = context.resting ?? resting;
  const owned = [...new Set([...items, ...(context.purchased ?? [])])];
  const lampOn = (context.lighting ?? light) === "evening" && owned.includes("star_lamp");
  const lighting = isResting ? "sleep" : lampOn ? "evening" : "day";
  const ballReturned = !isResting && (context.ballReturned ?? afterBall);
  const state = { resting: isResting, lampOn, lastStory, afterBall: ballReturned, carryingBall };
  const shelf = (souvenirs ?? (age === "baby" ? [] : shelfItems(context)))
    .filter(id => context.shelfFlags?.[id] !== false);
  const reveal = growingFrom && !context.skipGrowthAnimation;
  return `${homeQuiz(context.quizState ?? quiz, context)}
    <section class="pet-home-card" aria-labelledby="pet-name">
      ${room(age, { items: owned, souvenirs: shelf, light: lighting, lampOn, mapsToLighthouse: age === "adult",
        resting: isResting, afterBall: ballReturned, carryingBall, growingFrom: reveal ? growingFrom : "", interactive: true })}
      <div class="pet-home-meta">
        <div class="pet-name"><h2 id="pet-name">Луми</h2>${pill(ageLabels[age], "")}
          <button class="icon-button" type="button" data-target="name" aria-label="Изменить имя">${icon("edit")}</button></div>
        ${careHint(isResting, firstVisit && !mine && !context.hasStroked)}
        <div class="care-people" aria-label="Отметки поглаживания" data-care-people data-partner-done="${partnerDone}">${careMarks(context, mine, partnerDone)}</div>
        <div class="care-summary" data-care-summary role="status">${careSummary(mine, mine && partnerDone, context.woke && !isResting)}</div>
        <div class="room-states" data-room-status>${sceneStatus(state)}</div>
      </div>
    </section>
    ${growingFrom ? growthNotice(age, reveal) : ""}
    <nav class="home-shortcuts" aria-label="Разделы домика">
      ${button("Магазин", "shop", "secondary", "shop")}${button("Альбом", "album", "secondary", "album")}
    </nav>
    ${homeActivities(context, { age, story, dinner, walkTurn, lighthouseTurn })}`;
}

function choices(optionList, group, selected = "", multiple = false) {
  const picked = Array.isArray(selected) ? selected : [selected];
  return `<div class="options">${optionList.map(([id, label]) => `<button type="button" class="choice"
    aria-pressed="${picked.includes(id)}" data-choice="${group}" data-value="${id}" ${multiple ? 'data-limit="2"' : ""}>
    <span aria-hidden="true" class="choice-dot ${multiple ? "square" : ""}"></span><span>${label}</span></button>`).join("")}</div>`;
}

function stepbar(count, current) {
  return `<div class="stepbar" aria-hidden="true">${Array.from({ length: count }, (_, index) =>
    `<span class="${index + 1 === current ? "current" : index < current ? "past" : ""}"></span>`).join("")}</div>`;
}

const dinner = {
  bases: [["rye_toast", "Ржаной тост"], ["oat_toast", "Овсяный тост"]],
  ingredients: [["apple", "Яблоко"], ["pear", "Груша"], ["plum", "Слива"]],
  methods: [["skillet", "Подрумянить"], ["oven", "Запечь"], ["warm", "Прогреть"]],
  additions: [["walnut", "Грецкие орехи"], ["oat_crumbs", "Овсяная крошка"], ["honey", "Мёд"]],
  plates: { rye_toast: ["apple", "pear"], oat_toast: ["apple", "plum"] },
  finish: { skillet: "walnut", oven: "oat_crumbs", warm: "honey" },
};

const dinnerResults = {
  rye_toast: {
    skillet: { title: "Тост с орехами", art: "dinner_skillet", wishMet: true,
      presentation: "На румяном ржаном тосте лежат тёплые дольки яблока и груши с грецкими орехами.",
      reaction: "Лисёнок откусил ореховый уголок. От хруста у него дёрнулись оба уха." },
    oven: { title: "Тост под крошкой", art: "dinner_oven", wishMet: true,
      presentation: "На ржаном тосте запекли яблоко и грушу под золотистой овсяной корочкой.",
      reaction: "Корочка щёлкнула под зубами. Лисёнок собрал с тарелки всю хрустящую крошку." },
    warm: { title: "Тост с мёдом",
      presentation: "Тёплый мягкий ржаной тост с яблоком, грушей и тонкой струйкой мёда.",
      reaction: "Лисёнок слизнул мёд с носа и снова потянулся к тосту." },
  },
  oat_toast: {
    skillet: { title: "Сливовый тост", wishMet: true,
      presentation: "На овсяном тосте подрумянились яблоко и слива. Сверху рассыпаны грецкие орехи.",
      reaction: "Лисёнок услышал хруст ореха и развернул тост самым румяным боком к себе." },
    oven: { title: "Слива под крошкой", wishMet: true,
      presentation: "На овсяном тосте запекли сливу и яблоко. По краям под овсяной крошкой выступил сливовый сок.",
      reaction: "Лисёнок отломил хрустящий край, а потом добрался до тёплой сливовой серединки." },
    warm: { title: "Сливовый тост с мёдом",
      presentation: "На мягком овсяном тосте лежат прогретые яблоко и слива с каплями мёда.",
      reaction: "Лисёнок облизнулся от сливовой кислинки и доел тост маленькими кусочками." },
  },
};

function dinnerSlots(base, ingredients) {
  const slot = (options, id, empty) => `<span class="ingredient ${id ? `filled ${id}` : ""}">
    <i aria-hidden="true"></i>${options.find(([key]) => key === id)?.[1] ?? empty}</span>`;
  return `${slot(dinner.bases, base, "Основа")}${slot(dinner.ingredients, ingredients[0], "Ингредиент")}
    ${slot(dinner.ingredients, ingredients[1], "Ингредиент")}`;
}

function dinnerPieces(base, ingredients) {
  return `<i aria-hidden="true" class="bread ${base}"></i>${[ingredients[0], ingredients[1]].map(id =>
    `<i aria-hidden="true" class="fruit ${id ?? "empty"}"></i>`).join("")}`;
}

function plate(base, ingredients, file = "dinner_plate") {
  return `<div class="plate ${base ? "build" : "serve"}">
    <span class="plate-image">${art(file)}${base ? `<span class="plate-pieces" data-plate-pieces>${dinnerPieces(base, ingredients)}</span>` : ""}</span>
    ${base ? `<div class="ingredient-row" data-ingredients>${dinnerSlots(base, ingredients)}</div>` : ""}
  </div>`;
}

function dinnerByline(who, context, label) {
  return `<p class="player-line">${avatar(who, context)}<span>${label}</span></p>`;
}

function dinnerWish() {
  return `<p class="dinner-wish">${icon("heart")}<span>Хочется хрустящего!</span></p>`;
}

const placeOptions = [
  ["place", "Где начинается сказка?", ["В лунной пекарне", "В трамвае без рельсов"]],
  ["visitor", "Кто неожиданно появляется?", ["Голубь в галстуке", "Выдра с дипломатом"]],
  ["object", "Какой странный предмет пригодится?", ["Чайник с перемоткой", "Ложка, умеющая свистеть"]],
];
const heroOptions = [
  ["hero", "Кто главный герой?", ["Кот Григорий", "Лисёнок с важным блокнотом"]],
  ["trouble", "Какую смешную проблему надо решить?", ["Кто-то потерял сон", "Эхо разговаривает первым"]],
  ["finale", "Каким должен быть финал?", ["Все устроят общий тихий час", "Соседи устроят парад тапочек"]],
];

const storyParagraphs = [
  "В лунной пекарне кот Григорий дежурил по четвергам. Пока тесто поднималось, он протирал витрину и считал кратеры за окном. До первой партии оставалось ровно столько времени, сколько нужно, чтобы выпить чай и спросить у чайника, почему на нём целых две кнопки.",
  "В дверь постучали. На пороге стоял голубь в галстуке. Он представился Семёном, вежливо отряхнул крылья и признался, что потерял свой сон. Во сне он плыл на корабле из сухарика и почти доплыл до острова, где всем выдают по второй подушке. Тут его разбудил будильник. С тех пор Семён боялся даже моргать. Вдруг пропустит продолжение?",
  "Григорий вспомнил вторую кнопку. На ней была нарисована стрелка назад. Он налил в чайник воды, поставил рядом пустое блюдце и нажал. Чайник щёлкнул. Часы над прилавком отмотали минуту, потом ещё одну. Из носика выплыло крошечное облако, пахнущее сухарями и морем. Семён снял галстук, сложил его вчетверо и устроился на нём у витрины. Облако опустилось ему на крыло.",
  "Пекарня уже открылась, и в очереди ждали за булочками. Григорий хотел объяснить, что произошло, но даже покупательница, которая пришла за самым крепким кофе, вдруг зевнула и присела на мешок с мукой. Кот убавил огонь в печи, повесил на дверь табличку «Откроемся, когда проснёмся» и улёгся под кассой. Через минуту в пекарне слышалось только, как сопит очередь.",
  "К утру Семён доплыл до острова и вернулся с двумя подушками. Одну он оставил Григорию. На другой мукой кто-то написал «Тихий час по четвергам». Григорий сразу повесил её на дверь. Потом они наконец выпили чай, а первая партия булочек получилась такой пышной, будто тоже успела выспаться.",
];

function storyTurn(turn, fields) {
  return `${sectionHead("Странный посетитель", "Кто-то стучит в дверь среди ночи с необычной просьбой.")}
    <div class="hstack spread">${pill("Твой ход · " + turn + " из 2", "book", "status")}</div>
    <section class="surface">
      ${fields.map(([id, title, ideas], index) => `<div class="field">
        <label for="story-${id}">${title}</label>
        <textarea id="story-${id}" data-story-field="${id}" rows="1" maxlength="160" placeholder="Свой ответ">${index === 0 ? ideas[0] : ""}</textarea>
        <div class="suggestions" aria-label="Идеи">${ideas.map(idea => `<button type="button" class="suggestion"
          data-idea-for="${id}">${idea}</button>`).join("")}</div>
      </div>`).join("")}
      <p class="caption">До 160 символов в каждом ответе.</p>
      ${button("Отправить 3 ответа", "", "primary block", "", `data-story-send="${turn}"`)}
    </section>`;
}

function homeVariant(label, options, notes) {
  return {
    group: "home", label, title: "Домик", balance: 180, dock: "home", notes,
    content: context => homeContent(context, options),
  };
}

const screens = {
  home: {
    group: "home", label: "Домик · квиз можно начать", title: "Домик", balance: 420, dock: "home",
    notes: ["Квиз — первый блок экрана. Свежая доступная тема берётся из home.offers. Карточка целиком открывает квиз.",
      "Проведите по лисёнку в любом направлении, чтобы увидеть отметку. Магазин, альбом и занятия доступны при прокрутке."],
    content: context => homeContent(context, { age: "grown", firstVisit: true }),
  },
  home_turn: {
    group: "home", label: "Домик · твой ход в квизе", title: "Домик", balance: 180, dock: "home",
    notes: ["Продолжайте по round_id. Покажите аватар партнёра рядом с его принятым ходом, без раскрытия ответов."],
    content: context => homeContent(context, { quiz: "turn", age: "grown", story: "turn" }),
  },
  home_wait: {
    group: "home", label: "Домик · ждём партнёра", title: "Домик", balance: 180, dock: "home",
    notes: ["Пока текущий квиз открыт и ход у партнёра, карточка показывает этот раунд и после смены игрового дня."],
    content: context => homeContent(context, { quiz: "wait", age: "grown", done: true, partnerDone: false }),
  },
  home_ready: {
    group: "home", label: "Домик · результат готов", title: "Домик", balance: 180, dock: "home",
    notes: ["Откройте готовый раунд. Если поверх нового предложения держите результат предыдущего, сохраните отметку просмотра локально для пары и round_id."],
    content: context => homeContent(context, { quiz: "ready", age: "grown", done: true }),
  },
  home_story_available: homeVariant("Домик · начать сказку", { story: "available", dinner: "later" },
    ["Открывайте сегодняшнее предложение сказки из home.offers. Если уже есть раунд, открывайте его по round_id."]),
  home_story_wait: homeVariant("Домик · сказка ждёт партнёра", { story: "wait", dinner: "later" },
    ["Сохранённый первый блок ждёт партнёра по прежнему round_id, в том числе после полуночи."]),
  home_story_generating: homeVariant("Домик · собираем сказку", { story: "generating", dinner: "later" },
    ["Статус generating виден в карточке занятия. Из неё открывается состояние этого же раунда."]),
  home_story_ready: homeVariant("Домик · сказка готова", { story: "ready" },
    ["Карточка ведёт к тому же сохранённому тексту, что запись альбома и ссылка у светильника."]),
  home_story_retry: homeVariant("Домик · повторить сказку", { story: "retry" },
    ["При generation_failed карточка ведёт к повтору из сохранённых ответов. Проверьте can_retry_generation."]),
  home_activity_turns: homeVariant("Домик · твой ход в ужине и прогулке", { dinner: "turn", walkTurn: true, souvenirs: ["star_garland"] },
    ["Имя и портрет показывают, кто уже сходил. Подпись говорит, какое решение ждёт текущего игрока."]),
  home_lighthouse_turn: homeVariant("Домик · твой ход у маяка", { age: "adult", lighthouseTurn: true, souvenirs: ["map_fragment", "glowing_shell"] },
    ["Открывайте текущую главу по раунду. Подпись зависит от уже принятого выбора партнёра."]),
  home_care_new_day: homeVariant("Домик · новый игровой день", { partnerDone: false },
    ["Дневные отметки обновились по home.day. Уже знакомый с жестом игрок видит две незаполненные отметки."]),
  home_furnished: {
    group: "home", label: "Светлый домик · предметы", title: "Домик", balance: 240, dock: "home",
    notes: ["Мяч, лежанка и светильник действуют прямо в сцене. Нажмите на значок над предметом.",
      "Мяч откатывается, лисёнок подбегает, поднимает его к мордочке и приносит обратно."],
    content: context => homeContent(context, { items: roomItems, lastStory: true }),
  },
  home_ball_returned: {
    group: "home", label: "Мячик · лисёнок принёс обратно", title: "Домик", balance: 240, dock: "home",
    notes: ["Конечный кадр возвращает мяч у края ковра. Нажатие запускает новый цикл игры."],
    content: context => homeContent(context, { items: roomItems, lastStory: true, afterBall: true }),
  },
  home_ball_carry: {
    group: "home", label: "Мячик · лисёнок несёт обратно", title: "Домик", balance: 240, dock: "home",
    notes: ["Промежуточный кадр. Мяч привязан к мордочке и движется вместе с лисёнком до возвращения на ковёр."],
    content: context => homeContent(context, { items: roomItems, lastStory: true, carryingBall: true }),
  },
  home_evening: {
    group: "home", label: "Вечерний домик · светильник", title: "Домик", balance: 240, dock: "home",
    notes: ["Светильник включается локально. Кнопка «Последняя сказка» появляется рядом со сценой при наличии home.last_story."],
    content: context => homeContent(context, { items: roomItems, light: "evening", lastStory: true }),
  },
  home_evening_empty: {
    group: "home", label: "Светильник · сказок ещё нет", title: "Домик", balance: 240, dock: "home",
    notes: ["До первой готовой сказки оставьте подсказку о месте записи. Готовый текст открывается по round_id."],
    content: context => homeContent(context, { items: roomItems, light: "evening" }),
  },
  home_sleep: {
    group: "home", label: "Спящий домик · общий отдых", title: "Домик", balance: 240, dock: "home",
    notes: ["Оба видят состояние home.resting. По аватару рядом с отметкой видно, кто уже погладил питомца.",
      "Поглаживание будит лисёнка, даже если дневная отметка уже засчитана."],
    content: context => homeContent(context, { items: roomItems, light: "evening", resting: true, done: true, lastStory: true }),
  },
  unpaired: {
    group: "home", label: "Домик · без пары", title: "Домик", root: true,
    notes: ["Вход в существующее приглашение по имени FMLBot. Общий домик появляется после подтверждения пары."],
    content: () => `${portrait("egg")}<section class="surface sand status-panel">
      <h2>Домик для двоих</h2><p class="lead">Подключи партнёра, чтобы завести общего лисёнка.</p>
      ${button("Пригласить по имени", "pair_invite", "primary block", "pair")}</section>`,
  },
  pair_invite: {
    group: "home", label: "Подключение партнёра", title: "Приглашение", back: "unpaired",
    notes: ["Макет существующей формы приглашения. Отправка в HTML показывает следующий экран на демонстрационных данных."],
    content: () => `<form class="surface" data-pair-invite>
      <h2>Пригласи партнёра</h2>
      <div class="field"><label for="partner-name">Имя партнёра в FMLBot</label>
        <input id="partner-name" name="partner" type="text" placeholder="Например, Миша" required></div>
      <button class="button primary block" type="submit"><span>Отправить приглашение</span></button></form>`,
  },
  pair_invite_sent: {
    group: "home", label: "Приглашение отправлено", title: "Приглашение", back: "unpaired",
    notes: ["После принятия приглашения текущая пара увидит состояние «Пара связана · первое яйцо»."],
    content: () => statusPanel("Приглашение отправлено", "Когда партнёр его примет, вы сможете завести лисёнка.",
      "clock", button("В домик", "unpaired", "secondary block")),
  },
  empty: {
    group: "home", label: "Пара связана · первое яйцо", title: "Домик", root: true,
    notes: ["В empty у пары ещё нет питомца. Кнопка создаёт яйцо для обоих."],
    content: () => `${portrait("egg")}<section class="surface sand"><h2>Всё начнётся с яйца</h2>
      <p>Согрейте его вдвоём.</p>${button("Завести питомца", "egg", "primary block", "heart")}</section>`,
  },
  egg: {
    group: "home", label: "Яйцо · согреть", title: "Наш питомец",
    notes: ["Каждый участник согревает один раз. Два вклада могут быть в разные дни.",
      "После первого вклада замените кнопку на отметку ожидания второго. До вылупления карточки ухода и роста скрыты."],
    content: () => `${room("egg")}
      <section class="surface sand">
        <div class="hstack spread"><h2>Согрейте яйцо</h2>${pill("1 из 2", "heart")}</div>
        ${pairMarks(false, true, "согрето")}
        ${button("Согреть яйцо", "hatch", "primary block", "heart")}
      </section>`,
  },
  egg_wait: {
    group: "home", label: "Яйцо · ждём партнёра", title: "Наш питомец",
    notes: ["Текущий участник уже согрел яйцо. Повторное согревание закрыто, вклад партнёра можно сделать в другой день."],
    content: () => `${room("egg")}
      <section class="surface sand"><div class="hstack spread"><h2>Тепло от тебя есть</h2>${pill("1 из 2", "heart")}</div>
        ${pairMarks(true, false, "готово")}<p class="caption">Теперь яйцо ждёт тепла партнёра.</p>
      </section>`,
  },
  hatch: {
    group: "home", label: "Яйцо · вылупление", title: "Наш питомец",
    notes: ["Показ сохранён отдельно для каждого участника. В конце эффекта отметьте hatch-seen.",
      "В режиме уменьшенного движения сразу покажите малыша и короткое приветствие."],
    content: () => `${room("egg")}
      <section class="surface sand">
        <h2>Яйцо согрето</h2><p class="lead">Ваш лисёнок готов вылупиться.</p>
        ${button("Посмотреть вылупление", "", "primary block", "spark", "data-hatch")}
      </section>`,
  },
  name: {
    group: "home", label: "Имя лисёнка", title: "Наш питомец",
    notes: ["Один питомец и одно имя на пару. Подпишите клавиатурную кнопку «Готово» и подтвердите сохранение ответом сервера."],
    content: () => `${room("baby")}<section class="surface">
      <h2>Как зовут лисёнка?</h2><div class="field"><label for="pet-name-input">Общее имя</label>
      <textarea id="pet-name-input" rows="1" maxlength="40">Луми</textarea></div>
      ${button("Сохранить", "home_baby", "primary block")}
    </section>`,
  },
  growth: {
    group: "home", label: "Взросление · карта для прогулки", title: "Домик", balance: 240, dock: "home", growth: true,
    notes: ["Общая опора остаётся на месте. Появляется бумажная карта для первой прогулки.",
      "Ключ показа — пара, питомец, age и occurred_at. С уменьшенным движением сразу виден результат."],
    content: context => homeContent(context, { growingFrom: "baby", age: "grown", done: true, souvenirs: [] }),
  },
  adult_growth: {
    group: "home", label: "Взросление · дорога к маяку", title: "Домик", balance: 240, dock: "home", growth: true,
    notes: ["На старой карте проступает дорога. Если карта выставлена, на ней остаётся виден новый маршрут.",
      "Ярлык ведёт в «Историю у маяка», когда предложение доступно."],
    content: context => homeContent(context, { items: roomItems, growingFrom: "grown", age: "adult", done: true, lastStory: true, souvenirs: ["map_fragment", "glowing_shell"] }),
  },
  home_baby: {
    group: "home", label: "Домик · малыш", title: "Домик", balance: 40, dock: "home",
    notes: ["У малыша прогулка и приключение видны в «Занятиях вдвоём» со статусом «Откроется позже»."],
    content: context => homeContent(context, { age: "baby", firstVisit: true }),
  },
  room_plan: {
    group: "home", label: "Схема слоёв домика", title: "Схема сцены",
    notes: ["Рисунок «Домик» занимает всю карточку, вёрстка сохраняет соотношение 1106:800.",
      "Точки и опора прозрачного кадра заданы в layout.json. Для предметов и питомца применяйте BoxFit.contain."],
    content: () => `${room("grown", { diagram: true, items: roomItems, souvenirs: ["map_fragment", "glowing_shell"] })}
      <section class="surface geometry-key">
        <h2>Точки привязки</h2>
        <p><b>1</b> Лапы и гнездо · 48% × 85,7%</p>
        <p><b>2</b> Три места полки · высота 43,6%</p>
        <p><b>3</b> Мяч · 22,5% × 88,7%</p>
        <p class="caption">Комната → полка → тень → лежанка → лисёнок → мяч → реакция.</p>
      </section>`,
  },
  stale: {
    group: "home", label: "Данные устарели", title: "Наш питомец",
    notes: ["При 409 запросите свежий домик. Для ошибки раунда перечитайте его состояние. Если ход оказался принятым, покажите актуальное ожидание или итог."],
    content: () => statusPanel("Состояние изменилось", "Обновите домик, чтобы увидеть доступные ходы.",
      "reload", button("Обновить", "home", "primary block"), "alert"),
  },
  dinner_base: {
    group: "dinner", label: "Ход 1 · собрать основу", title: "Ужин вдвоём",
    notes: ["Форма v3 использует bases, ingredients и plate_options из dinner.compose. Для старых начатых ужинов сохраняется форма соответствующего варианта.",
      "Кнопка активна при допустимой основе и двух разных ингредиентах."],
    content: context => `${stepbar(2, 1)}
      ${sectionHead("Собери тарелку", "Ход 1 из 2")}
      <section class="surface dinner-form">
        ${dinnerWish()}
        ${plate(context.dinnerBase ?? "rye_toast", context.dinnerIngredients ?? ["apple"])}
        <h3>Основа</h3>${choices(dinner.bases, "dinner-base", context.dinnerBase ?? "rye_toast")}
        <h3>Два ингредиента</h3>${choices(dinner.ingredients, "dinner-ingredients", context.dinnerIngredients ?? ["apple"], true)}
        <p class="caption" role="status" data-dinner-hint>Для ржаного тоста подойдут яблоко и груша.</p>
        ${button("Передать тарелку", "", "primary block", "", 'data-dinner="base" disabled')}
      </section>`,
  },
  dinner_topping: {
    group: "dinner", label: "Ход 2 · довести блюдо", title: "Ужин вдвоём",
    notes: ["Покажите сохранённую тарелку партнёра, затем способы приготовления и добавки для выбранного способа из finish_options.",
      "Пожелание показывайте при наличии wish. После ошибки сохраните выбор."],
    content: context => `${stepbar(2, 2)}
      ${sectionHead("Приготовь ужин", "Ход 2 из 2")}
      <section class="surface dinner-form">
        ${dinnerByline("partner", context, "Миша собрал основу")}
        ${dinnerWish()}
        ${plate(context.dinnerBase ?? "rye_toast", context.dinnerIngredients ?? ["apple", "pear"])}
        <h3>Как приготовить?</h3>${choices(dinner.methods, "dinner-method", "skillet")}
        <h3>Добавка</h3><div data-dinner-additions>${choices([dinner.additions[0]], "dinner-addition", "walnut")}</div>
        ${button("Подать ужин", "", "primary block", "", 'data-dinner="finish"')}
      </section>`,
  },
  dinner_wait: {
    group: "dinner", label: "Основа передана", title: "Ужин вдвоём",
    notes: ["У первого участника ход принят и начислены 10 ★. До конца дня партнёр может добавить последний ингредиент."],
    content: context => `<section class="surface">
      ${plate(context.dinnerBase ?? "rye_toast", context.dinnerIngredients ?? ["apple", "pear"])}
      <h2>Тарелка у партнёра</h2>${dinnerByline("partner", context, "Миша доведёт блюдо")}
      ${button("В домик", "home", "secondary block")}</section>`,
  },
  dinner_done: {
    group: "dinner", label: "Ужин готов", title: "Ужин вдвоём",
    notes: ["Покажите серверные title, presentation и reaction из compose.result. Значок пожелания появляется при wish_met: true.",
      "Иллюстрации двух пробных результатов привязаны к их ID. Для новых результатов подойдёт общий образ тарелки."],
    content: context => {
      const base = context.dinnerBase ?? "rye_toast";
      const method = context.dinnerResult ?? "skillet";
      const dish = dinnerResults[base][method];
      const addition = dinner.additions.find(([id]) => id === dinner.finish[method])[1];
      return `<section class="surface dinner-result">
        ${dish.art ? plate(null, [], dish.art) : plate(base, dinner.plates[base])}
        <div class="hstack">${pill("Ужин готов", "check", "positive")}
          ${dish.wishMet ? pill("Пожелание исполнено", "heart", "neutral") : ""}</div>
        ${dish.art ? "" : `<p class="caption">Добавка · ${addition}</p>`}
        <h2>${dish.title}</h2><p>${dish.presentation}</p>
        <div class="dinner-reaction">${portrait("baby")}<p>${dish.reaction}</p></div>
        ${button("В домик", "home", "secondary block")}</section>`;
    },
  },
  dinner_oven: {
    group: "dinner", label: "Ужин готов · тост под крошкой", title: "Ужин вдвоём",
    notes: ["Альтернативный финал orchard_toast_v3. Оба партнёра видят одну и ту же подачу и реакцию."],
    content: context => screens.dinner_done.content({ ...context, dinnerBase: "rye_toast", dinnerResult: "oven" }),
  },
  dinner_honey: {
    group: "dinner", label: "Ужин готов · тост с мёдом", title: "Ужин вдвоём",
    notes: ["Мягкий тост с обычной реакцией лисёнка и схемой тарелки. Готовый финал берётся из compose.result."],
    content: context => screens.dinner_done.content({ ...context, dinnerBase: "rye_toast", dinnerResult: "warm" }),
  },
  story_one: {
    group: "story", label: "Первый блок", title: "Сказка на ночь",
    notes: ["Три поля текущего блока на одном экране. Готовая идея заполняет поле, её можно отредактировать.",
      "Отправляйте три ответа вместе. Партнёр увидит свой блок после принятия первого."],
    content: () => storyTurn(1, placeOptions),
  },
  story_two: {
    group: "story", label: "Второй блок", title: "Сказка на ночь",
    notes: ["Участник видит свои три карточки и общую завязку. Ответы партнёра до готовности остаются скрытыми.",
      "Отправка запускает генерацию. Начатая сказка сохраняется после полуночи."],
    content: () => storyTurn(2, heroOptions),
  },
  story_wait: {
    group: "story", label: "Ожидание партнёра", title: "Сказка на ночь",
    notes: ["Первый ход принят. Можно вернуться в домик и открыть эту же сказку позже. Первый участник может видеть свои ответы."],
    content: context => `<section class="surface story-status wait">
      <div class="story-emblem">${icon("book")}</div>
      <h2>Ждём партнёра</h2><p class="lead">Твои ответы сохранены. Сказку можно закончить в другой день.</p>
      <div class="story-players">${dinnerByline("me", context, "Ты · ответы отправлены")}
        ${dinnerByline("partner", context, "Миша · отвечает следующим")}</div>
      ${button("В домик", "home", "secondary block")}</section>`,
  },
  story_generating: {
    group: "story", label: "Генерация", title: "Сказка на ночь",
    notes: ["Статус generating. Обновляйте состояние по GET /pet/{id}/rounds/{round_id}, пока экран открыт.",
      "Оба хода приняты. Вернувшись в домик, можно продолжить пользоваться приложением."],
    content: () => `<section class="surface story-status generating">
      <div class="story-emblem">${icon("book")}${icon("spark")}</div>
      <div role="status"><h2>Собираем сказку</h2><p class="lead">Оба хода сохранены. Готовая сказка появится в альбоме.</p></div>
      ${button("В домик", "home", "secondary block")}</section>`,
  },
  story_ready: {
    group: "story", label: "Готовая сказка", title: "Сказка на ночь",
    notes: ["В ready показывайте один и тот же сохранённый текст обоим. Раскройте оба блока ответов при желании.",
      "Повторный вход открывает запись альбома, связанную с round_id."],
    content: () => `<section class="surface story-reader">
      <div class="reader-title">${icon("book")}<h2>${storyTitle}</h2>${pill("В альбоме", "check", "positive")}</div>
      <div class="story-text">${storyParagraphs.map(paragraph => `<p>${paragraph}</p>`).join("")}</div>
    </section>${button("Открыть альбом", "album", "secondary block", "album")}`,
  },
  story_retry: {
    group: "story", label: "Сбой · повторить", title: "Сказка на ночь",
    notes: ["В generation_failed доступность кнопки определяет can_retry_generation. Повтор использует оба сохранённых блока.",
      "Награда за уже принятые ходы не начисляется повторно."],
    content: () => statusPanel("Сказку пока не собрать", "Оба хода сохранены. Попробуйте собрать сказку ещё раз.",
      "reload", button("Повторить генерацию", "", "primary block", "", "data-story-retry"), "alert"),
  },
};

const quizCards = [
  { prompt: "Что бы ты принёс домой с барахолки?", options: [["lamp", "Лампу-утку"], ["clock", "Часы с кукушкой"], ["painting", "Портрет чужого кота"]] },
  { prompt: "Какой завтрак победит в выходной?", options: [["sweet", "Блинчики"], ["salty", "Горячие тосты"], ["late", "Кофе и снова спать"]] },
  { prompt: "Чем займёшься в дождь?", options: [["window", "Буду смотреть в окно"], ["walk", "Выйду под зонт"], ["book", "Открою книгу"]] },
  { prompt: "Что первым окажется в чемодане?", options: [["snack", "Перекус"], ["shoes", "Удобная обувь"], ["camera", "Камера"]] },
  { prompt: "Какой звук поднимает тебе настроение?", options: [["laugh", "Смех"], ["music", "Любимая песня"], ["leaves", "Шум листьев"]] },
];

function quizTurn(context, skipped = false, guessing = false) {
  const index = context.quizIndex ?? (skipped ? 1 : 0);
  const card = quizCards[index];
  const isLast = index === quizCards.length - 1;
  return `${stepbar(quizCards.length, index + 1)}
    <div class="hstack spread"><strong class="mini-label">Вопрос ${index + 1} из ${quizCards.length}</strong>
    ${skipped || context.justSkipped ? pill("Вопрос пропущен", "check", "neutral") : ""}</div>
    <section class="surface">
      <h2>${card.prompt}</h2>
      ${guessing ? "<h3>Твой ответ</h3>" : ""}
      ${choices(card.options, "quiz", index === 0 ? card.options[0][0] : "")}
      ${guessing ? `<h3>Твоя догадка</h3>${choices(card.options, "quiz-guess", index === 0 ? card.options[1][0] : "")}` : ""}
      ${button(isLast ? "Отправить ответы" : "Дальше", "", "primary block", "", `data-quiz-next="${index}" ${index === 0 ? "" : "disabled"}`)}
      ${button("Пропустить", "", "text block", "", `data-quiz-skip="${index}"`)}
    </section>`;
}

function compareCard(context, prompt, myAnswer, partnerAnswer, mark) {
  const answer = (who, label, text) => `<div class="quiz-answer">${avatar(who, context, 32)}<p><strong>${label}</strong><br>${text}</p></div>`;
  return `<section class="surface">
    <h3>${prompt}</h3>
    ${mark ? pill(mark, mark === "Совпали" ? "check" : "circle", mark === "Совпали" ? "positive" : "neutral") : ""}
    <div class="answers-pair">${answer("me", "Ты", myAnswer)}${answer("partner", names.partner, partnerAnswer)}</div>
  </section>`;
}

const walkPlaces = {
  pond: { label: "К пруду", scene: "У воды мигает огонёк, а в камышах кто-то шуршит.", art: "walk_pond" },
  garden: { label: "В старый сад", scene: "Под скамейкой мелькает свет, а за яблоней шуршит ветка.", art: "walk_garden" },
};

const walkFinds = {
  "pond|light": ["glowing_shell", "Светящаяся ракушка", "Лисёнок поддел лапой ракушку. Она зажглась мягким светом и отразилась в воде."],
  "pond|rustle": ["paper_boat", "Кораблик в камышах", "В камышах застрял бумажный кораблик. Лисёнок вытащил его за уголок."],
  "garden|light": ["tiny_lantern", "Огонёк под скамейкой", "Под старой скамейкой нашёлся крошечный фонарь. Он ещё хранил тепло."],
  "garden|rustle": ["wind_bell", "Колокольчик на ветке", "Яблоня качала тонкую ветку, а на ней тихонько звенел колокольчик."],
};

function chapterArt(position, alt = "") {
  return art("lighthouse_bay", "large-art", alt, `style="object-position:${position}% 50%"`);
}

const chapters = {
  lighthouse_coast: {
    title: "Дорога к берегу", chapter: 1, pan: 0, preview: "water",
    scene: "На старой карте проступили две тропы к маяку.",
    first: ["Какую дорогу выбрать?", [["water", "Вдоль воды"], ["village", "Через посёлок"]]],
    second: {
      water: ["Какую примету проверить у воды?", [["rocks", "Следы на камнях"], ["flags", "Флажки на шесте"]]],
      village: ["У кого расспросить в посёлке?", [["baker", "У пекаря"], ["gardener", "У садовницы"]]],
    },
  },
  lighthouse_pier: {
    title: "Встреча у пристани", chapter: 2, pan: 50, preview: "keeper",
    scene: "У пристани встретились смотритель маяка и лодочник.",
    first: ["Кому помочь?", [["keeper", "Смотрителю"], ["boatman", "Лодочнику"]]],
    second: {
      keeper: ["Как лисёнок поможет смотрителю?", [["lamp", "Принесёт запасную лампу"], ["lens", "Протрёт линзу"]]],
      boatman: ["Как лисёнок поможет лодочнику?", [["rope", "Принесёт верёвку"], ["oar", "Найдёт весло"]]],
    },
  },
  lighthouse_tower: {
    title: "Свет в окне", chapter: 3, pan: 100, preview: "keeper",
    scene: "В окне башни уже видна первая полоска света.",
    first: ["С кем подняться к башне?", [["keeper", "Со смотрителем"], ["boatman", "С лодочником"]]],
    second: {
      keeper: ["Где встретить рассвет со смотрителем?", [["balcony", "На балконе"], ["shore", "У воды"]]],
      boatman: ["Где лодочник устроит остановку?", [["balcony", "На балконе"], ["shore", "У воды"]]],
    },
  },
};

function chapterTurn(key, context) {
  const chapter = chapters[key];
  const firstPick = context.firstChoice?.[key];
  const demoSecond = key === "lighthouse_tower" && !context.enteredChapter;
  const second = demoSecond || !!firstPick;
  const path = firstPick ?? chapter.preview;
  const [question, options] = second ? chapter.second[path] : chapter.first;
  const picked = second ? chapter.first[1].find(([value]) => value === path)[1] : null;
  return `${sectionHead(chapter.title, "Глава " + chapter.chapter + " из 3")}
    ${chapterArt(chapter.pan)}
    <section class="surface">
      <div class="hstack">${pill("Твой ход · " + (second ? 2 : 1) + " из 2", "map", "status")}</div>
      <p>${chapter.scene}</p>
      ${picked ? dinnerByline("partner", context, `Миша выбрал · ${picked}`) : ""}
      <h3>${question}</h3>${choices(options, "chapter", options[0][0])}
      ${button(second && chapter.chapter === 3 ? "Встретить рассвет" : "Отправить ход", "",
        "primary block", "", `data-chapter="${key}" data-turn="${second ? 2 : 1}"`)}
    </section>`;
}

const shopItems = {
  ball: ["Мячик", 120, "Толкните мячик. Луми догонит его и принесёт обратно."],
  bed: ["Лежанка", 200, "Уложите Луми. Партнёр увидит, что лисёнок отдыхает."],
  star_lamp: ["Звёздный светильник", 320, "Включите вечерний свет и откройте последнюю сказку у полки."],
};

const memories = {
  map_fragment: ["Кусочек старой карты", "После дождя", "Луми принёс с прогулки клочок карты. На нём видна линия берега."],
  glowing_shell: ["Светящаяся ракушка", "После дождя", walkFinds["pond|light"][2]],
  paper_boat: ["Бумажный кораблик", "После дождя", walkFinds["pond|rustle"][2]],
  tiny_lantern: ["Крошечный фонарик", "После дождя", walkFinds["garden|light"][2]],
  wind_bell: ["Колокольчик", "После дождя", walkFinds["garden|rustle"][2]],
  glass_light: ["Стеклянный огонёк", "История у маяка", "На балконе смотритель протянул Луми стеклянный огонёк. В нём отразилось море."],
  boat_coin: ["Лодочная монета", "История у маяка", "Лодочник поднялся к маяку и оставил старую монету на перилах."],
  star_garland: ["Гирлянда из двух звёзд", "На одной волне", "Две звезды напоминают о раунде, где совпало как минимум четыре ответа."],
};

const initialShelf = ["map_fragment", "glowing_shell", "glass_light"];

function shelfItems(context) {
  return Object.keys(memories).filter(id => context.shelfFlags?.[id] ?? initialShelf.includes(id));
}

function objectHero(file, openDetails = false) {
  return openDetails
    ? `<button type="button" class="object-hero" data-prop="${file}" aria-label="Открыть карточку находки">${art(file)}</button>`
    : `<div class="object-hero">${art(file)}</div>`;
}

function propCard(id, label) {
  return `<button class="prop-card" type="button" data-prop="${id}">${art(id)}<span>${label}</span></button>`;
}

Object.assign(screens, {
  quiz_entry: {
    group: "quiz", label: "Вход в квиз дня", title: "Квиз дня",
    notes: ["Тему и режим покажите до старта. В обычном раунде пять карточек, набор фиксируется при старте.",
      "Если уже есть открытый раунд, основное действие «Продолжить квиз» ведёт в него."],
    content: () => `${portrait("baby")}
      <section class="surface">
        ${pill(dailyQuiz.mode, "heart", "status")}<h2>${dailyQuiz.title}</h2>
        <p class="lead">Ответьте каждый за себя. Потом сравните выбор.</p>
        <p class="caption">5 вопросов · можно пропускать</p>
        ${button("Начать квиз", "", "primary block", "quiz", "data-quiz-start")}
      </section>
      <section class="surface">
        <h3>Колоды</h3>
        ${tile("Близость и доверие", "18+ · Откроется позже", "lock", "quiz_locked")}
      </section>`,
  },
  quiz_play: {
    group: "quiz", label: "Прохождение", title: "Квиз дня",
    notes: ["Один вопрос на экран, прогресс с видимым счётчиком. В конце участник отправляет весь набор.",
      "Для «Угадай мой выбор» добавьте к карточке вторую такую же группу для догадки."],
    content: context => quizTurn(context),
  },
  quiz_skip: {
    group: "quiz", label: "Личный пропуск", title: "Квиз дня",
    notes: ["«Пропустить» сразу открывает следующий вопрос и ставит skipped в личном ходе.",
      "Партнёр получает полный набор. Односторонний ответ остаётся скрытым после раскрытия."],
    content: context => quizTurn(context, true),
  },
  quiz_submit: {
    group: "quiz", label: "Отправка после пропуска", title: "Квиз дня",
    notes: ["Если пропущен последний вопрос, оставьте явную отправку всего личного блока."],
    content: () => statusPanel("Твоя часть готова", "Можно отправить ответы партнёру.", "check",
      button("Отправить ответы", "", "primary block", "", "data-quiz-submit")),
  },
  quiz_wait: {
    group: "quiz", label: "Ожидание ответов", title: "Квиз дня",
    notes: ["В ожидании показывайте статус и личные ответы. Смена игрового дня сохраняет начатый квиз.",
      "Второй участник видит полный набор вопросов без ответов и пропусков партнёра."],
    content: () => statusPanel("Твои ответы сохранены", "Сравнение откроется, когда партнёр закончит квиз.",
      "clock", button("В домик", "home", "secondary block")),
  },
  quiz_reveal: {
    group: "quiz", label: "Раскрытие ответов", title: "Квиз дня",
    notes: ["Используйте result.quiz.matches и compared. Сравнивайте только карточки из result.quiz.cards.",
      "Если compared = 0, показывайте «Нет вопросов с двумя ответами». Совместное дело засчитано."],
    content: context => `<section class="surface success quiz-result">
      <div class="pair-mini">${avatar("me", context, 38)}${avatar("partner", context, 38)}</div>
      ${pill("На одной волне", "heart", "positive")}<h2><span class="comparison-number">2 из 3</span> совпали</h2>
      <p class="caption">По вопросам, на которые вы оба ответили.</p>
    </section>
    ${compareCard(context, "На барахолке", "Лампа-утка", "Лампа-утка", "Совпали")}
    ${compareCard(context, "В дождливый день", "Смотреть в окно", "Открыть книгу", "Выбрали разное")}
    ${compareCard(context, "Завтрак в выходной", "Горячие тосты", "Горячие тосты", "Совпали")}
    ${button("В домик", "home", "secondary block")}`,
  },
  quiz_locked: {
    group: "quiz", label: "Закрытая колода", title: "Колоды квиза",
    notes: ["По available выбирайте открытый или закрытый вид колоды. Для adult_only показывайте 18+."],
    content: () => `${portrait("grown")}
      ${statusPanel("Близость и доверие", "Колода 18+ откроется позже.", "lock",
        button("К доступному квизу", "quiz_entry", "secondary block"))}`,
  },
  quiz_guess: {
    group: "quiz", label: "Угадай мой выбор", title: "Квиз дня",
    notes: ["Обе группы принадлежат одной карточке. Передайте option_id и guess_id вместе.",
      "В результате у каждого покажите фактический ответ, догадку и текстовую отметку «Угадал» или «Не угадал»."],
    content: context => quizTurn(context, false, true),
  },
  quiz_guess_result: {
    group: "quiz", label: "Итог догадок", title: "Квиз дня",
    notes: ["Раскрывайте догадки вместе с фактическими ответами. Источник отметок — my_correct и partner_correct."],
    content: context => `${sectionHead("Угадай мой выбор", "Итог по карточкам с двумя ответами")}
      <section class="surface">
        <h3>Завтрак в выходной</h3>
        <div class="answers-pair"><div class="quiz-answer">
          ${avatar("me", context, 32)}<div class="stack"><p><strong>Ты · горячие тосты</strong></p>
          <p class="caption">Твоя догадка · блинчики</p>${pill("Угадал", "check", "positive")}</div></div>
        </div>
        <div class="answers-pair"><div class="quiz-answer">
          ${avatar("partner", context, 32)}<div class="stack"><p><strong>Миша · блинчики</strong></p>
          <p class="caption">Догадка Миши · кофе и снова спать</p>${pill("Не угадал", "circle")}</div></div>
        </div>
      </section>${button("В домик", "home", "secondary block")}`,
  },
  quiz_evening: {
    group: "quiz", label: "Соберите вечер · выбор", title: "Квиз дня",
    notes: ["Первый ход предлагает настроение, второй — формат. Каркас карточки тот же, что у выбора в квизе.",
      "Если участник пропустил выбор, идея для вечера не формируется."],
    content: () => `${sectionHead("Соберите вечер", "Ход 2 из 2")}
      <section class="surface"><h3>Чем хочется заняться вместе?</h3>
        ${choices([["cook", "Приготовить что-нибудь"], ["explore", "Устроить мини-приключение"]], "evening", "cook")}
        ${button("Отправить выбор", "quiz_evening_result", "primary block")}
        ${button("Пропустить", "quiz_wait", "text block")}
      </section>`,
  },
  quiz_evening_result: {
    group: "quiz", label: "Соберите вечер · идея", title: "Квиз дня",
    notes: ["Показывайте сохранённую result.plan_card. Дата и время задаются на существующем экране «Время вместе»."],
    content: context => `<section class="surface sand">
      ${pill("Идея для вечера", "heart", "status")}<h2>Домашняя дегустация вслепую</h2>
      <div class="hstack">${dinnerByline("partner", context, "Миша · уют")}${dinnerByline("me", context, "Ты · готовить")}</div>
      <p class="caption">45 мин · до 600 ₽ на двоих</p>
      <ol class="compact-list"><li>Подберите по три угощения.</li><li>Угадайте вкусы с закрытыми глазами.</li><li>Выберите любимое сочетание.</li></ol>
      ${button("Сохранить во «Время вместе»", "pair_plans", "primary block")}
    </section>`,
  },
  walk_start: {
    group: "journey", label: "Прогулка · выбрать место", title: "После дождя",
    notes: ["Прогулка открывается у подросшего. Ход 1 — place. В макете выбор открывает вид второго участника."],
    content: () => `${stepbar(2, 1)}${sectionHead("Куда пойдём?", "Лисёнок выглядывает из домика. На тропинке блестят лужи.")}
      <div class="landscape-pair">
        ${Object.entries(walkPlaces).map(([id, place]) => `<button class="visual-choice" type="button" data-walk-place="${id}">
          ${art(place.art)}<span>${place.label}</span></button>`).join("")}
      </div>`,
  },
  walk_next: {
    group: "journey", label: "Прогулка · второй ход", title: "После дождя",
    notes: ["Ход 2 получает ветку сцены по первому выбору. Показывайте то же окружение, которое выбрал партнёр."],
    content: context => {
      const place = walkPlaces[context.walkPlace ?? "pond"];
      return `${art(place.art, "large-art")}
        <section class="surface">
          ${pill("Твой ход · 2 из 2", "walk", "status")}${dinnerByline("partner", context, `Выбор Миши · ${place.label}`)}
          <h2>Куда заглянем?</h2><p>${place.scene}</p>
          ${choices([["light", "Проверить огонёк"], ["rustle", "Пойти на шорох"]], "signal", "light")}
          ${button("Проверить", "", "primary block", "", "data-walk-result")}
        </section>`;
    },
  },
  walk_result: {
    group: "journey", label: "Прогулка · находка", title: "После дождя",
    notes: ["Оба видят одну концовку. Возьмите сувенир из результата, карту — из доп. находки. В альбоме сохраняются итог и дата.",
      "В этой иллюстрации предмет стоит на собственной опоре. Тот же WebP используйте на полке."],
    content: context => {
      const [file, title, copy] = walkFinds[`${context.walkPlace ?? "pond"}|${context.walkSignal ?? "light"}`];
      return `${objectHero(file, true)}<section class="surface sand">
        ${pill("Прогулка завершена", "check", "positive")}<h2>${title}</h2><p>${copy}</p>
        ${propCard("map_fragment", "Кусочек старой карты")}
        ${button("Открыть альбом", "album", "primary block", "album")}
      </section>`;
    },
  },
  lighthouse_chapters: {
    group: "journey", label: "Маяк · оглавление", title: "История у маяка",
    notes: ["Маяк открывается у взрослого питомца. Глава доступна после завершения предыдущей. Открытый ход сохраняется до партнёра.",
      "Три главы используют lighthouse_bay.webp. Сдвиг кадра — по номеру главы."],
    content: context => {
      const available = context.chapterAt ?? 1;
      return `${chapterArt(100)}
        <section class="surface">
          <h2>Дорога по старой карте</h2>
          ${Object.entries(chapters).map(([key, chapter]) => {
            const canOpen = chapter.chapter <= available;
            const cap = chapter.chapter < available ? "Пройдено" : canOpen ? "Можно открыть" : "После прошлой главы";
            return `<div class="chapter-tile"><button class="tile" type="button" ${canOpen ? `data-open-chapter="${key}"` : 'disabled aria-disabled="true"'}>
              <span class="chapter-icon">${chapter.chapter}</span><span class="tile-copy">
                <span class="tile-title">${chapter.title}</span><span class="caption">${cap}</span></span>
              ${icon(canOpen ? "next" : "lock")}</button></div>`;
          }).join("")}
        </section>`;
    },
  },
  lighthouse_coast: {
    group: "journey", label: "Маяк · дорога к берегу", title: "История у маяка",
    notes: ["shore_road. Открывающая сцена с дорогой через посёлок и вдоль воды. Кадр панорамы сдвинут влево."],
    content: context => chapterTurn("lighthouse_coast", context),
  },
  lighthouse_pier: {
    group: "journey", label: "Маяк · встреча у пристани", title: "История у маяка",
    notes: ["pier_meeting. Строку arrive подставьте из предыдущего выбора. Кадр центрируется на причале и лодке."],
    content: context => chapterTurn("lighthouse_pier", context),
  },
  lighthouse_tower: {
    group: "journey", label: "Маяк · свет в окне", title: "История у маяка",
    notes: ["window_light. Выбор спутника виден второму участнику. Покажите сцену в правом кадре панорамы с башней.",
      "От формы выбора перейдите к сохранённому финалу и подарку."],
    content: context => chapterTurn("lighthouse_tower", context),
  },
  lighthouse_result: {
    group: "journey", label: "Маяк · подарок на память", title: "История у маяка",
    notes: ["Текст из round.result. Подарок — glass_light или boat_coin. Оба участника открывают один сохранённый финал."],
    content: context => {
      const keeps = context.firstChoice?.lighthouse_tower !== "boatman";
      const atShore = context.lighthouseDawn === "shore";
      const file = keeps ? "glass_light" : "boat_coin";
      const place = atShore ? "Рассвет у воды" : keeps ? "Рассвет на балконе" : "Море с высоты";
      const copy = atShore
        ? keeps ? "У воды смотритель подарил Луми стеклянный огонёк." : "На причале лодочник подарил Луми старую монету."
        : memories[file][2];
      return `${chapterArt(100)}<section class="surface sand"><h2>${place}</h2><p>${copy}</p>
        ${propCard(file, memories[file][0])}${button("Открыть альбом", "album", "primary block", "album")}
      </section>`;
    },
  },
  adult_home: {
    group: "home", label: "Домик · взрослый", title: "Домик", balance: 240, dock: "home",
    notes: ["Взрослый спрайт на той же опоре. Покупки и сувениры теперь видны в комнате.",
      "Карточка приключения открывается при взрослом возрасте и доступной карте."],
    content: context => homeContent(context, { items: roomItems, age: "adult", done: true, lastStory: true }),
  },
  shop: {
    group: "collection", label: "Магазин", title: "Магазин",
    notes: ["Общий баланс и признак купленного предмета берите из API. Оплачивает любой участник.",
      "Кнопка покупки меняется на отметку «Куплено» после успешного ответа. До покупки покажите, сколько звёзд нужно."],
    content: context => {
      const funds = context.shopBalance ?? 420;
      return `${sectionHead("Для домика")}
        <section class="surface sand"><div class="hstack spread"><h3>Общая копилка</h3>${balance(funds)}</div></section>
        ${Object.entries(shopItems).map(([id, [label, price, copy]]) => {
          const owned = context.purchased?.includes(id);
          const action = owned ? pill("Куплено", "check", "positive") : funds >= price
            ? button("Купить", "", "secondary", "", `data-buy="${id}" aria-label="Купить ${label}"`)
            : `<p class="caption">Не хватает ${price - funds} ★</p>`;
          return `<div class="shop-row">${art(id)}<div class="stack"><h3>${label}</h3><p>${copy}</p><p class="caption">${price} ★</p></div>${action}</div>`;
        }).join("")}`;
    },
  },
  purchase: {
    group: "collection", label: "Покупка · подтверждение", title: "Магазин",
    notes: ["Перед подтверждением покажите вещь, цену и остаток общей копилки. Закрыть можно без списания."],
    content: context => {
      const id = context.buyId ?? "bed";
      const [label, price, copy] = shopItems[id];
      return `${objectHero(id)}<section class="surface sheet"><h2>${label}</h2><p>${copy}</p>
        <p class="caption">В копилке останется ${(context.shopBalance ?? 420) - price} ★.</p>
        ${button("Купить за " + price + " ★", "", "primary block", "", `data-buy-confirm="${id}"`)}
        ${button("Отмена", "shop", "text block")}
      </section>`;
    },
  },
  shelf: {
    group: "collection", label: "Полка", title: "Полка",
    notes: ["Полная полка перечисляет home.shelf. Предметы магазина можно включить как обстановку, без кнопки снятия сувенира.",
      "Нажатие на сувенир открывает карточку с датой и историей. Для снятия используйте entry_id."],
    content: context => `${room("adult", { items: roomItems, souvenirs: shelfItems(context) })}
      <section class="surface"><h2>На полке</h2>
        <div class="props-grid">${shelfItems(context)
          .map(id => propCard(id, memories[id][0])).join("")}${propCard("star_lamp", "Звёздный светильник")}</div>
      </section>
      ${button("В альбом", "album", "secondary block", "album")}`,
  },
  souvenir: {
    group: "collection", label: "Памятный предмет", title: "Полка",
    notes: ["Типовая карточка для находки, подарка и награды. Переключатель меняет выставление у всей пары."],
    content: context => {
      const id = context.propId ?? "wind_bell";
      const source = context.souvenirFrom ?? "shelf";
      const backLabel = source === "shelf" ? "К полке" : screens[source].dock === "home" ? "В домик" : "Назад";
      if (id === "star_lamp") {
        return `${objectHero(id)}<section class="surface"><h2>Звёздный светильник</h2>
          <p>Тёплый свет в домике.</p>${button(backLabel, source, "secondary block")}</section>`;
      }
      const [name, journey, story] = memories[id];
      const shown = shelfItems(context).includes(id);
      const route = id === "map_fragment" && context.propRoute;
      return `${route ? `<div class="object-hero">${framedRoute()}</div>` : objectHero(id)}<section class="surface sand">
        <p class="caption">${journey} · 26 ноября</p><h2>${name}</h2><p>${story}</p>
        ${route ? '<p class="caption">Теперь на карте видна дорога к маяку.</p>' : ""}
        ${button(shown ? "Убрать с полки" : "Поставить на полку", "", "secondary block", "shelf",
          `data-shelf-change="${id}" aria-pressed="${shown}"`)}
      </section>${button(backLabel, source, "secondary block")}`;
    },
  },
  album: {
    group: "collection", label: "Альбом", title: "Альбом",
    notes: ["Альбом общий и хранит находки, события роста, сказки и истории. Открывайте новые страницы по next_before.",
      "Дата и заголовок из записи. По нажатию открывается полная история или сохранённая сказка."],
    content: () => `${sectionHead("Наши воспоминания")}
      <div class="tile-list album-row">
        ${tile("Светящаяся ракушка", "После дождя · 26 ноября", "walk", "walk_result", "glowing_shell")}
        ${tile(storyTitle, "Сказка на ночь · 25 ноября", "book", "story_ready")}
        ${tile("Луми подрос", "24 ноября", "spark", "growth", "fox_grown")}
        ${tile("Вылупление", "19 ноября", "heart", "hatch", "egg_nest")}
        ${tile("На полке", "Выставленные находки", "shelf", "shelf")}
      </div>`,
  },
});

function pairPortraits(context, size) {
  return `<div class="pair-portraits">${Object.entries(names).map(([who, name]) => `<div>
    ${avatar(who, context, size)}<strong>${name}</strong></div>`).join("")}</div>`;
}

function avatarPicker(context) {
  const chosen = context.draftAvatar ?? context.myAvatar ?? "fox";
  const options = avatarPresets.map(([id, label]) => `<button class="avatar-option" type="button"
    data-avatar-choice="${id}" aria-pressed="${chosen === id}" aria-label="${label}">
    ${avatar("me", { myAvatar: id }, 64)}<span class="avatar-selected" aria-hidden="true">${icon("check")}</span></button>`).join("");
  return `<section class="surface avatar-picker">
    <div class="avatar-picker-lead" data-avatar-preview>${avatar("me", { ...context, myAvatar: chosen }, 56)}<h2>Выбери аватар</h2></div>
    <div class="avatar-options" aria-label="Готовые портреты">${options}</div>
    ${button("Загрузить своё фото", "", "secondary block", "upload", "data-pick-photo")}
    <p class="caption">JPEG, PNG или WebP · до 5 МиБ</p>
    <p class="form-error" role="alert" data-photo-error hidden></p>
    <button type="button" class="button text block" data-avatar-choice="initials" aria-pressed="${chosen === "initials"}">
      ${icon(chosen === "initials" ? "check" : "circle")} Использовать инициалы</button>
    ${button("Сохранить", "", "primary block", "", "data-save-preset")}
  </section>`;
}

Object.assign(screens, {
  pair: {
    group: "pair", label: "Для пары", title: "Для пары", dock: "pair",
    notes: ["Домик открывается первым. В «Для пары» собраны существующие разделы комплиментов, дат и планов. Профиль открывается из карточки пары."],
    content: context => `<section class="surface pair-card">${pairPortraits(context, 64)}
      ${button("Профиль пары", "pair_profile", "secondary block", "pair")}</section>
    <nav class="tile-list" aria-label="Разделы для пары">
      ${tile("Комплименты", "", "heart", "pair_compliments")}
      ${tile("Даты", "", "calendar", "pair_dates")}
      ${tile("Планы", "Время вместе", "spark", "pair_plans")}
    </nav>`,
  },
  pair_profile: {
    group: "pair", label: "Профиль пары", title: "Профиль пары", back: "pair",
    notes: ["Профиль показывает два текущих аватара. Собственный можно сменить. Загруженный аватар берите по avatar.url с JWT."],
    content: context => `<section class="surface pair-card">
      ${pairPortraits(context, 80)}
      ${button("Сменить мой аватар", "avatar_picker", "secondary block", "edit")}</section>`,
  },
  avatar_picker: {
    group: "pair", label: "Выбор аватара", title: "Аватар", back: "pair_profile",
    notes: ["Выбор показывает предварительный вид. Кнопка «Сохранить» отправляет preset_id или initials. Выбор локального файла открывает кадрирование."],
    content: avatarPicker,
  },
  avatar_crop: {
    group: "pair", label: "Кадрирование своего фото", title: "Фото профиля", back: "avatar_picker",
    notes: ["В превью можно перетаскивать фото и менять масштаб. Круг показывает вид в интерфейсе. Для API сохраните квадрат, показанный внутри круга.",
      "Для просмотра макета подставлено демонстрационное фото. Кнопка «Выбрать другое фото» принимает локальный файл."],
    content: context => `<section class="surface avatar-crop">
      <h2>Кадрирование</h2>
      <div class="crop-frame" data-crop-frame tabindex="0" aria-label="Кадр аватара" aria-describedby="crop-guide">
        <img src="${context.cropPhoto ?? samplePhoto}" alt="Фото для аватара" draggable="false" data-crop-image>
        <span class="crop-circle" aria-hidden="true"></span>
      </div>
      <p class="caption" id="crop-guide">Перетащи фото, чтобы лицо поместилось в круг.</p>
      <label class="zoom-control">Масштаб <input type="range" min="1" max="3" step="0.05" value="1" data-photo-zoom></label>
      <p class="form-error" role="alert" data-photo-error hidden></p>
      ${button("Сохранить фото", "", "primary block", "", "data-save-photo")}
      ${button("Выбрать другое фото", "", "text block", "upload", "data-pick-photo")}
    </section>`,
  },
});

for (const [id, title, text, glyph] of [
  ["pair_compliments", "Комплименты", "Написать тёплые слова", "heart"],
  ["pair_dates", "Даты", "Важные даты пары", "calendar"],
  ["pair_plans", "Планы", "Время вместе", "spark"],
]) {
  screens[id] = {
    group: "pair", label: title, title, back: "pair",
    notes: ["Точка входа в существующий раздел приложения."],
    content: () => `<section class="surface pair-section"><span class="status-art">${icon(glyph)}</span><h2>${text}</h2></section>`,
  };
}
