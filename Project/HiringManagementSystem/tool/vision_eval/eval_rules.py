"""Evaluate proctoring decode rules on dumped YOLOX-Nano candidates.

Usage: python -I eval_rules.py <coco_dir> <dump.npz> [<dump2.npz> ...]
"""
import json
import os
import sys

import numpy as np

SIZE = 416
PERSON_CLS, PHONE_CLS = 0, 67
COCO_PERSON, COCO_PHONE = 1, 77

gx, gy, st = [], [], []
for s in (8, 16, 32):
    g = SIZE // s
    for y in range(g):
        for x in range(g):
            gx.append(x)
            gy.append(y)
            st.append(s)
GX, GY, ST = (np.array(a, dtype=np.float32) for a in (gx, gy, st))


def decode_boxes(c, r, w, h):
    idx = c[:, 0].astype(np.int64)
    raw = c[:, 1:]
    s = ST[idx]
    cx = (raw[:, 0] + GX[idx]) * s
    cy = (raw[:, 1] + GY[idx]) * s
    bw = np.exp(np.clip(raw[:, 2], -10, 10)) * s
    bh = np.exp(np.clip(raw[:, 3], -10, 10)) * s
    l = np.clip((cx - bw / 2) / r, 0, w)
    t = np.clip((cy - bh / 2) / r, 0, h)
    rr = np.clip((cx + bw / 2) / r, 0, w)
    b = np.clip((cy + bh / 2) / r, 0, h)
    return np.stack([l, t, rr, b], 1), raw[:, 4], raw[:, 5:]


def iou(a, b):
    x1, y1 = max(a[0], b[0]), max(a[1], b[1])
    x2, y2 = min(a[2], b[2]), min(a[3], b[3])
    inter = max(0.0, x2 - x1) * max(0.0, y2 - y1)
    if inter <= 0:
        return 0.0, 0.0
    aa = (a[2] - a[0]) * (a[3] - a[1])
    ab = (b[2] - b[0]) * (b[3] - b[1])
    return inter / (aa + ab - inter), inter / max(1e-6, min(aa, ab))


def nms(boxes, scores, iou_thr, ios_thr=None):
    order = np.argsort(-scores)
    kept = []
    for i in order:
        ok = True
        for j in kept:
            io, ios = iou(boxes[i], boxes[j])
            if io > iou_thr or (ios_thr is not None and ios > ios_thr):
                ok = False
                break
        if ok:
            kept.append(i)
    return kept


def load(dump):
    d = np.load(dump)
    flat = d["flat"]
    out, off = {}, 0
    for iid, r, n in zip(d["ids"], d["ratios"], d["lens"]):
        out[int(iid)] = (float(r), flat[off:off + n])
        off += n
    return out


def size_bucket(area):
    return "small" if area < 32 * 32 else ("medium" if area < 96 * 96 else "large")


def main():
    coco_dir = sys.argv[1]
    meta = json.load(open(os.path.join(coco_dir, "subset.json")))
    sets, gt = meta["sets"], meta["gt"]
    for dump in sys.argv[2:]:
        data = load(dump)
        print("\n=====", os.path.basename(dump), "images", len(data))
        decoded = {}
        for iid, (r, c) in data.items():
            g = gt[str(iid)]
            boxes, obj, cls = decode_boxes(c, r, g["w"], g["h"])
            decoded[iid] = (boxes, obj, cls)

        # ---------------- phone rules ----------------
        def phone_dets(iid, thr, gate, multi=True):
            boxes, obj, cls = decoded[iid]
            score = obj * cls[:, PHONE_CLS]
            m = score >= thr
            if gate == "top":
                m &= np.argmax(cls, 1) == PHONE_CLS
            elif gate.startswith("ratio"):
                k = float(gate[5:])
                m &= cls[:, PHONE_CLS] >= k * cls.max(1)
            elif gate == "none":
                pass
            ii = np.nonzero(m)[0]
            if len(ii) == 0:
                return []
            if not multi:
                j = ii[np.argmax(score[ii])]
                return [(boxes[j], score[j])]
            kept = nms(boxes[ii], score[ii], 0.45)
            return [(boxes[ii[k]], score[ii[k]]) for k in kept]

        def gt_phones(iid, min_area=0):
            return [
                a for a in gt[str(iid)]["anns"]
                if a["cat"] == COCO_PHONE and not a["crowd"] and a["area"] >= min_area
            ]

        neg_ids = [i for i in sets["phone_neg"] + sets["person_1"] + sets["person_2p"] if i in decoded]
        pos_ids = [i for i in sets["phone_pos"] if i in decoded]
        print("phone positives", len(pos_ids), "negatives", len(neg_ids))
        print(f"{'gate':>9} {'thr':>5} | img-recall all  S   M   L | box-recall M+L | multi(>=2 M+L) | FP-img neg | FP-img confusers")
        for gate in ("top", "ratio0.7", "ratio0.5", "ratio0.3", "none"):
            for thr in (0.25, 0.30, 0.35, 0.40, 0.45, 0.55):
                hit = {"all": [0, 0], "small": [0, 0], "medium": [0, 0], "large": [0, 0]}
                box_hit = [0, 0]
                multi = [0, 0]
                for iid in pos_ids:
                    gps = gt_phones(iid)
                    biggest = max(a["area"] for a in gps)
                    b = size_bucket(biggest)
                    dets = phone_dets(iid, thr, gate)
                    found = len(dets) > 0
                    for key in ("all", b):
                        hit[key][0] += found
                        hit[key][1] += 1
                    ml = [a for a in gps if a["area"] >= 32 * 32]
                    for a in ml:
                        x, y, w, h = a["bbox"]
                        gb = (x, y, x + w, y + h)
                        box_hit[1] += 1
                        if any(iou(d[0], gb)[0] >= 0.3 for d in dets):
                            box_hit[0] += 1
                    if len(ml) >= 2:
                        multi[1] += 1
                        if len(dets) >= 2:
                            multi[0] += 1
                fp = sum(1 for iid in neg_ids if phone_dets(iid, thr, gate))
                fpc = sum(1 for iid in sets["phone_neg"] if iid in decoded and phone_dets(iid, thr, gate))
                ncon = sum(1 for iid in sets["phone_neg"] if iid in decoded)

                def pct(a):
                    return f"{100 * a[0] / max(1, a[1]):5.1f}"

                print(
                    f"{gate:>9} {thr:5.2f} | {pct(hit['all'])} {pct(hit['small'])} {pct(hit['medium'])} {pct(hit['large'])}"
                    f" | {pct(box_hit)} ({box_hit[1]}) | {pct(multi)} ({multi[1]})"
                    f" | {100 * fp / max(1, len(neg_ids)):5.1f} | {100 * fpc / max(1, ncon):5.1f}"
                )

        # ---------------- person rules ----------------
        def person_count(iid, thr, ios_thr, min_frac=0.0):
            boxes, obj, cls = decoded[iid]
            score = obj * cls[:, PERSON_CLS]
            m = score >= thr
            ii = np.nonzero(m)[0]
            if len(ii) == 0:
                return 0
            g = gt[str(iid)]
            img_area = g["w"] * g["h"]
            if min_frac > 0:
                areas = (boxes[ii, 2] - boxes[ii, 0]) * (boxes[ii, 3] - boxes[ii, 1])
                ii = ii[areas >= min_frac * img_area]
                if len(ii) == 0:
                    return 0
            return len(nms(boxes[ii], score[ii], 0.45, ios_thr))

        def sig_persons(iid, frac):
            g = gt[str(iid)]
            return sum(
                1 for a in g["anns"]
                if a["cat"] == COCO_PERSON and not a["crowd"] and a["area"] >= frac * g["w"] * g["h"]
            )

        p1 = [i for i in sets["person_1"] if i in decoded and sig_persons(i, 0.02) == 1]
        p2 = [i for i in sets["person_2p"] if i in decoded and sig_persons(i, 0.02) >= 2]
        print(f"\nperson: single-person imgs (>=2% area) {len(p1)}, multi-person imgs (>=2 persons >=2% area) {len(p2)}")
        print(f"{'thr':>5} {'IoS':>5} {'minA':>5} | single: count==1  false>=2  miss0 | multi: detect>=2")
        for thr in (0.40, 0.45, 0.50, 0.55):
            for ios_thr in (None, 0.90, 0.80, 0.70):
                for min_frac in (0.0, 0.005):
                    c1 = [person_count(i, thr, ios_thr, min_frac) for i in p1]
                    c2 = [person_count(i, thr, ios_thr, min_frac) for i in p2]
                    eq1 = 100 * sum(1 for c in c1 if c == 1) / max(1, len(c1))
                    fp2 = 100 * sum(1 for c in c1 if c >= 2) / max(1, len(c1))
                    miss = 100 * sum(1 for c in c1 if c == 0) / max(1, len(c1))
                    rec2 = 100 * sum(1 for c in c2 if c >= 2) / max(1, len(c2))
                    print(
                        f"{thr:5.2f} {str(ios_thr):>5} {min_frac:5.3f} | {eq1:14.1f} {fp2:9.1f} {miss:6.1f} | {rec2:14.1f}"
                    )


if __name__ == "__main__":
    main()
