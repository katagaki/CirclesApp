import json
import math
import random

import numpy as np
import torch
from PIL import Image, ImageEnhance

from model import TILE


class Maps:
    def __init__(self, directory, held_out):
        labels = json.loads((directory / "labels.json").read_text())
        self.names = [name for name, entry in labels.items() if entry["fold"] != held_out]
        self.boxes = {name: labels[name]["boxes"] for name in self.names}
        self.images = {
            name: Image.open(directory / "images" / f"pdf-{name}.png").convert("RGB")
            for name in self.names
        }
        self.weights = [min(60, max(8, len(self.boxes[name]))) ** 0.5 for name in self.names]

    def pick(self, count):
        return random.choices(self.names, self.weights, k=count)

    def sample(self, name):
        image, boxes = self.images[name], self.boxes[name]
        unit = 1000 / image.width
        scale = math.exp(random.uniform(math.log(0.5), math.log(2))) * unit
        if scale * image.width < TILE * 0.9:
            scale = TILE * 0.9 / image.width
        size = TILE / scale
        left, top = self.position(image, boxes, unit, size)

        crop = self.crop(image, left, top, size)
        crop = crop.resize(
            (TILE, TILE), Image.BILINEAR if random.random() < 0.5 else Image.LANCZOS
        )
        targets = []
        for x, y, width, height in boxes:
            full = [
                (x / unit - left) * scale,
                (y / unit - top) * scale,
                ((x + width) / unit - left) * scale,
                ((y + height) / unit - top) * scale,
            ]
            box = [max(0, full[0]), max(0, full[1]), min(TILE, full[2]), min(TILE, full[3])]
            shown = [box[2] - box[0], box[3] - box[1]]
            area = (full[2] - full[0]) * (full[3] - full[1])
            if min(shown) > 3 and shown[0] * shown[1] > 0.5 * area:
                targets.append(box)

        crop, targets = self.augment(crop, targets)
        pixels = np.asarray(crop).astype(np.float32) / 255
        if random.random() < 0.4:
            pixels = pixels[:, :, np.random.permutation(3)]
        if random.random() < 0.12:
            pixels = 1 - pixels
        return torch.from_numpy(pixels.copy()).permute(2, 0, 1), {
            "boxes": torch.tensor(targets, dtype=torch.float32).reshape(-1, 4),
            "labels": torch.ones(len(targets), dtype=torch.int64),
        }

    @staticmethod
    def position(image, boxes, unit, size):
        if random.random() < 0.8 and boxes:
            x, y, width, height = random.choice(boxes)
            center_x = (x + width / 2) / unit + random.uniform(-0.4, 0.4) * size
            center_y = (y + height / 2) / unit + random.uniform(-0.4, 0.4) * size
        else:
            center_x = random.uniform(0, image.width)
            center_y = random.uniform(0, image.height)
        return (
            min(max(center_x - size / 2, 0), max(0, image.width - size)),
            min(max(center_y - size / 2, 0), max(0, image.height - size)),
        )

    @staticmethod
    def crop(image, left, top, size):
        right, bottom = left + size, top + size
        if right <= image.width and bottom <= image.height:
            return image.crop((round(left), round(top), round(right), round(bottom)))
        page = Image.new("RGB", (round(size), round(size)), "white")
        right, bottom = min(image.width, round(right)), min(image.height, round(bottom))
        page.paste(image.crop((round(left), round(top), right, bottom)), (0, 0))
        return page

    @staticmethod
    def augment(crop, boxes):
        if random.random() < 0.5:
            crop = crop.transpose(Image.FLIP_LEFT_RIGHT)
            boxes = [[TILE - x1, y0, TILE - x0, y1] for x0, y0, x1, y1 in boxes]
        for _ in range(random.choice([0, 0, 1, 3])):
            crop = crop.transpose(Image.ROTATE_90)
            boxes = [[y0, TILE - x1, y1, TILE - x0] for x0, y0, x1, y1 in boxes]
        for enhance in (ImageEnhance.Color, ImageEnhance.Contrast, ImageEnhance.Brightness):
            crop = enhance(crop).enhance(random.uniform(0.6, 1.4))
        return crop, boxes
