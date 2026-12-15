"""Run the bundled YOLOX-Nano ONNX on the COCO subset and dump compact
per-image candidate anchors for offline rule evaluation.

Reproduces the Android pipeline: top-left letterbox to 416x416 padded with
114, then one of several resize/preprocessing variants.

Usage: python -I run_model_dump.py <model.onnx> <coco_dir> <variant> <out.npz>
variants:
  bgr255_nearest   current app (Canvas.drawBitmap with null Paint = nearest)
  bgr255_bilinear  proposed (Paint FILTER_BITMAP_FLAG, cv2 INTER_LINEAR-like)
  rgbnorm_bilinear legacy YOLOX preprocessing (RGB/255, ImageNet mean/std)
"""
import json
import os
import sys

import numpy as np
import onnxruntime as ort
from PIL import Image

SIZE = 416
MEAN = np.array([0.485, 0.456, 0.406], dtype=np.float32)
STD = np.array([0.229, 0.224, 0.225], dtype=np.float32)


def resize_nearest(img, nw, nh):
    h, w = img.shape[:2]
    xs = np.minimum(((np.arange(nw) + 0.5) * (w / nw)).astype(np.int64), w - 1)
    ys = np.minimum(((np.arange(nh) + 0.5) * (h / nh)).astype(np.int64), h - 1)
    return img[ys][:, xs]


def resize_bilinear(img, nw, nh):
    # cv2.INTER_LINEAR semantics (half-pixel centres, 2x2 taps, no antialias),
    # which is also what Skia kLinear sampling does without mipmaps.
    h, w = img.shape[:2]
    fx = (np.arange(nw) + 0.5) * (w / nw) - 0.5
    fy = (np.arange(nh) + 0.5) * (h / nh) - 0.5
    fx = np.clip(fx, 0, w - 1)
    fy = np.clip(fy, 0, h - 1)
    x0 = np.floor(fx).astype(np.int64)
    y0 = np.floor(fy).astype(np.int64)
    x1 = np.minimum(x0 + 1, w - 1)
    y1 = np.minimum(y0 + 1, h - 1)
    ax = (fx - x0)[None, :, None]
    ay = (fy - y0)[:, None, None]
    im = img.astype(np.float32)
    top = im[y0][:, x0] * (1 - ax) + im[y0][:, x1] * ax
    bot = im[y1][:, x0] * (1 - ax) + im[y1][:, x1] * ax
    out = top * (1 - ay) + bot * ay
    return np.clip(np.rint(out), 0, 255).astype(np.uint8)


def letterbox(rgb, mode):
    h, w = rgb.shape[:2]
    r = min(SIZE / w, SIZE / h)
    nw, nh = max(1, int(w * r)), max(1, int(h * r))
    resized = resize_nearest(rgb, nw, nh) if mode == "nearest" else resize_bilinear(rgb, nw, nh)
    canvas = np.full((SIZE, SIZE, 3), 114, dtype=np.uint8)
    canvas[:nh, :nw] = resized
    return canvas, r


def to_input(canvas_rgb, prep):
    if prep == "bgr255":
        x = canvas_rgb[:, :, ::-1].astype(np.float32)
    else:
        x = (canvas_rgb.astype(np.float32) / 255.0 - MEAN) / STD
    return np.ascontiguousarray(x.transpose(2, 0, 1)[None])


def main():
    model, coco_dir, variant, out_path = sys.argv[1:5]
    prep, mode = variant.split("_")
    meta = json.load(open(os.path.join(coco_dir, "subset.json")))
    gt = meta["gt"]
    so = ort.SessionOptions()
    so.intra_op_num_threads = 4
    sess = ort.InferenceSession(model, so, providers=["CPUExecutionProvider"])
    ids, ratios, cands = [], [], []
    for k, (iid, g) in enumerate(sorted(gt.items(), key=lambda kv: int(kv[0]))):
        path = os.path.join(coco_dir, "val2017", g["file"])
        if not os.path.exists(path):
            continue
        rgb = np.asarray(Image.open(path).convert("RGB"))
        canvas, r = letterbox(rgb, mode)
        out = sess.run(None, {"images": to_input(canvas, prep)})[0][0]  # (3549, 85)
        keep = out[:, 4] >= 0.05
        idx = np.nonzero(keep)[0].astype(np.int32)
        cands.append(np.concatenate([idx[:, None].astype(np.float32), out[keep]], axis=1))
        ids.append(int(iid))
        ratios.append(r)
        if k % 100 == 0:
            print(variant, k, flush=True)
    lens = np.array([c.shape[0] for c in cands], dtype=np.int64)
    flat = np.concatenate(cands, axis=0) if cands else np.zeros((0, 86), np.float32)
    np.savez_compressed(out_path, ids=np.array(ids), ratios=np.array(ratios, np.float32), lens=lens, flat=flat)
    print("saved", out_path, len(ids), "images", flat.shape, flush=True)


if __name__ == "__main__":
    main()
