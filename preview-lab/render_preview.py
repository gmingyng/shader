"""Render the coast on a hardware adapter. Run with the sibling .venv interpreter."""
import argparse
import platform
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent
if Path(sys.prefix).resolve() != (ROOT / ".venv").resolve():
    raise SystemExit("Use the interpreter in preview-lab/.venv (see SKELETON_GUIDE.md).")

import numpy as np
import slangpy as spy
from PIL import Image, ImageDraw, ImageFont

SHADERS = ROOT.parent / "my-slang-pack" / "shaders"
WIDTH, HEIGHT = 1920, 1080
PANELS = {
    "color": ["Tone mapping & exposure"],
    "sky": ["Midday", "Golden hour", "Total solar eclipse", "Midnight"],
    "water": ["Refraction & absorption"],
    "debug": ["HDR luminance > 1", "Player-relative grid / 1 m", "Depth / solid + liquid", "Invalid radiance"],
}


def open_device(extra_paths=()):
    system = platform.system()
    backends = {"Windows": ["vulkan", "d3d12"], "Linux": ["vulkan"],
                "Darwin": ["metal", "vulkan"]}[system]
    candidates, errors = [], []
    blocked = ("virtual", "software", "llvmpipe", "swiftshader", "warp", "basic render",
               "remote", "emulator", "lavapipe", "microsoft", "parallels", "vmware", "virgl",
               "remote desktop", "vbox", "qxl", "virtio", "vgpu", "nvidia grid")
    vendors = {0x10DE, 0x1002, 0x8086, 0x106B, 0x5143, 0x13B5, 0x1010}
    for rank, name in enumerate(backends):
        backend = getattr(spy.DeviceType, name)
        try:
            adapters = spy.Device.enumerate_adapters(backend)
        except RuntimeError as exc:
            errors.append(str(exc))
            continue
        for adapter in adapters:
            label = adapter.name.lower()
            if adapter.vendor_id not in vendors or any(word in label for word in blocked):
                continue
            discrete = (adapter.vendor_id == 0x10DE or "radeon rx" in label or
                        "radeon pro" in label or "arc a" in label or "arc b" in label)
            candidates.append((int(not discrete), rank, backend, adapter))
    for _, _, backend, adapter in sorted(candidates, key=lambda item: item[:2]):
        try:
            device = spy.Device(type=backend, adapter_luid=adapter.luid, compiler_options={
                "include_paths": [SHADERS, ROOT, *extra_paths],
                "floating_point_mode": spy.SlangFloatingPointMode.precise,
            })
        except RuntimeError as exc:
            errors.append(str(exc))
            continue
        print(f"{system} | {backend.name} | {device.info.adapter_name} | vendor {adapter.vendor_id:#06x}")
        return device
    raise RuntimeError("No supported hardware GPU could be opened. " + " ".join(errors))


class Renderer:
    def __init__(self, device):
        self.device = device
        self.kernels = [device.create_compute_kernel(device.load_program("preview_testbench.slang", [name]))
                        for name in ("sceneMain", "displayMain")]

    def panel(self, size, scene, phase, mode, args):
        width, height = size
        def buffer(stride):
            return self.device.create_buffer(element_count=width * height, struct_size=stride,
                                             usage=spy.BufferUsage.unordered_access)
        light, points, pixels = buffer(16), buffer(16), buffer(4)
        uniforms = dict(frameSize=spy.uint2(width, height), scene=list(PANELS).index(scene),
                        phase=phase, diagnostic=mode, splitX=args.split, timeSec=args.time,
                        moonOffset=args.moon_offset, toneMode=args.tone, customMask=args.mask, exposureEV=args.ev,
                        radiance=light, geometry=points, pixels=pixels)
        # Submit separate dispatches so the device inserts the UAV dependency.
        for kernel in self.kernels:
            cursor = kernel.reflection
            active = {k: v for k, v in uniforms.items() if cursor.find_field(k).is_valid()}
            kernel.dispatch(thread_count=[width, height, 1], vars=active)
        raw = pixels.to_numpy().view(np.uint32).reshape(height, width)
        rgb = np.stack([((raw >> shift) & 255).astype(np.uint8) for shift in (0, 8, 16)], axis=-1)
        if mode == 4:
            for x, target in [(0.15, [255, 0, 255]), (0.33, [0, 255, 255]), (0.51, [255, 0, 255])]:
                if not np.array_equal(rgb[int(height * 0.86), int(width * x)], target):
                    raise RuntimeError("GPU non-finite / negative-radiance probe failed")
        if scene == "color":
            hdr = light.to_numpy().view(np.float32).reshape(height, width, 4)
            print(f"Color / peak scene RGB {hdr[:int(0.86 * height), :, :3].max():.2f}"
                  f" / peak EV ramp {hdr[int(0.91 * height), :, 0].max():.2f}")
        return Image.fromarray(rgb)


def label(draw, xy, text, size, fill="#e7edf1", anchor="la"):
    draw.text(xy, text, fill=fill, font=ImageFont.load_default(size=size), anchor=anchor)


def sheet(renderer, name, args):
    titles = PANELS[name]
    multi = len(titles) == 4
    canvas = Image.new("RGB", (WIDTH, HEIGHT), "#101e24")
    draw = ImageDraw.Draw(canvas)
    label(draw, (30, 13), "COAST   /   " + name.upper(), 35)
    label(draw, (WIDTH - 30, 22), "Slang GPU laboratory", 20, "#a9bbbf", "ra")
    for i, title in enumerate(titles):
        x = 18 + (i % 2) * 946 if multi else 18
        y = 68 + (i // 2) * 500 if multi else 68
        w, h = (938, 448) if multi else (1884, 930)
        phase = i if name == "sky" else 0
        mode = [1, 3, 2, 4][i] if name == "debug" else 0
        picture = renderer.panel((w, h), name, phase, mode, args)
        canvas.paste(picture, (x, y))
        label(draw, (x + 5, y + h + 5), title, 24)
        if not multi:
            cut = x + round(w * args.split)
            if x < cut < x + w:
                draw.line((cut, y, cut, y + h - 1), fill="#f0e4b7", width=2)
            label(draw, (x + w - 5, y + h + 7), "A   Baseline     /     B   Selected", 22, anchor="ra")
    if name == "color":
        label(draw, (23, 1040), "Gray ramp   -4 to +6 EV per side     /     Hue and saturation", 19, "#a9bbbf")
    if name == "water":
        label(draw, (23, 1040), "Left   flat normal     /     Right   selected surface model", 19, "#a9bbbf")
    output = ROOT / "outputs" / f"preview_{name}.png"
    output.parent.mkdir(exist_ok=True)
    canvas.save(output)
    print(output.relative_to(ROOT))


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--scene", choices=["all", *PANELS], default="all")
    p.add_argument("--split", type=float, default=0.5, help="Baseline fraction in color/water")
    p.add_argument("--ev", type=float, default=0.0, help="Exposure offset in stops")
    p.add_argument("--time", type=float, default=3.0, help="Wave clock in seconds")
    p.add_argument("--moon-offset", type=float, default=0.0, help="Eclipse panel orbital offset (tangent)")
    p.add_argument("--tone", type=int, choices=[0, 1, 2], default=1, help="Reinhard / custom / linear clamp")
    p.add_argument("--mask", type=int, choices=range(16), default=15, help="Selected post=1 sky=2 fog=4 water=8")
    args = p.parse_args()
    if not 0 <= args.split <= 1:
        p.error("--split must be in [0, 1]")
    renderer = Renderer(open_device())
    for name in PANELS if args.scene == "all" else [args.scene]:
        sheet(renderer, name, args)


if __name__ == "__main__":
    main()
