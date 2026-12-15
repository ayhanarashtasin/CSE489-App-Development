"""Fetch only annotations/instances_val2017.json out of the official COCO
annotations zip using HTTP range requests (avoids downloading the 241 MB zip).

Usage: python -I fetch_coco_val_annotations.py <out_dir>
"""
import io
import sys
import urllib.request
import zipfile

URL = "http://images.cocodataset.org/annotations/annotations_trainval2017.zip"
MEMBER = "annotations/instances_val2017.json"


class HttpRangeFile(io.RawIOBase):
    def __init__(self, url):
        self.url = url
        req = urllib.request.Request(url, method="HEAD")
        with urllib.request.urlopen(req, timeout=60) as r:
            self.size = int(r.headers["Content-Length"])
        self.pos = 0

    def seekable(self):
        return True

    def readable(self):
        return True

    def tell(self):
        return self.pos

    def seek(self, offset, whence=io.SEEK_SET):
        if whence == io.SEEK_SET:
            self.pos = offset
        elif whence == io.SEEK_CUR:
            self.pos += offset
        elif whence == io.SEEK_END:
            self.pos = self.size + offset
        return self.pos

    def read(self, n=-1):
        if n is None or n < 0:
            n = self.size - self.pos
        if n == 0 or self.pos >= self.size:
            return b""
        end = min(self.size, self.pos + n) - 1
        req = urllib.request.Request(self.url, headers={"Range": f"bytes={self.pos}-{end}"})
        with urllib.request.urlopen(req, timeout=300) as r:
            data = r.read()
        self.pos += len(data)
        return data

    def readinto(self, b):
        data = self.read(len(b))
        b[: len(data)] = data
        return len(data)


def main():
    out_dir = sys.argv[1]
    f = HttpRangeFile(URL)
    print("zip size", f.size, flush=True)
    zf = zipfile.ZipFile(io.BufferedReader(f, buffer_size=4 * 1024 * 1024))
    info = zf.getinfo(MEMBER)
    print("member", MEMBER, "compressed", info.compress_size, "uncompressed", info.file_size, flush=True)
    with zf.open(info) as src, open(f"{out_dir}/instances_val2017.json", "wb") as dst:
        while True:
            chunk = src.read(1024 * 1024)
            if not chunk:
                break
            dst.write(chunk)
    print("done", flush=True)


if __name__ == "__main__":
    main()
