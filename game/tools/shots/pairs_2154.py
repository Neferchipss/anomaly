"""#2154: one before | after picture per fix, from the two walk folders in game/proof_out."""
from PIL import Image, ImageDraw

W, H = 960, 540
PAIRS = {
    "exit-door": ["p08"],
    "signs": ["o05", "g05"],
    "opening-walls": ["o04", "o07", "o11"],
    "yard-light": ["g04"],
    "pit-light": ["p04", "p06"],
}


def main() -> None:
    for name, stops in PAIRS.items():
        sheet = Image.new("RGB", (W * 2, H * len(stops)), "black")
        for row, stop in enumerate(stops):
            for col, side in enumerate(("before", "after")):
                tile = Image.open(f"game/proof_out/walk_{side}/{stop}.png").convert("RGB").resize((W, H), Image.LANCZOS)
                draw = ImageDraw.Draw(tile)
                draw.rectangle((0, 0, 110, 22), fill="black")
                draw.text((6, 5), f"{stop} {side}", fill="white")
                sheet.paste(tile, (col * W, row * H))
        sheet.save(f"game/proof_out/task-2154-pair-{name}.png", optimize=True)
        print(name)


if __name__ == "__main__":
    main()
