"""Verify the delivered dinner assets against the sources when available."""

import argparse
import json
import re
from collections import Counter
from pathlib import Path, PurePosixPath
from zipfile import ZipFile


ROOT = Path(__file__).resolve().parents[4]
ASSET_DIR = PurePosixPath("mobile/assets/pet/dinner_v3")
DOMAIN = Path("services/api/internal/domain")
REGISTRY_ENTRY = "mobile/design/pet/content-v3/dishes-coverage.json"


def key(row):
    return row["catalog_version"], row["variant_id"], row["result_id"], row.get("base_id")


def read_json(path):
    return json.loads(path.read_text(encoding="utf-8-sig"))


def check_equal(actual, expected, label):
    missing = expected.keys() - actual.keys()
    extra = actual.keys() - expected.keys()
    differing = [item for item in actual.keys() & expected.keys() if actual[item] != expected[item]]
    if missing or extra or differing:
        raise ValueError(f"{label}\nMissing: {missing}\nExtra: {extra}\nDifferent values: {differing}")


def project_dinners(project):
    domain = project / DOMAIN
    entries = {}
    for version in (2, 3):
        catalog = read_json(domain / "pet_content" / f"dinners.v{version}.json")
        for dinner in catalog["dinners"]:
            finishes = {finish["id"]: finish for finish in dinner["finishes"]}
            for plate in dinner["plates"]:
                for result in plate["finish_ids"]:
                    finish = finishes[result]
                    entries[version, dinner["id"], result, plate["base_id"]] = (
                        finish["title"], tuple(sorted(plate["ingredient_ids"])),
                        finish["method_id"], finish["addition_id"],
                    )
    legacy = (domain / "pet_dinner.go").read_text(encoding="utf-8-sig")
    legacy = legacy.split("var petDinnerVariants =", 1)[1].split("func dinnerMission", 1)[0]
    variants = re.split(r'\bid:\s*"([^"]+)"', legacy)
    recipes = re.compile(
        r'PetDinnerRecipe\{ID:\s*"([^"]+)",\s*Title:\s*"([^"]+)"[^\n]+\n'
        r'\s*base:\s*\[2\]string\{"([^"]+)",\s*"([^"]+)"\},\s*topping:\s*"([^"]+)"'
    )
    for variant, body in zip(variants[1::2], variants[2::2]):
        for result, title, first, second, topping in recipes.findall(body):
            entries[1, variant, result, None] = title, tuple(sorted((first, second))), None, topping
    return entries


def registry_dinners(content_zip, manifest):
    with ZipFile(content_zip) as archive:
        registry = json.loads(archive.read(REGISTRY_ENTRY).decode("utf-8-sig"))
    entries = {}
    for result in registry["results"]:
        for plate in result["plates"]:
            item = (*key(result)[:3], plate["base"]["id"])
            image_key = plate.get("image_key_override", result["image_key"])
            if item in manifest and manifest[item]["image_path"] != str(ASSET_DIR / f"{image_key}.webp"):
                raise ValueError(f"Unexpected image for {item}")
            entries[item] = (
                result["title"], tuple(sorted(i["id"] for i in plate["visible_ingredients"])),
                result["method"]["id"], result["addition"]["id"],
            )
    for variant in registry["legacy_v1"]:
        for recipe in variant["recipes"]:
            entries[1, variant["variant_id"], recipe["recipe_id"], None] = (
                recipe["title"], tuple(sorted(i["id"] for i in recipe["visible_ingredients"])),
                None, recipe["addition"]["id"],
            )
    return entries


def verify_images(paths, size):
    files = {file.relative_to(ROOT).as_posix() for file in (ROOT / ASSET_DIR).glob("*")}
    if set(paths) != files:
        raise ValueError(f"Missing or extra assets: {set(paths) ^ files}")
    sizes = []
    for path in paths:
        relative = PurePosixPath(path)
        if relative.parent != ASSET_DIR or relative.suffix != ".webp":
            raise ValueError(f"Unexpected asset path: {path}")
        image = (ROOT / relative).read_bytes()
        dimensions = [int.from_bytes(image[offset:offset + 3], "little") + 1 for offset in (24, 27)]
        if image[:4] != b"RIFF" or image[8:16] != b"WEBPVP8X" or not image[20] & 0x10:
            raise ValueError(f"Expected WebP with transparency: {path}")
        if dimensions != size or len(image) > 32 * 1024:
            raise ValueError(f"Wrong dimensions or file too large: {path}")
        sizes.append(len(image))
    print(f"{len(sizes)} transparent WebPs, {size[0]} x {size[1]}, {min(sizes)}-{max(sizes)} B, {sum(sizes)} B total.")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--project", type=Path)
    parser.add_argument("--content-zip", type=Path)
    args = parser.parse_args()
    manifest = read_json(ROOT / "manifest.json")
    rows = {key(row): row for row in manifest["results"]}
    if len(rows) != len(manifest["results"]):
        raise ValueError("Duplicate lookup key in manifest")
    fallback = manifest["fallback_image_path"]
    dishes = {row["image_path"] for row in rows.values()}
    if fallback != str(ASSET_DIR / "dinner_serving_fallback.webp") or fallback in dishes:
        raise ValueError("Expected a dedicated fallback image")
    verify_images(dishes | {fallback}, manifest["image_size_px"])

    preview_path = Path(__file__).with_name("mock-data.js")
    preview = json.loads(preview_path.read_text(encoding="utf-8-sig").strip().removeprefix("const data = ").removesuffix(";"))
    fields = ("title", "image_path")
    check_equal({key(row): tuple(row[f] for f in fields) for row in preview["dinners"]},
                {item: tuple(row[f] for f in fields) for item, row in rows.items()}, "Preview and manifest")
    if preview["fallback"] != fallback:
        raise ValueError("Preview fallback and manifest disagree")

    sources = {}
    if args.project:
        sources["Project catalogs"] = project_dinners(args.project)
    if args.content_zip:
        sources["Content archive"] = registry_dinners(args.content_zip, rows)
    titles = {item: row["title"] for item, row in rows.items()}
    for name, source in sources.items():
        check_equal(titles, {item: content[0] for item, content in source.items()}, name)
    if len(sources) == 2:
        check_equal(sources["Project catalogs"], sources["Content archive"], "Title, ingredients, method and addition")

    counts = Counter(item[0] for item in rows)
    print(f"{len(rows)} reachable endings: " + ", ".join(f"v{v}={counts[v]}" for v in sorted(counts, reverse=True)))
    print("OK: " + ", ".join(["offline preview", *sources]))


if __name__ == "__main__":
    main()
