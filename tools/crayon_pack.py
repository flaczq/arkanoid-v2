import argparse
import collections
import os
import numpy as np
from PIL import Image, ImageFilter


def remove_white_bg_bfs(rgba: np.ndarray, min_rgb: int = 242, max_spread: int = 14) -> np.ndarray:
    """Remove pure solid white background using BFS flood-fill from image borders.
    Keeps colored crayon strokes outside the outline and keeps white eyes inside closed outlines."""
    h, w, _ = rgba.shape
    rgb = rgba[:, :, :3].astype(np.int16)
    cmin = rgb.min(axis=2)
    cmax = rgb.max(axis=2)
    is_white = (cmin >= min_rgb) & ((cmax - cmin) <= max_spread)

    visited = np.zeros((h, w), dtype=bool)
    bg_mask = np.zeros((h, w), dtype=bool)
    q = collections.deque()

    for x in range(w):
        for y in (0, h - 1):
            if is_white[y, x] and not visited[y, x]:
                visited[y, x] = True
                bg_mask[y, x] = True
                q.append((y, x))
    for y in range(1, h - 1):
        for x in (0, w - 1):
            if is_white[y, x] and not visited[y, x]:
                visited[y, x] = True
                bg_mask[y, x] = True
                q.append((y, x))

    while q:
        cy, cx = q.popleft()
        for dy, dx in ((-1, 0), (1, 0), (0, -1), (0, 1)):
            ny, nx = cy + dy, cx + dx
            if 0 <= ny < h and 0 <= nx < w and not visited[ny, nx]:
                visited[ny, nx] = True
                if is_white[ny, nx]:
                    bg_mask[ny, nx] = True
                    q.append((ny, nx))

    out = rgba.astype(np.float32).copy()
    bg_img = Image.fromarray((bg_mask.astype(np.uint8) * 255), mode="L")
    dilated_2 = np.array(bg_img.filter(ImageFilter.MaxFilter(5))) > 0
    edge_band = (~bg_mask) & dilated_2

    # Un-premultiply very light anti-aliased edge pixels against white so wax crayon edges stay soft
    r, g, b = out[:, :, 0], out[:, :, 1], out[:, :, 2]
    max_ch = np.maximum(np.maximum(r, g), b)
    min_ch = np.minimum(np.minimum(r, g), b)
    lum = 0.299 * r + 0.587 * g + 0.114 * b
    sat = np.where(max_ch > 1.0, (max_ch - min_ch) / np.maximum(max_ch, 1.0), 0.0)

    # Soft alpha on near-white anti-aliased fringe pixels adjacent to background
    fringe = edge_band & (lum > 185.0) & (sat < 0.35)
    fringe_alpha = np.clip((252.0 - lum) / 72.0, 0.0, 1.0)
    alpha = np.where(bg_mask, 0.0, 255.0)
    alpha = np.where(fringe, np.minimum(alpha, fringe_alpha * 255.0), alpha)

    # Un-premultiply RGB on semi-transparent fringe pixels to avoid white halo
    a_norm = np.clip(alpha / 255.0, 0.05, 1.0)
    for ch in range(3):
        c_val = out[:, :, ch]
        unpremult = np.clip((c_val - (1.0 - a_norm) * 255.0) / a_norm, 0.0, 255.0)
        out[:, :, ch] = np.where(fringe & (alpha > 0.0), unpremult, c_val)

    # Tiny smooth on outer alpha edge
    a_img = Image.fromarray(np.clip(alpha, 0.0, 255.0).astype(np.uint8), mode="L")
    a_soft = np.array(a_img.filter(ImageFilter.GaussianBlur(radius=0.5)), dtype=np.float32)
    alpha_final = np.where(bg_mask, 0.0, np.where(edge_band, np.minimum(alpha, a_soft), alpha))

    out[:, :, 3] = np.clip(alpha_final, 0.0, 255.0)
    return out.astype(np.uint8)


def tight_crop_and_resize(img: Image.Image, max_w: int, max_h: int, margin_frac: float = 0.06) -> Image.Image:
    arr = np.array(img)
    ys, xs = np.where(arr[:, :, 3] > 20)
    if len(xs) == 0 or len(ys) == 0:
        return img.resize((max_w, max_h), Image.Resampling.LANCZOS)

    x0, x1 = int(xs.min()), int(xs.max()) + 1
    y0, y1 = int(ys.min()), int(ys.max()) + 1
    bw, bh = x1 - x0, y1 - y0
    pad_x = max(4, int(round(bw * margin_frac)))
    pad_y = max(4, int(round(bh * margin_frac)))

    cx0 = max(0, x0 - pad_x)
    cy0 = max(0, y0 - pad_y)
    cx1 = min(arr.shape[1], x1 + pad_x)
    cy1 = min(arr.shape[0], y1 + pad_y)

    cropped = img.crop((cx0, cy0, cx1, cy1))
    cw, ch = cropped.size
    scale = min(max_w / max(1, cw), max_h / max(1, ch))
    nw = max(2, int(round(cw * scale)))
    nh = max(2, int(round(ch * scale)))
    return cropped.resize((nw, nh), Image.Resampling.LANCZOS)


def cmd_cutout(in_path: str, out_path: str, max_w: int, max_h: int, min_rgb: int, max_spread: int) -> None:
    os.makedirs(os.path.dirname(os.path.abspath(out_path)), exist_ok=True)
    raw = Image.open(in_path).convert("RGBA")
    cleaned = Image.fromarray(remove_white_bg_bfs(np.array(raw), min_rgb=min_rgb, max_spread=max_spread), mode="RGBA")
    final_img = tight_crop_and_resize(cleaned, max_w=max_w, max_h=max_h, margin_frac=0.06)
    final_img.save(out_path)
    print(f"OK cutout: {out_path} ({final_img.size[0]}x{final_img.size[1]})")


def cmd_frame(
    in_path: str,
    out_path: str,
    w: int,
    h: int,
    inner_rect: tuple[int, int, int, int],
    min_rgb: int,
    max_spread: int,
) -> None:
    os.makedirs(os.path.dirname(os.path.abspath(out_path)), exist_ok=True)
    img = Image.open(in_path).convert("RGBA").resize((w, h), Image.Resampling.LANCZOS)
    arr = np.array(img, dtype=np.float32)
    rgb = arr[:, :, :3].astype(np.int16)
    cmin = rgb.min(axis=2)
    cmax = rgb.max(axis=2)
    is_white = (cmin >= min_rgb) & ((cmax - cmin) <= max_spread)

    ix0, iy0, ix1, iy1 = inner_rect
    cx, cy = (ix0 + ix1) // 2, (iy0 + iy1) // 2

    visited = np.zeros((h, w), dtype=bool)
    cut_mask = np.zeros((h, w), dtype=bool)
    q = collections.deque()

    seeds = [
        (cy, cx),
        (iy0 + 24, ix0 + 24),
        (iy0 + 24, ix1 - 24),
        (iy1 - 24, ix0 + 24),
        (iy1 - 24, ix1 - 24),
    ]
    for sy, sx in seeds:
        if 0 <= sy < h and 0 <= sx < w and not visited[sy, sx] and is_white[sy, sx]:
            visited[sy, sx] = True
            cut_mask[sy, sx] = True
            q.append((sy, sx))

    while q:
        qy, qx = q.popleft()
        for dy, dx in ((-1, 0), (1, 0), (0, -1), (0, 1)):
            ny, nx = qy + dy, qx + dx
            if 0 <= ny < h and 0 <= nx < w and not visited[ny, nx]:
                visited[ny, nx] = True
                if is_white[ny, nx]:
                    cut_mask[ny, nx] = True
                    q.append((ny, nx))

    # Guarantee the safe playfield core is transparent
    pad = 12
    if ix1 - ix0 > pad * 2 and iy1 - iy0 > pad * 2:
        cut_mask[iy0 + pad : iy1 - pad, ix0 + pad : ix1 - pad] = True

    cut_img = Image.fromarray((cut_mask.astype(np.uint8) * 255), mode="L")
    dilated_2 = np.array(cut_img.filter(ImageFilter.MaxFilter(5))) > 0
    edge_band = (~cut_mask) & dilated_2

    r, g, b = arr[:, :, 0], arr[:, :, 1], arr[:, :, 2]
    max_ch = np.maximum(np.maximum(r, g), b)
    min_ch = np.minimum(np.minimum(r, g), b)
    lum = 0.299 * r + 0.587 * g + 0.114 * b
    sat = np.where(max_ch > 1.0, (max_ch - min_ch) / np.maximum(max_ch, 1.0), 0.0)
    fringe = edge_band & (lum > 185.0) & (sat < 0.35)
    alpha = np.where(cut_mask, 0.0, arr[:, :, 3])
    alpha = np.where(fringe, np.minimum(alpha, np.clip((252.0 - lum) / 72.0, 0.0, 1.0) * 255.0), alpha)

    arr[:, :, 3] = np.clip(alpha, 0.0, 255.0)
    Image.fromarray(arr.astype(np.uint8), mode="RGBA").save(out_path)
    print(f"OK frame: {out_path} ({w}x{h})")


def cmd_floor(in_path: str, out_path: str, w: int, h: int) -> None:
    os.makedirs(os.path.dirname(os.path.abspath(out_path)), exist_ok=True)
    img = Image.open(in_path).convert("RGBA")
    iw, ih = img.size
    scale = max(w / max(1, iw), h / max(1, ih))
    nw = max(w, int(round(iw * scale)))
    nh = max(h, int(round(ih * scale)))
    resized = img.resize((nw, nh), Image.Resampling.LANCZOS)
    x0 = (nw - w) // 2
    y0 = (nh - h) // 2
    cropped = resized.crop((x0, y0, x0 + w, y0 + h))
    cropped.save(out_path)
    print(f"OK floor: {out_path} ({w}x{h})")


def main() -> None:
    parser = argparse.ArgumentParser(description="ARPGnoid v2 Crayon Cutout Pipeline (v6_crayon)")
    parser.add_argument("--cutout", nargs=2, metavar=("IN", "OUT"))
    parser.add_argument("--max-w", type=int, default=128)
    parser.add_argument("--max-h", type=int, default=128)
    parser.add_argument("--min-rgb", type=int, default=242)
    parser.add_argument("--max-spread", type=int, default=14)
    parser.add_argument("--frame", nargs=2, metavar=("IN", "OUT"))
    parser.add_argument("--w", type=int, default=860)
    parser.add_argument("--h", type=int, default=594)
    parser.add_argument("--inner", default="36,42,824,588")
    parser.add_argument("--floor", nargs=2, metavar=("IN", "OUT"))
    args = parser.parse_args()

    if args.cutout:
        cmd_cutout(args.cutout[0], args.cutout[1], args.max_w, args.max_h, args.min_rgb, args.max_spread)
    if args.frame:
        parts = [int(x.strip()) for x in args.inner.split(",")]
        cmd_frame(args.frame[0], args.frame[1], args.w, args.h, (parts[0], parts[1], parts[2], parts[3]), args.min_rgb, args.max_spread)
    if args.floor:
        cmd_floor(args.floor[0], args.floor[1], args.w, args.h)


if __name__ == "__main__":
    main()
