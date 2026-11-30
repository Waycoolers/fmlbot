import logging

from openai import OpenAI
from fastapi import HTTPException
from config import settings

logger = logging.getLogger(__name__)


class AIService:
    def __init__(self):
        self.client = OpenAI(
            api_key=settings.AI_API_KEY,
            base_url="https://foundation-models.api.cloud.ru/v1",
            timeout=18.0,
            max_retries=0,
        )

    def generate(
        self, system_prompt: str, user_prompt: str, *, json_output: bool = False,
        max_tokens: int | None = None,
        timeout: float | None = None,
    ) -> str:
        options = {"response_format": {"type": "json_object"}} if json_output else {}
        try:
            response = self.client.chat.completions.create(
                model="GigaChat/GigaChat-4-708B-A41",
                max_tokens=max_tokens or (1100 if json_output else 700),
                temperature=0.5,
                presence_penalty=0,
                top_p=0.95,
                extra_body={"provider": {"sort": "price"}},
                timeout=18.0 if timeout is None else timeout,
                messages=[
                    {"role": "system", "content": system_prompt},
                    {"role": "user", "content": user_prompt},
                ],
                **options,
            )

        except Exception as error:
            logger.warning("Cloud.ru AI request failed (%s)", type(error).__name__)
            raise HTTPException(status_code=502, detail="Idea generation failed") from error

        if not response.choices or response.choices[0].finish_reason != "stop":
            raise HTTPException(status_code=502, detail="Idea generation did not complete")
        output = (response.choices[0].message.content or "").strip()
        if not output:
            raise HTTPException(status_code=502, detail="Idea generation did not complete")
        return output
