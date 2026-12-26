from torchvision.models import resnet18
from torchvision.models.detection import FCOS
from torchvision.models.detection.anchor_utils import AnchorGenerator
from torchvision.models.detection.backbone_utils import BackboneWithFPN
from torchvision.models.detection.fcos import FCOSHead

TILE = 640


def make_model(pretrained=True):
    resnet = resnet18(weights="IMAGENET1K_V1" if pretrained else None)
    layers = {f"layer{i}": str(i - 1) for i in range(1, 5)}
    backbone = BackboneWithFPN(resnet, layers, [64, 128, 256, 512], 96)
    anchors = AnchorGenerator(
        sizes=((8,), (16,), (32,), (64,), (128,)), aspect_ratios=((1.0,),) * 5
    )
    return FCOS(
        backbone,
        2,
        anchor_generator=anchors,
        head=FCOSHead(96, 1, 2, num_convs=2),
        min_size=TILE,
        max_size=4000,
    )
