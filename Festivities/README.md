# Festivities

Builds and scores the models CiRCLES uses to find spaces on imported event maps.

| Model in `Apple/App/Resources` | Used for | Built by |
| --- | --- | --- |
| `AreaDetector.mlpackage` | Booths and areas on maps from other events | `Training/` |
| `number-cnn.bin`, `block-cnn.bin` | Space numbers and block letters on doujin event maps | `Sources/TrainGlyphs` |

The Swift tools link to the app's own source files, so scores always describe what ships.

## Input data

Maps and labels belong to their events and are not in the repository. Put them in `Data/`, which Git ignores:

```
Data/labels.json          {"map": {"fold": 0, "boxes": [[x, y, width, height], …]}, …}
Data/images/pdf-map.png   the page drawn from its PDF, 2000 px wide
Data/images/png-map.png   the same page as a 1000 px wide image
```

Boxes are measured from the top left, on a page scaled to 1000 wide. Folds run from 0 to 3. Keep pages from the same event in the same fold.

## Area detector

Run from this folder, with Python 3.12 on an Apple silicon Mac:

```sh
python3.12 -m venv .venv && source .venv/bin/activate
pip install -r Training/requirements.txt

for fold in 0 1 2 3; do
  python Training/train.py $fold
  python Training/export.py Output/AreaDetector-$fold.pt
done

swift run -c release EvaluateAreas --runs 3
python Training/score.py --maps
```

Each map is scored by the model that never saw it in training. A box counts when it overlaps its label by at least half.

Scores on 23 December 2026, over 56 maps:

| | Areas found | Boxes correct |
| --- | ---: | ---: |
| PDF | 77.7% | 59.4% |
| Image | 77.1% | 59.9% |

`EvaluateAreas` also takes `--units all|ane|gpu`, `--data`, `--models`, `--output`, and `--model` to run one model on every map. Scoring a model on maps it was trained on gives inflated results.

The app ships fold 1. To replace it, copy an exported model to `Apple/App/Resources/AreaDetector.mlpackage`. `train.py -1` trains on every map, but leaves none to score it with.

## Glyph models

These train on generated letters and need no input data:

```sh
swift run -c release TrainGlyphs Output
```
