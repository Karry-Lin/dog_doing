"""
將主頁按鈕 PNG 中與邊緣相連的近白色矩形底變成透明（邊緣泛洪 + 可選的強白像素）。

用法（專案根目錄）: python tool/strip_home_button_mats.py
"""
from __future__ import annotations

import sys
from collections import deque
from pathlib import Path

import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
# 專案實際讀取的路徑（與 [pubspec.yaml] / [home_assets.dart] 一致；規格稿在 docs/）
ASSETS_HOME = HERE.parent / "assets" / "images" / "home"
BUTTON_NAMES = [
    "home_btn_start.png",
    "home_btn_leaderboard.png",
    "home_btn_how_to_play.png",
]

# 視為「白底候選」的 RGB 條件（寬鬆一點以吃掉抗鋸齒邊）
WHITE_MIN = 243
# 泛洪之後，仍偏亮且幾乎無彩度的像素再清一次（減少殘邊）


def bfs_exterior_bright_mask(
    r: np.ndarray, g: np.ndarray, b: np.ndarray, thr: int
) -> np.ndarray:
    h, w = r.shape
    m = (r >= thr) & (g >= thr) & (b >= thr)
    out = np.zeros((h, w), dtype=bool)
    q: deque[tuple[int, int]] = deque()

    def try_push(x: int, y: int) -> None:
        if 0 <= x < w and 0 <= y < h and m[y, x] and not out[y, x]:
            out[y, x] = True
            q.append((x, y))

    for x in range(w):
        try_push(x, 0)
        try_push(x, h - 1)
    for y in range(h):
        try_push(0, y)
        try_push(w - 1, y)

    while q:
        x, y = q.popleft()
        for dx, dy in (1, 0), (-1, 0), (0, 1), (0, -1):
            nx, ny = x + dx, y + dy
            if 0 <= nx < w and 0 <= ny < h and m[ny, nx] and not out[ny, nx]:
                out[ny, nx] = True
                q.append((nx, ny))

    return out


def strip(path: Path) -> None:
    im = np.array(Image.open(path).convert("RGBA"))
    if im.shape[2] < 4:
        print("skip (no alpha channel support)", path, file=sys.stderr)
        return
    r, g, b, a0 = (im[:, :, i] for i in range(4))
    a = a0.copy()

    exterior = bfs_exterior_bright_mask(r, g, b, WHITE_MIN)
    a[exterior] = 0

    # 幾近純白、低彩度（減少泛洪沒掃到的殘留底）
    mx = np.maximum(np.maximum(r, g), b).astype(np.int16)
    mn = np.minimum(np.minimum(r, g), b).astype(np.int16)
    chroma = mx - mn
    very_light = ((r >= 248) & (g >= 248) & (b >= 248)) | (
        ((r + g + b) >= 745) & (chroma <= 12) & (mn >= 235)
    )
    a[very_light] = 0

    out = np.dstack((r, g, b, a))
    img = Image.fromarray(out.astype(np.uint8))
    if img.mode != "RGBA":
        img = img.convert("RGBA")
    img.save(path, "PNG", optimize=True)
    print("OK", path.name, im.shape[1], "x", im.shape[0])


def main() -> None:
    if not ASSETS_HOME.is_dir():
        print("missing dir", ASSETS_HOME, file=sys.stderr)
        sys.exit(1)
    for n in BUTTON_NAMES:
        p = ASSETS_HOME / n
        if not p.is_file():
            print("skip missing", p, file=sys.stderr)
            continue
        strip(p)


if __name__ == "__main__":
    main()
