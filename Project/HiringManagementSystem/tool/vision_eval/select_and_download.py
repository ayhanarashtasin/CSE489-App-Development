"""Select a reproducible COCO val2017 evaluation subset for the proctoring
detector rules and download only those images.

Sets (val2017 is held out from YOLOX training):
  phone_pos : every image with >= 1 non-crowd `cell phone` box
  phone_neg : seeded sample of images with phone-like confusers
              (remote/book/mouse/keyboard/laptop/tv) and NO cell phone
  person_1  : seeded sample with exactly one non-crowd person (no phones)
  person_2p : seeded sample with 2-4 non-crowd persons (no crowd flag)

Usage: python -I select_and_download.py <coco_dir> <max_per_neg_set>
"""
import concurrent.futures as cf
import json
import os
import random
import sys
import urllib.request

PERSON, PHONE = 1, 77
CONFUSERS = {75: "remote", 84: "book", 74: "mouse", 76: "keyboard", 73: "laptop", 72: "tv"}


def main():
    coco_dir = sys.argv[1]
    max_neg = int(sys.argv[2])
    ann = json.load(open(os.path.join(coco_dir, "instances_val2017.json")))
    imgs = {im["id"]: im for im in ann["images"]}
    by_img = {}
    for a in ann["annotations"]:
        by_img.setdefault(a["image_id"], []).append(a)

    phone_pos, phone_neg, person_1, person_2p = [], [], [], []
    for iid, anns in by_img.items():
        cats = [a["category_id"] for a in anns]
        crowd = any(a.get("iscrowd", 0) for a in anns)
        phones = [a for a in anns if a["category_id"] == PHONE and not a.get("iscrowd", 0)]
        persons = [a for a in anns if a["category_id"] == PERSON and not a.get("iscrowd", 0)]
        if phones:
            phone_pos.append(iid)
        elif any(c in CONFUSERS for c in cats):
            phone_neg.append(iid)
        if not phones and not crowd:
            if len(persons) == 1:
                person_1.append(iid)
            elif 2 <= len(persons) <= 4:
                person_2p.append(iid)

    rng = random.Random(20261213)
    phone_pos.sort()
    phone_neg = sorted(rng.sample(sorted(phone_neg), min(max_neg, len(phone_neg))))
    person_1 = sorted(rng.sample(sorted(person_1), min(max_neg, len(person_1))))
    person_2p = sorted(rng.sample(sorted(person_2p), min(max_neg, len(person_2p))))

    manifest = {
        "phone_pos": phone_pos,
        "phone_neg": phone_neg,
        "person_1": person_1,
        "person_2p": person_2p,
    }
    wanted = sorted(set(phone_pos) | set(phone_neg) | set(person_1) | set(person_2p))
    gt = {}
    for iid in wanted:
        im = imgs[iid]
        gt[str(iid)] = {
            "file": im["file_name"],
            "w": im["width"],
            "h": im["height"],
            "anns": [
                {"cat": a["category_id"], "bbox": a["bbox"], "area": a["area"], "crowd": a.get("iscrowd", 0)}
                for a in by_img.get(iid, [])
            ],
        }
    json.dump({"sets": manifest, "gt": gt}, open(os.path.join(coco_dir, "subset.json"), "w"))
    print({k: len(v) for k, v in manifest.items()}, "total images", len(wanted), flush=True)

    img_dir = os.path.join(coco_dir, "val2017")
    os.makedirs(img_dir, exist_ok=True)

    def fetch(iid):
        name = imgs[iid]["file_name"]
        dst = os.path.join(img_dir, name)
        if os.path.exists(dst) and os.path.getsize(dst) > 0:
            return 0
        url = f"http://images.cocodataset.org/val2017/{name}"
        for _ in range(3):
            try:
                with urllib.request.urlopen(url, timeout=120) as r:
                    data = r.read()
                with open(dst + ".part", "wb") as f:
                    f.write(data)
                os.replace(dst + ".part", dst)
                return len(data)
            except Exception:
                continue
        return -1

    total, failed = 0, 0
    with cf.ThreadPoolExecutor(max_workers=12) as ex:
        for n in ex.map(fetch, wanted):
            if n < 0:
                failed += 1
            else:
                total += n
    print("downloaded bytes", total, "failed", failed, flush=True)


if __name__ == "__main__":
    main()
