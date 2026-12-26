import argparse
import json
from pathlib import Path


def overlap(a, b):
    width = min(a[0] + a[2], b[0] + b[2]) - max(a[0], b[0])
    height = min(a[1] + a[3], b[1] + b[3]) - max(a[1], b[1])
    if width <= 0 or height <= 0:
        return 0
    shared = width * height
    return shared / (a[2] * a[3] + b[2] * b[3] - shared)


def count_matches(labels, boxes):
    pairs = sorted(
        ((overlap(a, b), i, j) for i, a in enumerate(labels) for j, b in enumerate(boxes)),
        reverse=True,
    )
    used_labels, used_boxes = set(), set()
    for value, i, j in pairs:
        if value < 0.5:
            break
        if i not in used_labels and j not in used_boxes:
            used_labels.add(i)
            used_boxes.add(j)
    return len(used_labels)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("detections", type=Path, nargs="*", default=[Path("Output/detections.json")])
    parser.add_argument("--data", type=Path, default=Path("Data"))
    parser.add_argument("--threshold", type=float, default=0.5)
    parser.add_argument("--maps", action="store_true", help="also list every map")
    options = parser.parse_args()
    labels = json.loads((options.data / "labels.json").read_text())

    for path in options.detections:
        detections = json.loads(path.read_text())
        print(path)
        for kind in ("pdf", "png"):
            matched = labelled = found = 0
            rows = []
            for name, entry in sorted(labels.items()):
                boxes = [b[:4] for b in detections.get(f"{kind}-{name}", []) if b[4] >= options.threshold]
                count = count_matches(entry["boxes"], boxes)
                matched += count
                labelled += len(entry["boxes"])
                found += len(boxes)
                rows.append(f"    {name}: {count} of {len(entry['boxes'])} found, {len(boxes) - count} wrong")
            print(
                f"  {kind}: {100 * matched / max(1, labelled):.1f}% of areas found, "
                f"{100 * matched / max(1, found):.1f}% of boxes correct"
            )
            if options.maps:
                print("\n".join(rows))


if __name__ == "__main__":
    main()
