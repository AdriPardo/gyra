"""Writes the Google Play icon (512x512) and feature graphic (1024x500).

Run from the repo root after the app icon exists:
    python3 tool/play_graphics.py
Needs Pillow and the Inter fonts (fonts-inter).
"""
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = 'android/fastlane/metadata/android'
FONT = '/usr/share/fonts/opentype/inter/'
TAGLINES = {
    'es-ES': ('Gira el aro.', 'Atrapa el color.'),
    'en-US': ('Spin the ring.', 'Catch the color.'),
}
COLORS = [(255, 77, 94), (255, 196, 61), (61, 214, 140), (77, 148, 255), (176, 102, 255)]


def gradient(w, h, top, bottom):
    col = Image.new('RGB', (1, h))
    for y in range(h):
        t = y / (h - 1)
        col.putpixel((0, y), tuple(int(a + (b - a) * t) for a, b in zip(top, bottom)))
    return col.resize((w, h))


def feature(lines):
    w, h = 1024, 500
    img = gradient(w, h, (27, 36, 82), (6, 20, 44)).convert('RGBA')
    glow = Image.new('RGBA', (w // 4, h // 4), (0, 0, 0, 0))
    ImageDraw.Draw(glow).ellipse((150, 10, 250, 115), fill=(61, 74, 138, 120))
    img.alpha_composite(glow.filter(ImageFilter.GaussianBlur(10)).resize((w, h)))
    ring = Image.open('assets/branding/app_icon_foreground.png').convert('RGBA')
    ring = ring.resize((560, 560), Image.LANCZOS)
    img.alpha_composite(ring, (w - 560 + 10, (h - 560) // 2 - 20))
    d = ImageDraw.Draw(img)
    title = ImageFont.truetype(FONT + 'InterDisplay-Black.otf', 150)
    x = 64
    for i, ch in enumerate('GYRA'):
        d.text((x, 92), ch, font=title, fill=COLORS[i])
        x += d.textlength(ch, font=title) + 4
    sub = ImageFont.truetype(FONT + 'InterDisplay-Bold.otf', 44)
    d.text((68, 290), lines[0], font=sub, fill=(244, 241, 234))
    d.text((68, 345), lines[1], font=sub, fill=(255, 196, 61))
    return img.convert('RGB')


def main():
    icon = Image.open('assets/branding/app_icon.png').convert('RGB').resize((512, 512), Image.LANCZOS)
    for locale, lines in TAGLINES.items():
        base = f'{ROOT}/{locale}/images'
        icon.save(f'{base}/icon.png')
        feature(lines).save(f'{base}/featureGraphic.png')


if __name__ == '__main__':
    main()
