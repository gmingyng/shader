"""Check the shared shader contracts, optionally link passes against an exported engine module."""
import argparse
import re
from pathlib import Path

from render_preview import SHADERS, open_device


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--aperture-dir", type=Path, help="Directory containing aperture.slang or aperture.slang-module")
    args = parser.parse_args()
    paths = [args.aperture_dir.resolve()] if args.aperture_dir else []
    if paths and not any((paths[0] / name).is_file() for name in ("aperture.slang", "aperture.slang-module")):
        parser.error("The specified directory must contain the exported aperture module.")
    device = open_device(paths)
    forbidden = re.compile(r"\b(aperture|ap|minecraft|blockId|mainDepthTex|solidDepthTex|albedoTex|lightmap)\b"
                           r"|\b(?:Sampler|Texture|RWTexture)\w*", re.IGNORECASE)
    files = sorted((SHADERS / "core").rglob("*.slang"))
    for file in files:
        source = file.read_text(encoding="utf-8")
        if forbidden.search(source) or any(not name.startswith("core.") for name in re.findall(r"\bimport\s+([^;]+);", source)):
            raise ValueError(f"Engine or texture dependency in {file}")
        device.load_module(str(file.relative_to(SHADERS)))
    print(f"{len(files)} core modules compiled, 0 engine dependencies.")
    if paths:
        print(f"Pass link module directory: {paths[0]}")
        for module in sorted((SHADERS / "passes").glob("*.slang")):
            entries = ["vertexMain", "fragmentMain"] if module.name.startswith(("01_", "03_")) else ["main"]
            device.load_program(str(module.relative_to(SHADERS)), entries)
            print(f"{module.name}: {', '.join(entries)} linked")
    else:
        print("Pass link requires --aperture-dir.")


if __name__ == "__main__":
    main()
