import json
import os
from pathlib import Path
import re
from types import SimpleNamespace
import unittest
from unittest.mock import patch

from fastapi import HTTPException

from config import settings


STORY_FIXTURES = json.loads(
    (Path(__file__).parent / "testdata/pet_story_cases.json").read_text(encoding="utf-8")
)


class PetStoryRouteTest(unittest.TestCase):
    def setUp(self):
        with patch.object(settings, "AI_API_KEY", "local-test-key"):
            from main import app
            from router import ai_service

        self.app = app
        self.model = ai_service
        secret_patch = patch.object(settings, "INTERNAL_API_SECRET", "local-test-secret")
        self.secret = secret_patch.start()
        self.addCleanup(secret_patch.stop)
        self.path = "/api/v1/ai/pet-story"
        self.payload = STORY_FIXTURES["cases"][0]["payload"]

    def post(self, payload, authenticated=True):
        headers = [(b"content-type", b"application/json")]
        if authenticated:
            headers.append((b"x-internal-secret", self.secret.encode()))
        scope = {
            "type": "http", "asgi": {"version": "3.0"}, "method": "POST",
            "path": self.path, "headers": headers, "query_string": b"",
        }
        messages = []

        async def receive():
            return {"type": "http.request", "body": json.dumps(payload).encode()}

        async def send(message):
            messages.append(message)

        async def call_inline(function, *args, **kwargs):
            return function(*args, **kwargs)

        # The route and auth dependency are synchronous. Run ASGI in memory without a socket.
        with (
            patch("fastapi.routing.run_in_threadpool", call_inline),
            patch("fastapi.dependencies.utils.run_in_threadpool", call_inline),
        ):
            request = self.app(scope, receive, send)
            try:
                with self.assertRaises(StopIteration):
                    request.send(None)
            finally:
                request.close()
        return messages[0]["status"], json.loads(messages[1]["body"])

    def test_passes_all_six_pairs_and_returns_model_text(self):
        version = STORY_FIXTURES["catalog_version"]
        catalog_dir = Path(__file__).resolve().parent.parent / "api/internal/domain/pet_content"
        catalog = json.loads((catalog_dir / f"catalog.v{version}.json").read_text(encoding="utf-8"))
        templates = {story["id"]: story["blocks"] for story in catalog["stories"]}
        for case in STORY_FIXTURES["cases"]:
            payload = case["payload"]
            with self.subTest(case=case["id"]):
                questions = [card["text"] for block in templates[case["template_id"]] for card in block]
                self.assertEqual([pair["question"] for pair in payload["pairs"]], questions)
                self.assertEqual(len(case["expected_details"]), len(questions))
                expected = {"title": case["id"], "text": "Лисёнок заглянул в трамвай. " * 60 + "Пора домой."}
                completed = SimpleNamespace(choices=[SimpleNamespace(
                    finish_reason="stop", message=SimpleNamespace(content=json.dumps(expected)),
                )])
                with patch.object(self.model.client.chat.completions, "create", return_value=completed) as model:
                    status, response = self.post(payload)

                self.assertEqual(status, 200)
                self.assertEqual(response, expected)
                options = model.call_args.kwargs
                model_input = json.loads(options["messages"][1]["content"])
                self.assertEqual([
                    {key: pair[key] for key in ("question", "answer")} for pair in model_input["pairs"]
                ], payload["pairs"])
                self.assertEqual(options["response_format"], {"type": "json_object"})
                self.assertEqual(options["model"], "GigaChat/GigaChat-4-708B-A41")
                self.assertEqual(options["max_tokens"], 2500)
                self.assertEqual(options["temperature"], 0.5)
                self.assertEqual(options["extra_body"], {"provider": {"sort": "price"}})
                self.assertEqual(options["timeout"], 120.0)

    def test_links_character_answers_to_followup_questions(self):
        from models import PetStoryRequest
        from story_prompts import story_prompt_input

        cases = (
            ("station_missing_hour", 5, "кто уезжает со станции и увозит указанное в ответе", 3),
            ("visitor_laundry_roof", 4, "ночной гость", 1),
            ("delivery_cloud_stop", 5, "кто действует после доставки", 3),
        )
        for case_id, target, role, source in cases:
            with self.subTest(case=case_id):
                payload = next(case["payload"] for case in STORY_FIXTURES["cases"] if case["id"] == case_id)
                pairs = story_prompt_input(PetStoryRequest.model_validate(payload))["pairs"]
                self.assertEqual(pairs[target]["character_reference"], {
                    "role": role, "character": payload["pairs"][source]["answer"],
                })
                self.assertNotIn("character_reference", pairs[source])

        station = next(case["payload"] for case in STORY_FIXTURES["cases"] if case["id"] == "station_missing_hour")
        older_questions = [dict(pair) for pair in station["pairs"]]
        older_questions[3]["question"] = "Кто из пассажиров выйдет помочь?"
        older_questions[5]["question"] = "Что герой увезёт с этой станции?"
        prompt = story_prompt_input(PetStoryRequest(pairs=older_questions))
        self.assertEqual(prompt["pairs"][5]["character_reference"]["character"], station["pairs"][3]["answer"])

    def test_model_failure_and_invalid_model_output(self):
        with patch.object(self.model, "generate", side_effect=HTTPException(502, "Idea generation failed")):
            self.assertEqual(self.post(self.payload)[0], 502)
        with patch.object(self.model, "generate", return_value='{"title":"Без текста"}'):
            self.assertEqual(self.post(self.payload)[0], 502)
        incomplete = SimpleNamespace(choices=[SimpleNamespace(finish_reason="length")])
        with patch.object(self.model.client.chat.completions, "create", return_value=incomplete):
            self.assertEqual(self.post(self.payload)[0], 502)
        with patch.object(self.model, "generate", return_value='{"title":"Коротко","text":"Ёж уснул."}'):
            self.assertEqual(self.post(self.payload)[0], 502)

    def test_retries_short_story_and_preserves_literal_paragraph_breaks(self):
        first_paragraph = ("Лисёнок заглянул в трамвай. " * 20).strip()
        last_paragraph = ("Лисёнок доехал до дома. " * 25).strip()
        draft = {"title": "Тихий трамвай", "text": f"{first_paragraph}\n\n{last_paragraph}"}
        new_paragraph = ("За окном промелькнул сад. " * 15).strip()
        raw = json.dumps(draft, ensure_ascii=False).replace(r"\n", "\n")
        expansion = json.dumps({"after_paragraph": 1, "text": new_paragraph})
        with (
            patch.object(self.model, "generate", side_effect=[raw, expansion]) as model,
            patch("router.monotonic", side_effect=[0.0, 95.0]),
        ):
            self.assertEqual(self.post(self.payload), (200, {
                "title": draft["title"],
                "text": "\n\n".join([first_paragraph, new_paragraph, last_paragraph]),
            }))
        first, retry = model.call_args_list
        retried_input = json.loads(retry.args[1])
        self.assertEqual(retried_input["pairs"], json.loads(first.args[1])["pairs"])
        self.assertEqual(retried_input["paragraphs"], [first_paragraph, last_paragraph])
        self.assertIn("два абзаца примерно по 40 слов", retry.args[0])
        self.assertEqual(retry.kwargs["timeout"], 85.0)

    def test_internal_secret_and_question_for_every_answer_required(self):
        partial = {"pairs": self.payload["pairs"][:-1]}
        without_question = {"pairs": [*self.payload["pairs"][:5], {"answer": "Гусь"}]}
        with patch.object(self.model, "generate") as model:
            self.assertEqual(self.post(self.payload, authenticated=False)[0], 403)
            self.assertEqual(self.post(partial)[0], 422)
            self.assertEqual(self.post(without_question)[0], 422)
        model.assert_not_called()


@unittest.skipUnless(os.getenv("FMLBOT_TEST_LIVE_STORY") == "1", "opt-in live Cloud.ru GigaChat check")
class PetStoryLiveTest(unittest.TestCase):
    def test_release_questionnaires(self):
        from models import PetStoryRequest
        from router import generate_pet_story

        for case in STORY_FIXTURES["cases"]:
            with self.subTest(case=case["id"]):
                story = generate_pet_story(PetStoryRequest.model_validate(case["payload"]))
                words = re.findall(r"[^\W_]+(?:[-‑’'][^\W_]+)*", story.text)
                print(f"\n{case['id']} · {len(words)} слов\n{story.title}\n{story.text}\n")
                print("\n".join(f"- {detail}" for detail in case["expected_details"]))
                self.assertTrue(story.title)
                self.assertGreaterEqual(len(words), 220)
                self.assertLessEqual(len(words), 300)


if __name__ == "__main__":
    unittest.main()
