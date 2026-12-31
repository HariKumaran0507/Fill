"""Draws the app icon: a white water drop, partly filled, on the accent blue. Needs Pillow."""
import json
import math
from pathlib import Path

from PIL import Image, ImageChops, ImageCms, ImageDraw

SIZE = 1024
SCALE = 4  # supersampling for antialiasing
BLUE = (0, 85, 170)
FOLDER = Path(__file__).resolve().parent.parent / "FillApp/Resources/Assets.xcassets/AppIcon.appiconset"
CENTER_X, CENTER_Y, RADIUS = 512, 608, 252  # the round bottom of the drop
TIP = 448  # apex height above the centre


def drop_mask(inset):
    """A circle plus the two tangents to its apex, shrunk evenly by `inset`."""
    radius = RADIUS - inset
    tip = TIP * radius / RADIUS
    side = radius * math.sqrt(1 - (radius / tip) ** 2)
    rise = radius * radius / tip
    mask = Image.new("L", (SIZE * SCALE, SIZE * SCALE), 0)
    draw = ImageDraw.Draw(mask)

    def point(x, y):
        return (x * SCALE, y * SCALE)

    draw.ellipse([point(CENTER_X - radius, CENTER_Y - radius), point(CENTER_X + radius, CENTER_Y + radius)], 255)
    draw.polygon([
        point(CENTER_X, CENTER_Y - tip),
        point(CENTER_X + side, CENTER_Y - rise),
        point(CENTER_X - side, CENTER_Y - rise),
    ], 255)
    return mask


def water_mask(level):
    """Everything below a gently waved surface."""
    mask = Image.new("L", (SIZE * SCALE, SIZE * SCALE), 0)
    surface = [(x * SCALE, (level - 22 * math.sin((x - CENTER_X) / 76)) * SCALE) for x in range(SIZE + 1)]
    ImageDraw.Draw(mask).polygon(surface + [(SIZE * SCALE, SIZE * SCALE), (0, SIZE * SCALE)], 255)
    return mask


def icon():
    ring = ImageChops.subtract(drop_mask(0), drop_mask(36))
    water = ImageChops.multiply(drop_mask(74), water_mask(590))
    white = ImageChops.lighter(ring, water).resize((SIZE, SIZE), Image.LANCZOS)
    image = Image.new("RGB", (SIZE, SIZE), BLUE)
    image.paste((255, 255, 255), (0, 0), white)
    return image


if __name__ == "__main__":
    path = FOLDER / "AppIcon.png"
    srgb = ImageCms.ImageCmsProfile(ImageCms.createProfile("sRGB")).tobytes()
    icon().save(path, icc_profile=srgb, optimize=True)
    contents = {
        "images": [{"filename": path.name, "idiom": "universal", "platform": "ios", "size": "1024x1024"}],
        "info": {"author": "xcode", "version": 1},
    }
    (FOLDER / "Contents.json").write_text(json.dumps(contents, indent=2) + "\n", newline="\n")
    with Image.open(path) as saved:
        assert saved.size == (SIZE, SIZE) and saved.mode == "RGB" and "transparency" not in saved.info
        print(path.name, saved.size, saved.mode, saved.getpixel((0, 0)), path.stat().st_size, "bytes")
