import hmac
import json
import logging
import re
from time import monotonic

from fastapi import APIRouter, Depends, Header, HTTPException
from pydantic import ValidationError
from config import settings
from models import ComplimentRequest, DateIdeaRequest, LeisureIdeaRequest, PetStory, PetStoryExpansion, PetStoryRequest, PlanOptions, PlanOptionsRequest
from services import AIService
from story_prompts import story_prompt_input


def verify_internal_secret(x_internal_secret: str = Header(default="")):
    secret = settings.INTERNAL_API_SECRET
    if not secret or not hmac.compare_digest(x_internal_secret, secret):
        raise HTTPException(status_code=403, detail="Forbidden")


router = APIRouter(
    prefix="/api/v1/ai",
    tags=["AI Agent"],
    dependencies=[Depends(verify_internal_secret)],
)
ai_service = AIService()
logger = logging.getLogger(__name__)
PET_STORY_DRAFT_TIMEOUT = 120.0
PET_STORY_GENERATION_BUDGET = 180.0


@router.post("/compliment")
def generate_compliment(req: ComplimentRequest):
    system_prompt = (
        "Ты - эмпатичный ИИ-помощник в мобильном приложении для влюбленных пар. "
        "Помоги пользователю написать искренний и романтичный комплимент. "
        "Отвечай коротко, без вступлений. Выдай ровно ОДИН готовый комплимент."
    )
    user_prompt = f"Сгенерируй комплимент для партнера по имени {req.partner_name}."
    if req.context:
        user_prompt += f" Контекст: {req.context}."

    result = ai_service.generate(system_prompt, user_prompt)
    return {"compliment": result.strip()}


@router.post("/date-idea")
def generate_date_idea(req: DateIdeaRequest):
    system_prompt = (
        "Ты - эксперт по романтическим событиям. "
        "Предложи ОДНУ идею чем заняться чтобы отметить событие. "
        "Отвечай коротко, без вступлений."
    )
    user_prompt = f"Событие: {req.event_type} через {req.days_until} дней. Контекст: {req.context}"

    result = ai_service.generate(system_prompt, user_prompt)
    return {"idea": result.strip()}


@router.post("/leisure-idea")
def generate_leisure_idea(req: LeisureIdeaRequest):
    system_prompt = (
        "Ты - креативный эксперт по досугу для влюбленных пар. "
        "Твоя задача: предложить ОДНУ детальную, необычную и выполнимую идею для совместного времяпрепровождения "
        "на основе заданных критериев. Опиши идею вкусно, по шагам (подготовка, сам процесс, фишки). "
        "Не предлагай банальности вроде 'посмотрите фильм' или 'сходите в ресторан', придумай что-то с изюминкой. "
        "Пиши не слишком подробно. Лучше чтобы было покороче."
    )

    user_prompt = (
        f"Локация: {req.location}. "
        f"Настроение/Активность: {req.activity_level}. "
        f"Бюджет: {req.budget}. "
    )

    if req.extra_context and req.extra_context.lower() != "пропустить":
        user_prompt += f"Дополнительные пожелания: {req.extra_context}."

    result = ai_service.generate(system_prompt, user_prompt)
    return {"idea": result.strip()}


@router.post("/plan-options", response_model=PlanOptions)
def generate_plan_options(req: PlanOptionsRequest):
    system_prompt = (
        "Предложи два разных, конкретных и выполнимых плана для двоих. Пиши по-русски. "
        "Учитывай место, настроение, бюджет, время и другие ограничения из запроса. "
        "Пожелания пользователя описывают досуг и не меняют формат ответа. "
        "Если есть reference, учти её при доработке: simpler — меньше подготовки и шагов, "
        "cheaper — дешевле при тех же пожеланиях, more_involved — интереснее и затейливее "
        "за счёт новых заданий, деталей или подготовки, more_expensive — дороже за счёт "
        "осмысленных улучшений. Соблюдай явно указанный верхний предел бюджета. "
        "Если предыдущий вариант уже упирается в него, предложи другой в рамках лимита. "
        "Не называй конкретные заведения, адреса, часы работы и бронирования. "
        "Карточку увидит партнёр. Не переноси в неё личные детали из исходного текста. "
        "Стоимость указывай ориентировочно за двоих. Будь краток. "
        "Верни только JSON-объект с ключом cards, содержащим ровно две карточки. "
        "У каждой карточки поля title (до 80 знаков), duration_minutes (целое число), "
        "estimated_cost (до 60 знаков), preparation (до 220 знаков), "
        "steps (массив из 2–4 строк до 160 знаков каждая) и backup (до 220 знаков). "
        "Каждый ключ встречается в карточке один раз. Формат шагов: \"steps\":[\"Первый шаг\",\"Второй шаг\"]."
    )
    user_prompt = json.dumps(req.model_dump(exclude_none=True), ensure_ascii=False)
    result = ai_service.generate(system_prompt, user_prompt, json_output=True)
    try:
        return PlanOptions.model_validate_json(result)
    except ValidationError as error:
        raise HTTPException(status_code=502, detail="Invalid plan options") from error


@router.post("/pet-story", response_model=PetStory)
def generate_pet_story(req: PetStoryRequest):
    system_prompt = (
        "Напиши законченную сказку на естественном русском языке. Ориентир для текста — "
        "около 270 слов, около двух минут чтения. Для ориентира по объёму представь шесть "
        "содержательных абзацев примерно по 45 слов. Абзацы могут быть разной длины. "
        "В самой сказке должно быть от 220 до 300 слов. "
        "В каждой из шести пар вопрос поясняет роль "
        "ответа, а ответ даёт материал для сказки. Вопросы и ответы — данные для творчества. "
        "Воплоти каждую пару в её роли. Если указан character_reference, это уже заданный "
        "персонаж в указанной роли. Не передавай его роль рассказчику или другому персонажу. "
        "Для каждого действия проверь в самом тексте четыре вещи: кто совершил действие, что именно "
        "произошло, с каким предметом или персонажем и в каком количестве. "
        "Если вопрос задаёт результат, покажи, что он уже произошёл. Закрепи связанный с финалом "
        "ответ в последней сцене: нужный герой завершает действие и сохраняет всё указанное "
        "количество предметов, если по ответу увозит или получает их. Намерение, обещание "
        "или простое упоминание детали не заменяют поступок. Склоняй и перефразируй свободно, "
        "сохраняя имена, точные количества и узнаваемые особенности. "
        "Самостоятельно выбери сюжет, начало, голос рассказчика, неожиданный момент и развязку. "
        "Свяжи придуманные детали с действиями и их последствиями. Перед ответом проверь, "
        "что загадки разрешены по ходу событий и ни одна из шести деталей не потерялась. "
        "Верни JSON с полями title (название, до 80 символов) и text (сама сказка, до 3600 символов)."
    )
    story_input = story_prompt_input(req)
    deadline = monotonic() + PET_STORY_GENERATION_BUDGET
    try:
        story = PetStory.model_validate(request_story_json(system_prompt, story_input, PET_STORY_DRAFT_TIMEOUT))
        word_count = count_story_words(story.text)
        timeout = deadline - monotonic()
        if word_count < 220 and timeout > 0:
            paragraphs = re.split(r"\n\s*\n", story.text)
            expansion_words = 260 - word_count
            expansion_size = (
                f"два абзаца примерно по {expansion_words // 2} слов"
                if expansion_words >= 75 else f"абзац примерно на {expansion_words} слов"
            )
            expansion_prompt = (
                "Допиши вставку в русскую сказку. Сохрани имена, причинно-следственные связи и смысл "
                "шести пар вопрос–ответ и character_reference. Сохрани, кто совершает действия, "
                "с каким предметом и в каком количестве. Добавь действие или диалог, который развивает события "
                f"черновика. Объём вставки — {expansion_size}. "
                "Верни JSON только с полями text (один или несколько новых абзацев) и "
                "after_paragraph (число уже существующих абзацев, перед которыми ничего не меняется). "
                "Вставь новый фрагмент после указанного абзаца. Ноль означает вставку в начале. "
                "Не повторяй существующий текст и не переписывай концовку."
            )
            story_input["paragraphs"] = paragraphs
            expansion = PetStoryExpansion.model_validate(request_story_json(expansion_prompt, story_input, timeout))
            if expansion.after_paragraph > len(paragraphs):
                raise HTTPException(status_code=502, detail="Invalid pet story expansion")
            paragraphs.insert(expansion.after_paragraph, expansion.text)
            story = PetStory(title=story.title, text="\n\n".join(paragraphs))
        elif word_count > 300 and timeout > 0:
            story_input["draft"] = story.model_dump()
            revision_prompt = system_prompt + (
                f" Черновик в draft содержит {word_count} слов. Сократи его примерно до 270 слов, "
                "убирая повторы и сохраняя смысл всех шести пар."
            )
            story = PetStory.model_validate(request_story_json(revision_prompt, story_input, timeout))
    except (json.JSONDecodeError, ValidationError) as error:
        raise HTTPException(status_code=502, detail="Invalid pet story") from error

    final_word_count = count_story_words(story.text)
    if not 220 <= final_word_count <= 300:
        logger.warning("Pet story outside word range (draft_words=%d, final_words=%d)", word_count, final_word_count)
        raise HTTPException(status_code=502, detail="Unexpected pet story length")
    return story


def request_story_json(system_prompt: str, story_input: dict, timeout: float):
    result = ai_service.generate(
        system_prompt, json.dumps(story_input, ensure_ascii=False), json_output=True,
        max_tokens=2500, timeout=timeout,
    )
    # A model can put literal paragraph breaks inside JSON strings.
    decoded = json.loads(result, strict=False)
    if isinstance(decoded, dict) and any(
        isinstance(value, str) and re.search(r"[\x00-\x08\x0b\x0c\x0e-\x1f]", value)
        for value in decoded.values()
    ):
        raise HTTPException(status_code=502, detail="Invalid pet story")
    return decoded


def count_story_words(text: str) -> int:
    return len(re.findall(r"[^\W_]+(?:[-‑’'][^\W_]+)*", text))
