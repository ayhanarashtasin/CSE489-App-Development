"""Second-pass sweep: low phone thresholds, FP sources, person presence and
second-person rules. Usage: python -I eval_rules2.py <coco_dir> <dump.npz>"""
import collections
import json
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from eval_rules import COCO_PERSON, COCO_PHONE, PERSON_CLS, PHONE_CLS, decode_boxes, iou, load, nms, size_bucket  # noqa: E402

COCO_NAMES = {1: "person", 77: "cell phone", 75: "remote", 84: "book", 74: "mouse", 76: "keyboard",
              73: "laptop", 72: "tv", 44: "bottle", 47: "cup", 62: "chair", 67: "dining table"}


def main():
    coco_dir, dump = sys.argv[1], sys.argv[2]
    meta = json.load(open(os.path.join(coco_dir, "subset.json")))
    sets, gt = meta["sets"], meta["gt"]
    data = load(dump)
    dec = {}
    for iid, (r, c) in data.items():
        g = gt[str(iid)]
        dec[iid] = decode_boxes(c, r, g["w"], g["h"])

    def phones(iid, thr, top_only):
        boxes, obj, cls = dec[iid]
        s = obj * cls[:, PHONE_CLS]
        m = s >= thr
        if top_only:
            m &= np.argmax(cls, 1) == PHONE_CLS
        ii = np.nonzero(m)[0]
        if len(ii) == 0:
            return []
        return [(boxes[ii[k]], s[ii[k]]) for k in nms(boxes[ii], s[ii], 0.45)]

    pos = [i for i in sets["phone_pos"] if i in dec]
    neg = [i for i in sets["phone_neg"] + sets["person_1"] + sets["person_2p"] if i in dec]
    con = [i for i in sets["phone_neg"] if i in dec]
    print("PHONE sweep (img-level recall by largest phone size; FP = any phone in phone-free image)")
    for top_only in (True, False):
        for thr in (0.10, 0.15, 0.20, 0.25, 0.30):
            rec = collections.Counter()
            tot = collections.Counter()
            for iid in pos:
                b = size_bucket(max(a["area"] for a in gt[str(iid)]["anns"] if a["cat"] == COCO_PHONE))
                f = bool(phones(iid, thr, top_only))
                rec[b] += f
                tot[b] += 1
                rec["all"] += f
                tot["all"] += 1
            fp = sum(1 for i in neg if phones(i, thr, top_only))
            fpc = sum(1 for i in con if phones(i, thr, top_only))
            print(
                f" top_only={top_only!s:5} thr={thr:.2f} | all {100*rec['all']/tot['all']:5.1f} "
                f"S {100*rec['small']/tot['small']:5.1f} M {100*rec['medium']/tot['medium']:5.1f} "
                f"L {100*rec['large']/tot['large']:5.1f} | FP all-neg {100*fp/len(neg):4.1f}% ({fp}/{len(neg)}) "
                f"confusers {100*fpc/len(con):4.1f}% ({fpc}/{len(con)})"
            )

    print("\nFP sources at thr=0.15 (GT object with best IoU to the false phone box):")
    src = collections.Counter()
    for i in neg:
        for box, sc in phones(i, 0.15, False):
            best, name = 0.0, "background"
            for a in gt[str(i)]["anns"]:
                x, y, w, h = a["bbox"]
                io = iou(box, (x, y, x + w, y + h))[0]
                if io > best:
                    best, name = io, COCO_NAMES.get(a["cat"], f"cat{a['cat']}")
            src[name if best >= 0.3 else "background"] += 1
    print(" ", dict(src.most_common()))

    print("\nPHONE score distribution on true phones (M+L, matched IoU>=0.3), percentile of best score:")
    best_scores = []
    for iid in pos:
        boxes, obj, cls = dec[iid]
        s = obj * cls[:, PHONE_CLS]
        for a in gt[str(iid)]["anns"]:
            if a["cat"] != COCO_PHONE or a["area"] < 32 * 32:
                continue
            x, y, w, h = a["bbox"]
            gb = (x, y, x + w, y + h)
            bs = 0.0
            for k in np.nonzero(s >= 0.02)[0]:
                if iou(boxes[k], gb)[0] >= 0.3:
                    bs = max(bs, float(s[k]))
            best_scores.append(bs)
    bsa = np.array(best_scores)
    print("  n", len(bsa), "pcts(10,25,50,75,90):", np.round(np.percentile(bsa, [10, 25, 50, 75, 90]), 3))

    # ---------- person presence / second-person ----------
    def person_scores(iid, thr, ios):
        boxes, obj, cls = dec[iid]
        s = obj * cls[:, PERSON_CLS]
        ii = np.nonzero(s >= thr)[0]
        if len(ii) == 0:
            return []
        kept = nms(boxes[ii], s[ii], 0.45, ios)
        return sorted((float(s[ii[k]]) for k in kept), reverse=True)

    def sig(iid, frac=0.02):
        g = gt[str(iid)]
        return sum(1 for a in g["anns"] if a["cat"] == COCO_PERSON and not a["crowd"] and a["area"] >= frac * g["w"] * g["h"])

    p1 = [i for i in sets["person_1"] if i in dec and sig(i) == 1]
    p2 = [i for i in sets["person_2p"] if i in dec and sig(i) >= 2]
    nop = [i for i in sets["phone_neg"] if i in dec and sig(i, 0.0) == 0]
    print(f"\nPERSON presence: single {len(p1)}, multi {len(p2)}, no-person imgs {len(nop)}")
    for thr in (0.20, 0.25, 0.30, 0.35, 0.40, 0.45):
        miss = sum(1 for i in p1 if not person_scores(i, thr, 0.8))
        fp = sum(1 for i in nop if person_scores(i, thr, 0.8))
        print(f"  presence thr {thr:.2f}: miss on single-person {100*miss/len(p1):5.1f}%  false presence on no-person {100*fp/max(1,len(nop)):5.1f}%")
    print("\nPERSON second-person rule (NMS IoU .45 + IoS .8 on candidates >= base thr):")
    for base in (0.35, 0.40):
        for t2 in (0.40, 0.45, 0.50, 0.55, 0.60):
            f2 = sum(1 for i in p1 if len(sc := person_scores(i, base, 0.8)) >= 2 and sc[1] >= t2)
            r2 = sum(1 for i in p2 if len(sc := person_scores(i, base, 0.8)) >= 2 and sc[1] >= t2)
            print(f"  base {base:.2f} second>= {t2:.2f}: false multi on single {100*f2/len(p1):5.1f}%  multi recall {100*r2/len(p2):5.1f}%")


if __name__ == "__main__":
    main()
