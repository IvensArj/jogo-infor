"""Monta e verifica as poses da Zahra. Requer Python 3.10+ e Pillow."""

from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path

from PIL import Image


SOURCE = Path(__file__).with_name("zahra_locomotion")
ATLAS = Path(__file__).resolve().parents[2] / "assets/sprites/player/zahra_locomotion.png"


def read_palette():
    colors = {}
    for line in (SOURCE / "paleta.gpl").read_text(encoding="utf-8").splitlines():
        fields = line.split()
        if len(fields) >= 4 and fields[0].isdigit():
            colors[" ".join(fields[3:])] = tuple(map(int, fields[:3]))
    return colors


def is_connected(image):
    alpha = image.getchannel("A")
    pixels = {(x, y) for y in range(image.height) for x in range(image.width)
              if alpha.getpixel((x, y)) == 255}
    pending = [pixels.pop()]
    while pending:
        x, y = pending.pop()
        for dx in (-1, 0, 1):
            for dy in (-1, 0, 1):
                neighbor = (x + dx, y + dy)
                if neighbor in pixels:
                    pixels.remove(neighbor)
                    pending.append(neighbor)
    return not pixels


def validate_frame(frame, palette, floor, support):
    width, height = frame.size
    colors = frame.getcolors(width * height)
    if any(color[3] not in (0, 255) for _, color in colors):
        raise ValueError("use transparência binária na grade")
    colors_used = {(r, g, b) for _, (r, g, b, alpha) in colors if alpha == 255}
    if outside := colors_used - palette:
        raise ValueError(f"cores fora da paleta: {sorted(outside)}")

    box = frame.getbbox()
    if box is None or box[0] < 2 or box[1] < 2 or box[2] > width - 2 or box[3] > height - 2:
        raise ValueError("silhueta vazia ou encostada na borda da célula")
    if box[3] > floor or (bool(support) != (box[3] == floor)):
        raise ValueError("a sola visível diverge da linha de chão ou da marca de voo")
    for foot, (x, y) in support.items():
        if y != floor - 1 or not 0 <= x < width or frame.getpixel((x, y))[3] != 255:
            raise ValueError(f"apoio {foot} fora da sola: {(x, y)}")
    if not is_connected(frame):
        raise ValueError("há pixels soltos na silhueta")


def validate_contacts(frame, markings, boot_colors):
    left, _, right, _ = frame.getbbox()
    for key in ("palm", "wall_foot", "kick_foot"):
        if key not in markings:
            continue
        x, y = markings[key]
        edge = left if key == "kick_foot" else right - 1
        if x != edge or not 0 <= y < frame.height or frame.getpixel((x, y))[3] != 255:
            raise ValueError(f"contato {key} fora do contorno: {(x, y)}")
    palm = markings.get("palm")
    if "wall_foot" in markings and (palm is None or markings["wall_foot"][0] != palm[0]):
        raise ValueError("palma e antepé precisam tocar a mesma face da parede")

    for foot, (x, y) in markings.get("swing", {}).items():
        if (foot in markings["support"] or not 0 <= x < frame.width
                or not 0 <= y < frame.getbbox()[3] - 1 or frame.getpixel((x, y)) not in boot_colors):
            raise ValueError(f"a bota {foot} em balanço precisa estar visível acima do chão")


def validate_gait(frames, motion_direction):
    half = len(frames) // 2
    if len(frames) % 2 or half < 2:
        raise ValueError("uma passada precisa de duas metades com o mesmo número de quadros")
    tracks_swing = any("swing" in frame for frame in frames)
    for start, foot, swing_foot in ((0, "A", "B"), (half, "B", "A")):
        arc = frames[start:start + half]
        contacts = [frame["support"][foot][0] for frame in arc if foot in frame["support"]]
        if foot not in arc[0]["support"] or len(contacts) < 2:
            raise ValueError(f"falta a primeira chegada ou o apoio contínuo da perna {foot}")
        support_steps = [(a - b) * motion_direction for a, b in zip(contacts, contacts[1:])]
        if any(step <= 0 for step in support_steps):
            raise ValueError(f"o apoio da perna {foot} deve compensar o deslocamento do corpo")
        if tracks_swing:
            end = frames[(start + half) % len(frames)]
            if swing_foot not in arc[0]["support"] or swing_foot not in end["support"]:
                raise ValueError(f"faltam os contatos antes e depois do balanço da perna {swing_foot}")
            if foot not in end["support"]:
                raise ValueError(f"falta o último contato da perna {foot} durante a troca de apoio")
            transfer = (contacts[-1] - end["support"][foot][0]) * motion_direction
            if not 0 < transfer <= max(support_steps) + 1:
                raise ValueError(f"a sola da perna {foot} dá um salto na troca de apoio")
            travel = [arc[0]["support"][swing_foot][0]]
            for frame in arc[1:]:
                if set(frame.get("swing", {})) != {swing_foot} or foot not in frame["support"]:
                    raise ValueError(f"a perna {swing_foot} deve avançar sobre o apoio da perna {foot}")
                travel.append(frame["swing"][swing_foot][0])
            if (any((b - a) * motion_direction < 0 for a, b in zip(travel, travel[1:]))
                    or (travel[1] - contacts[1]) * motion_direction >= 0
                    or (travel[-1] - contacts[-1]) * motion_direction <= 0):
                raise ValueError(f"a perna {swing_foot} deve passar de trás para a frente do apoio")


def load_sheet(name, width, height):
    with Image.open(SOURCE / f"{name}.png") as file:
        sheet = file.convert("RGBA")
    if sheet.size != (width, height):
        raise ValueError(f"{name}.png precisa medir {width} × {height}")
    return sheet


def validate_upper_pose(frame, reference, offset):
    dx, dy = offset
    height = reference.height + dy
    expected = Image.new("RGBA", (frame.width, height))
    expected.paste(reference, (dx, dy))
    if frame.crop((0, 0, frame.width, height)).tobytes() != expected.tobytes():
        raise ValueError("o contorno da cabeça, do pescoço ou da gola diverge da pose de referência")


def assemble():
    model = json.loads((SOURCE / "modelo.json").read_text(encoding="utf-8"))
    cell = model["cell"]
    floor = model["origin"][1]
    clips = model["clips"]
    named_colors = read_palette()
    palette = set(named_colors.values())
    boot_colors = {(*rgb, 255) for name, rgb in named_colors.items() if name.startswith("bota ")}
    with Image.open(SOURCE / "repouso.png") as file:
        neutral = file.convert("RGBA")
    if neutral.size != (cell, cell):
        raise ValueError(f"repouso.png precisa ter uma célula de {cell} × {cell}")
    validate_frame(neutral, palette, floor, {"base": (model["origin"][0], floor - 1)})
    eye = neutral.crop(model["eye_box"])
    if hashlib.sha256(eye.tobytes()).hexdigest() != model["eye_sha256"]:
        raise ValueError("o olho da pose-base diverge do repouso original")

    head_left, head_top = model["head_box"][:2]
    head = neutral.crop(model["head_box"])
    columns = max(len(clip["frames"]) for clip in clips.values())
    atlas = Image.new("RGBA", (columns * cell, len(clips) * cell))
    for row, (name, clip) in enumerate(clips.items()):
        frames = clip["frames"]
        if "stride_pixels" in clip:
            validate_gait(frames, clip.get("motion_direction", 1))
        sheet = load_sheet(name, cell * len(frames), cell)
        upper = clip.get("upper_pose")
        if upper:
            reference_name = upper["animation"]
            reference_row = list(clips).index(reference_name)
            reference_index = upper["frame"] - 1
            reference_frames = clips[reference_name]["frames"]
            if reference_row >= row or not 0 <= reference_index < len(reference_frames):
                raise ValueError(f"{name}: selecione um quadro de referência de uma animação anterior")
            x, y = reference_index * cell, reference_row * cell
            reference = atlas.crop((x, y, x + cell, y + upper["rows"]))
            base_x, base_y = reference_frames[reference_index]["head"]
        for column, markings in enumerate(frames):
            dx, dy = markings["head"]
            support = markings["support"]
            frame = sheet.crop((column * cell, 0, (column + 1) * cell, cell))
            if not clip.get("full_pose", False):
                frame.alpha_composite(head, (head_left + dx, head_top + dy))
            try:
                validate_frame(frame, palette, floor, support)
                validate_contacts(frame, markings, boot_colors)
                if upper:
                    validate_upper_pose(frame, reference, (dx - base_x, dy - base_y))
                x0, y0, x1, y1 = model["eye_box"]
                if frame.crop((x0 + dx, y0 + dy, x1 + dx, y1 + dy)).tobytes() != eye.tobytes():
                    raise ValueError("o olho diverge da pose-base")
            except ValueError as exc:
                raise ValueError(f"{name} quadro {column + 1}: {exc}") from exc
            atlas.paste(frame, (column * cell, row * cell))
    return atlas, sum(len(clip["frames"]) for clip in clips.values())


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=Path, default=ATLAS)
    parser.add_argument("--check", action="store_true", help="compara a folha em uso sem regravá-la")
    options = parser.parse_args()
    try:
        atlas, frames = assemble()
        if options.check:
            with Image.open(options.output) as file:
                active = file.convert("RGBA")
            if active.size != atlas.size or active.tobytes() != atlas.tobytes():
                raise ValueError("a folha do jogo diverge das fontes. Execute novamente sem --check")
        else:
            atlas.save(options.output)
    except (OSError, ValueError) as exc:
        parser.exit(1, f"{exc}\n")
    print(f"Zahra: {frames} quadros verificados.")


if __name__ == "__main__":
    main()
