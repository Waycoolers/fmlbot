import json
import struct
import subprocess
import sys
from pathlib import Path
from tempfile import TemporaryDirectory
from zipfile import ZIP_DEFLATED, ZipFile


prep = Path(__file__).resolve().parents[1]
bundle = prep / "bundle"
project = prep.parents[3]
target, input_zip, qa_script = map(Path, sys.argv[1:])
design = "mobile/design/pet/v3-03"
manifest = json.loads((bundle / "manifest.json").read_text(encoding="utf-8"))
mocks = (
    "avatar_bear", "avatar_cat", "avatar_fox", "avatar_owl", "avatar_rabbit",
    "avatar_raccoon", "avatar_sample", "ball", "bed", "fox_grown", "fox_sleep_bed",
    "home_room", "star_lamp",
)
expected = {"HANDOFF.md", "manifest.json", manifest["fallback_image_path"]}
expected.update(row["image_path"] for row in manifest["results"])
expected.update(f"{design}/mock-assets/{name}.webp" for name in mocks)
expected.update(f"{design}/{name}" for name in (
    "index.html", "design.css", "mockups.js", "mock-data.js", "contact-sheet.png",
    "mockups.png", "verify_design.py", "IMAGEGEN_PROMPTS.md",
))
actual = {f.relative_to(bundle).as_posix() for f in bundle.rglob("*") if f.is_file()}
if expected != actual or len(expected) != 46:
    raise ValueError(f"Wrong archive entries: {expected ^ actual}")
if target.exists():
    raise FileExistsError(target)

with TemporaryDirectory(prefix="verify-fml-design-", dir=prep / "sources") as temp:
    work = Path(temp)
    pending_zip = work / target.name
    with ZipFile(pending_zip, "x", compression=ZIP_DEFLATED, compresslevel=9) as archive:
        for path in sorted(expected):
            source = bundle / path
            if source.is_symlink() or not source.resolve().is_relative_to(bundle):
                raise ValueError(f"Asset is outside bundle: {path}")
            archive.write(source, path)

    extracted = work / "extracted"
    with ZipFile(pending_zip) as archive:
        entries = archive.namelist()
        if set(entries) != expected or len(entries) != len(expected) or archive.testzip() is not None:
            raise ValueError("Archive listing or CRC failed")
        for path in entries:
            if archive.read(path) != (bundle / path).read_bytes():
                raise ValueError(f"ZIP entry differs from source: {path}")
        for name, dimensions in {"contact-sheet.png": (1700, 2184), "mockups.png": (1700, 1645)}.items():
            image = archive.read(f"{design}/{name}")
            if image[12:16] != b"IHDR" or struct.unpack(">2I", image[16:24]) != dimensions:
                raise ValueError(f"Invalid screenshot dimensions: {name}")
        archive.extractall(extracted)
        print(f"ZIP CRC and byte comparison: {len(entries)} entries OK", flush=True)

    subprocess.run([
        sys.executable, str(extracted / design / "verify_design.py"),
        "--project", str(project), "--content-zip", str(input_zip),
    ], cwd=extracted, check=True)
    subprocess.run(["node", str(qa_script), str(extracted)], cwd=extracted, check=True)
    pending_zip.rename(target)
print(f"Saved {target} ({target.stat().st_size} bytes)", flush=True)
