"""Makes the icons and the boot picture from the pictures in assets/graphics/pixelodge.

Run it again after replacing one of these pictures: python Misc/icons/make_icons.py
It needs Pillow: pip install pillow
"""

from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
SOURCE = ROOT / "assets/graphics/pixelodge"
ICONS = ROOT / "assets/graphics/icons"
TILE = (29, 29, 30, 255)  # "panel" of DESIGN.md
PAPER = (208, 208, 212, 255)  # "text" of DESIGN.md
BOOT_WIDTH = 1104


def fit(image: Image.Image, box: tuple[int, int]) -> Image.Image:
    """Resizes to fit into the box. Small pictures are only enlarged by whole numbers."""
    scale = min(box[0] / image.width, box[1] / image.height)
    if scale >= 1:
        scale = int(scale)
        return image.resize((image.width * scale, image.height * scale), Image.NEAREST)
    size = (max(1, round(image.width * scale)), max(1, round(image.height * scale)))
    return image.resize(size, Image.LANCZOS)


def paste_centered(target: Image.Image, image: Image.Image, center: tuple[float, float]) -> None:
    position = (round(center[0] - image.width / 2), round(center[1] - image.height / 2))
    target.alpha_composite(image, position)


def make_app_icon(logo: Image.Image, size: int) -> Image.Image:
    """The dark tile keeps the logo visible on light and on dark task bars."""
    tile = Image.new("RGBA", (size * 4, size * 4))
    ImageDraw.Draw(tile).rounded_rectangle(
        (0, 0, size * 4 - 1, size * 4 - 1), size * 4 * 0.16, fill=TILE
    )
    icon = tile.resize((size, size), Image.LANCZOS)
    inner = size if size < 24 else round(size * 0.9)
    paste_centered(icon, fit(logo, (inner, inner)), (size / 2, size / 2))
    return icon


def make_file_icon(logo: Image.Image, size: int) -> Image.Image:
    """The icon of .pxo files, a sheet of paper with the logo."""
    icon = Image.new("RGBA", (size, size))
    unit = size / 32
    corners = [(5, 1), (20, 1), (27, 8), (27, 31), (5, 31)]
    draw = ImageDraw.Draw(icon)
    line = max(1, round(unit))
    draw.polygon([(x * unit, y * unit) for x, y in corners], TILE, PAPER, line)
    draw.line([(20 * unit, unit), (20 * unit, 8 * unit), (27 * unit, 8 * unit)], PAPER, line)
    paste_centered(icon, fit(logo, (round(unit * 18), round(unit * 18))), (unit * 16, unit * 19))
    return icon


def save_ico(path: Path, images: list[Image.Image]) -> None:
    largest = images[-1]
    largest.save(path, sizes=[image.size for image in images], append_images=images[:-1])


def make_android_icons(logo: Image.Image) -> None:
    folder = ICONS / "android_icons"
    size = 432
    foreground = Image.new("RGBA", (size, size))
    paste_centered(foreground, fit(logo, (240, 240)), (size / 2, size / 2))
    foreground.save(folder / "android_adaptive_foreground.png")
    monochrome = Image.new("RGBA", (size, size), (255, 255, 255, 0))
    monochrome.putalpha(foreground.getchannel("A"))
    monochrome.save(folder / "android_adaptive_monochrome.png")
    Image.new("RGBA", (size, size), TILE).save(folder / "android_adaptive_background.png")
    make_app_icon(logo, 192).save(folder / "android_main_icon.png")


def make_boot_picture(logo: Image.Image, text: Image.Image) -> None:
    """The picture that is shown until the main window has loaded."""
    art = Image.open(SOURCE / "splash_art.png").convert("RGBA")
    height = round(art.height * BOOT_WIDTH / art.width)
    is_smaller = art.width < BOOT_WIDTH
    boot = art.resize((BOOT_WIDTH, height), Image.NEAREST if is_smaller else Image.LANCZOS)
    mark = fit(logo, (72, 72))
    name = fit(text, (400, 54))
    boot.alpha_composite(mark, (30, 24))
    boot.alpha_composite(name, (30 + mark.width + 12, 24 + (mark.height - name.height) // 2))
    boot.convert("RGB").save(ROOT / "assets/graphics/splash.png", optimize=True)


def main() -> None:
    logo = Image.open(SOURCE / "logo_icon.png").convert("RGBA")
    text = Image.open(SOURCE / "logo_text.png").convert("RGBA")
    make_app_icon(logo, 256).save(ICONS / "icon.png")
    make_app_icon(logo, 256).save(ROOT / "Misc/Clickable/click/icon.png")
    sizes = (16, 24, 32, 48, 64, 96, 128, 256)
    save_ico(ICONS / "icon.ico", [make_app_icon(logo, size) for size in sizes])
    save_ico(ICONS / "pxo.ico", [make_file_icon(logo, size) for size in (32, 48, 64, 128, 256)])
    large = make_app_icon(logo, 1024)
    large.save(
        ICONS / "icon.icns", append_images=[make_app_icon(logo, s) for s in (32, 64, 128, 256, 512)]
    )
    make_android_icons(logo)
    make_boot_picture(logo, text)


if __name__ == "__main__":
    main()
