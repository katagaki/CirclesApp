import argparse
import random
import time
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

import numpy as np
import torch

from dataset import Maps
from model import make_model


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("fold", type=int, help="fold to hold out, or -1 to train on every map")
    parser.add_argument("--steps", type=int, default=1000)
    parser.add_argument("--data", type=Path, default=Path("Data"))
    parser.add_argument("--output", type=Path, default=Path("Output"))
    parser.add_argument("--device", default="mps")
    options = parser.parse_args()

    random.seed(options.fold)
    torch.manual_seed(options.fold)
    np.random.seed(options.fold % 2**32)

    maps = Maps(options.data, options.fold)
    model = make_model().to(options.device).train()
    optimizer = torch.optim.AdamW(model.parameters(), 3e-4, weight_decay=1e-2)
    schedule = torch.optim.lr_scheduler.OneCycleLR(
        optimizer, 6e-4, total_steps=options.steps, pct_start=0.1
    )

    average = None
    started = time.time()
    with ThreadPoolExecutor(4) as pool:
        queue = []
        for step in range(options.steps):
            while len(queue) < 4:
                queue.append([pool.submit(maps.sample, name) for name in maps.pick(6)])
            batch = [item.result() for item in queue.pop(0)]
            images = [image.to(options.device) for image, _ in batch]
            targets = [
                {key: value.to(options.device) for key, value in target.items()}
                for _, target in batch
            ]
            loss = sum(model(images, targets).values())
            optimizer.zero_grad()
            loss.backward()
            torch.nn.utils.clip_grad_norm_(model.parameters(), 5)
            optimizer.step()
            schedule.step()
            average = loss.item() if average is None else 0.95 * average + 0.05 * loss.item()
            if step % 50 == 0:
                print(f"{step} loss {average:.3f} {time.time() - started:.0f}s", flush=True)

    options.output.mkdir(parents=True, exist_ok=True)
    path = options.output / f"AreaDetector-{options.fold}.pt"
    torch.save(model.state_dict(), path)
    print(f"Saved {path}")


if __name__ == "__main__":
    main()
