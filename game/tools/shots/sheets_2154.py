"""#2154: contact sheets of the Level 1 walk. Usage: python sheets_2154.py <folder of walk pictures> <out prefix>"""
import sys
from pathlib import Path

from PIL import Image, ImageDraw

COLS, ROWS, W, H = 3, 4, 640, 360


def main() -> None:
    folder, prefix = Path(sys.argv[1]), sys.argv[2]
    order = {"o": 0, "c": 1, "b": 2, "g": 3, "p": 4}
    files = sorted(folder.glob("*.png"), key=lambda f: (order.get(f.stem[0], 9), f.stem))
    for page in range(0, len(files), COLS * ROWS):
        sheet = Image.new("RGB", (COLS * W, ROWS * H), "black")
        for i, file in enumerate(files[page:page + COLS * ROWS]):
            tile = Image.open(file).convert("RGB").resize((W, H), Image.LANCZOS)
            draw = ImageDraw.Draw(tile)
            draw.rectangle((0, 0, 60, 22), fill="black")
            draw.text((6, 5), file.stem, fill="white")
            sheet.paste(tile, ((i % COLS) * W, (i // COLS) * H))
        out = f"{prefix}{page // (COLS * ROWS) + 1}.png"
        sheet.save(out, optimize=True)
        print(out)


if __name__ == "__main__":
    main()
