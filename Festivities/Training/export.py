import argparse
from pathlib import Path

import coremltools as ct
import coremltools.optimize.coreml as cto
import torch
import torch.nn.functional as F
from torch import nn

from model import make_model

SIZE = 1024
STRIDES = (4, 8, 16, 32, 64)


class ExportModel(nn.Module):
    def __init__(self, model):
        super().__init__()
        self.backbone = model.backbone
        self.classifier = model.head.classification_head
        self.regressor = model.head.regression_head
        self.register_buffer("mean", torch.tensor([0.485, 0.456, 0.406])[None, :, None, None])
        self.register_buffer("std", torch.tensor([0.229, 0.224, 0.225])[None, :, None, None])
        both = self.classifier.cls_logits
        self.logits = nn.Conv2d(both.in_channels, 1, both.kernel_size, both.stride, both.padding)
        with torch.no_grad():
            self.logits.weight.copy_(both.weight[1:2])
            self.logits.bias.copy_(both.bias[1:2])

    def forward(self, image):
        fpn = self.backbone.fpn
        features = self.backbone.body((image - self.mean) / self.std).values()
        layers = [block(feature) for block, feature in zip(fpn.inner_blocks, features)]
        for i in (2, 1, 0):
            layers[i] = layers[i] + F.interpolate(layers[i + 1], scale_factor=2.0, mode="nearest")
        layers = [block(layer) for block, layer in zip(fpn.layer_blocks, layers)]
        layers.append(F.max_pool2d(layers[-1], 1, 2, 0))

        scores, deltas = [], []
        for layer, stride in zip(layers, STRIDES):
            cells = (SIZE // stride) ** 2
            logits = self.logits(self.classifier.conv(layer))
            features = self.regressor.conv(layer)
            # Scaling sides by the anchor here gives wrong boxes on the Neural Engine; the app does it.
            sides = F.relu(self.regressor.bbox_reg(features))
            centerness = self.regressor.bbox_ctrness(features)
            score = torch.sqrt(torch.sigmoid(logits) * torch.sigmoid(centerness))
            scores.append(score.reshape(1, cells))
            deltas.append(sides.permute(0, 2, 3, 1).reshape(1, cells, 4))
        return torch.cat(scores, 1), torch.cat(deltas, 1)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("weights", type=Path)
    parser.add_argument("output", type=Path, nargs="?")
    options = parser.parse_args()

    model = make_model(pretrained=False)
    model.load_state_dict(torch.load(options.weights, map_location="cpu"))
    with torch.no_grad():
        traced = torch.jit.trace(ExportModel(model.eval()).eval(), torch.rand(1, 3, SIZE, SIZE))
    image = ct.ImageType(
        "image", shape=(1, 3, SIZE, SIZE), scale=1 / 255, color_layout=ct.colorlayout.RGB
    )
    converted = ct.convert(
        traced,
        inputs=[image],
        outputs=[ct.TensorType("scores"), ct.TensorType("deltas")],
        minimum_deployment_target=ct.target.iOS18,
        compute_precision=ct.precision.FLOAT16,
    )
    quantizer = cto.OpLinearQuantizerConfig(mode="linear_symmetric")
    config = cto.OptimizationConfig(global_config=quantizer)
    path = options.output or options.weights.with_suffix(".mlpackage")
    cto.linear_quantize_weights(converted, config=config).save(str(path))
    print(f"Saved {path}")


if __name__ == "__main__":
    main()
