import math
from PIL import Image, ImageDraw, ImageFilter

SIZE = 1024
OUT_PATH = "/home/antigravity/Naghama/Naghama/Assets.xcassets/AppIcon.appiconset/AppIcon.png"


def lerp(a: float, b: float, t: float) -> float:
    return a + (b - a) * t


def build_background() -> Image.Image:
    base = Image.new("RGB", (SIZE, SIZE), (9, 13, 18))
    pixels = base.load()
    cx, cy = SIZE * 0.5, SIZE * 0.44
    max_dist = math.hypot(SIZE * 0.72, SIZE * 0.72)
    for y in range(SIZE):
        for x in range(SIZE):
            d = min(1.0, math.hypot(x - cx, y - cy) / max_dist)
            t = 1.0 - d
            t_glow = t ** 2.1
            r = int(lerp(8, 22, t_glow))
            g = int(lerp(11, 56, t_glow))
            b = int(lerp(15, 52, t_glow))
            pixels[x, y] = (r, g, b)
    return base


def main() -> None:
    img = build_background()

    # Soft ambient emerald-teal halo
    glow = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    gd = ImageDraw.Draw(glow)
    gd.ellipse((190, 170, 834, 814), fill=(20, 201, 147, 70))
    glow = glow.filter(ImageFilter.GaussianBlur(95))
    img = Image.alpha_composite(img.convert("RGBA"), glow)

    # Outer sleek ring
    overlay = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    od = ImageDraw.Draw(overlay)
    od.ellipse((188, 188, 836, 836), outline=(20, 201, 147, 135), width=16)
    od.ellipse((238, 238, 786, 786), fill=(15, 22, 29, 210), outline=(255, 255, 255, 24), width=4)

    # Stylized 5-bar soundwave icon with emerald->cyan vertical gradient
    bar_specs = [
        (332, 430, 594),
        (408, 355, 669),
        (484, 292, 732),
        (560, 368, 656),
        (636, 444, 580),
    ]
    bar_w = 56
    radius = bar_w // 2

    bars_mask = Image.new("L", (SIZE, SIZE), 0)
    md = ImageDraw.Draw(bars_mask)
    for x, top, bottom in bar_specs:
        md.rounded_rectangle((x, top, x + bar_w, bottom), radius=radius, fill=255)

    grad = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    gp = grad.load()
    for y in range(280, 750):
        t = (y - 280) / (750 - 280)
        r = int(lerp(20, 14, t))
        g = int(lerp(224, 165, t))
        b = int(lerp(156, 233, t))
        for x in range(320, 710):
            gp[x, y] = (r, g, b, 255)

    # Subtle glow behind bars
    bar_glow = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    bar_glow.paste(grad, (0, 0), bars_mask)
    bar_glow = bar_glow.filter(ImageFilter.GaussianBlur(28))

    img = Image.alpha_composite(img, overlay)
    img = Image.alpha_composite(img, bar_glow)
    img.paste(grad, (0, 0), bars_mask)

    # Convert to pure RGB PNG (no alpha channel required by Xcode/iOS app icons)
    rgb = img.convert("RGB")
    rgb.save(OUT_PATH, format="PNG", optimize=True)
    print(f"Saved {OUT_PATH} ({rgb.size[0]}x{rgb.size[1]}, mode={rgb.mode})")


if __name__ == "__main__":
    main()
