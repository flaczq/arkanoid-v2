import argparse
import collections
import os
import numpy as np
from PIL import Image, ImageDraw, ImageEnhance, ImageFilter


def _detect_bg_color(rgb: np.ndarray, bg_mode: str) -> np.ndarray:
    h, w, _ = rgb.shape
    if bg_mode == "magenta":
        return np.array([255.0, 0.0, 255.0], dtype=np.float32)
    if bg_mode == "green":
        return np.array([0.0, 255.0, 0.0], dtype=np.float32)
    if bg_mode == "white":
        return np.array([255.0, 255.0, 255.0], dtype=np.float32)

    corners = np.array([
        rgb[0, 0],
        rgb[0, w - 1],
        rgb[h - 1, 0],
        rgb[h - 1, w - 1],
    ], dtype=np.float32)
    return np.median(corners, axis=0)


def _despill_edges(
    out: np.ndarray,
    bg_mask: np.ndarray,
    dist: np.ndarray,
    bg_col: np.ndarray,
    tol: float,
    strip_white: bool = False,
) -> np.ndarray:
    adj_bg = (
        np.roll(bg_mask, 1, axis=0)
        | np.roll(bg_mask, -1, axis=0)
        | np.roll(bg_mask, 1, axis=1)
        | np.roll(bg_mask, -1, axis=1)
    )
    edge_band = (~bg_mask) & (adj_bg | (dist < tol * 1.4))
    r = out[:, :, 0]
    g = out[:, :, 1]
    b = out[:, :, 2]

    if bg_col[0] > 180 and bg_col[2] > 180 and bg_col[1] < 100:
        # Magenta despill
        excess = np.maximum(0.0, np.minimum(r, b) - g)
        out[:, :, 0] = np.where(edge_band, np.maximum(g, r - excess * 0.9), r)
        out[:, :, 2] = np.where(edge_band, np.maximum(g, b - excess * 0.9), b)
    elif bg_col[1] > 180 and bg_col[0] < 110 and bg_col[2] < 110:
        # Green despill
        excess = np.maximum(0.0, g - np.maximum(r, b))
        out[:, :, 1] = np.where(edge_band, np.maximum(np.maximum(r, b), g - excess * 0.9), g)

    if strip_white:
        # Gentle white/cream halo attenuation on the 1px outer rim
        rim = (~bg_mask) & adj_bg
        r2, g2, b2 = out[:, :, 0], out[:, :, 1], out[:, :, 2]
        lum = 0.299 * r2 + 0.587 * g2 + 0.114 * b2
        cmax = np.maximum(np.maximum(r2, g2), b2)
        cmin = np.minimum(np.minimum(r2, g2), b2)
        sat = np.where(cmax > 0.0, (cmax - cmin) / np.maximum(cmax, 1e-6), 0.0)
        white_rim = rim & (lum > 170.0) & (sat < 0.40)
        for ch in range(3):
            out[:, :, ch] = np.where(white_rim, out[:, :, ch] * 0.78, out[:, :, ch])
    return out


def remove_bg_bfs(
    rgba: np.ndarray,
    bg_mode: str = "auto",
    tol: float = 55.0,
    pixel: bool = False,
    strip_white: bool = False,
) -> np.ndarray:
    h, w, _ = rgba.shape
    rgb = rgba[:, :, :3].astype(np.float32)
    bg_col = _detect_bg_color(rgb, bg_mode)
    dist = np.linalg.norm(rgb - bg_col[None, None, :], axis=2)

    visited = np.zeros((h, w), dtype=bool)
    bg_mask = np.zeros((h, w), dtype=bool)
    q = collections.deque()

    for x in range(w):
        for y in (0, h - 1):
            if dist[y, x] <= tol and not visited[y, x]:
                visited[y, x] = True
                bg_mask[y, x] = True
                q.append((y, x))
    for y in range(1, h - 1):
        for x in (0, w - 1):
            if dist[y, x] <= tol and not visited[y, x]:
                visited[y, x] = True
                bg_mask[y, x] = True
                q.append((y, x))

    while q:
        cy, cx = q.popleft()
        for dy, dx in ((-1, 0), (1, 0), (0, -1), (0, 1)):
            ny, nx = cy + dy, cx + dx
            if 0 <= ny < h and 0 <= nx < w and not visited[ny, nx]:
                visited[ny, nx] = True
                if dist[ny, nx] <= tol:
                    bg_mask[ny, nx] = True
                    q.append((ny, nx))

    if strip_white:
        r = rgb[:, :, 0]
        g = rgb[:, :, 1]
        b = rgb[:, :, 2]
        lum = 0.299 * r + 0.587 * g + 0.114 * b
        cmax = np.maximum(np.maximum(r, g), b)
        cmin = np.minimum(np.minimum(r, g), b)
        sat = np.where(cmax > 0.0, (cmax - cmin) / np.maximum(cmax, 1e-6), 0.0)
        cream_col = np.array([245.0, 236.0, 215.0], dtype=np.float32)
        cream_dist = np.linalg.norm(rgb - cream_col[None, None, :], axis=2)

        white_cand = (~bg_mask) & (((lum > 185.0) & (sat < 0.38)) | (cream_dist < 62.0))
        # Seed from white_cand within 4px of bg_mask so a thin anti-aliased/sticker rim
        # between bg and cream cannot block the second BFS from entering the cream border.
        bg_img = Image.fromarray((bg_mask.astype(np.uint8) * 255), mode="L")
        dilated_bg = np.array(bg_img.filter(ImageFilter.MaxFilter(9))) > 0

        cream_mask = np.zeros((h, w), dtype=bool)
        visited2 = bg_mask.copy()
        q2 = collections.deque()
        seed_ys, seed_xs = np.where(dilated_bg & white_cand)
        for sy, sx in zip(seed_ys.tolist(), seed_xs.tolist()):
            if not visited2[sy, sx]:
                visited2[sy, sx] = True
                cream_mask[sy, sx] = True
                q2.append((sy, sx))

        while q2:
            cy, cx = q2.popleft()
            for dy, dx in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                ny, nx = cy + dy, cx + dx
                if 0 <= ny < h and 0 <= nx < w and not visited2[ny, nx]:
                    visited2[ny, nx] = True
                    if white_cand[ny, nx]:
                        cream_mask[ny, nx] = True
                        q2.append((ny, nx))

        bg_mask = bg_mask | cream_mask

        # Remove detached thin outer rings (e.g. sticker-edge shadow separated by cream_mask)
        fg = ~bg_mask
        comp_visited = np.zeros((h, w), dtype=bool)
        components: list[tuple[int, list[tuple[int, int]]]] = []
        fg_ys, fg_xs = np.where(fg)
        for sy, sx in zip(fg_ys.tolist(), fg_xs.tolist()):
            if comp_visited[sy, sx]:
                continue
            comp_visited[sy, sx] = True
            cq = collections.deque([(sy, sx)])
            pts: list[tuple[int, int]] = [(sy, sx)]
            while cq:
                cy, cx = cq.popleft()
                for dy, dx in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                    ny, nx = cy + dy, cx + dx
                    if 0 <= ny < h and 0 <= nx < w and fg[ny, nx] and not comp_visited[ny, nx]:
                        comp_visited[ny, nx] = True
                        cq.append((ny, nx))
                        pts.append((ny, nx))
            components.append((len(pts), pts))

        if components:
            max_area = max(c[0] for c in components)
            for area, pts in components:
                if area < max_area * 0.08:
                    for py, px in pts:
                        bg_mask[py, px] = True

    alpha = np.where(bg_mask, 0.0, 255.0).astype(np.float32)
    if not pixel:
        alpha_img = Image.fromarray(alpha.astype(np.uint8), mode="L")
        blurred = np.array(alpha_img.filter(ImageFilter.GaussianBlur(radius=0.8)), dtype=np.float32)
        alpha = np.where(bg_mask, 0.0, np.minimum(alpha, blurred))

    out = _despill_edges(rgba.astype(np.float32).copy(), bg_mask, dist, bg_col, tol, strip_white=strip_white)
    out[:, :, 3] = np.clip(alpha, 0.0, 255.0)
    return out.astype(np.uint8)


def tight_crop_and_resize(img: Image.Image, max_w: int, max_h: int, pixel: bool = False) -> Image.Image:
    arr = np.array(img)
    ys, xs = np.where(arr[:, :, 3] > 16)
    if len(xs) == 0 or len(ys) == 0:
        resample = Image.Resampling.NEAREST if pixel else Image.Resampling.LANCZOS
        return img.resize((max_w, max_h), resample)

    x0, x1 = int(xs.min()), int(xs.max()) + 1
    y0, y1 = int(ys.min()), int(ys.max()) + 1
    bw, bh = x1 - x0, y1 - y0
    pad_x = max(1 if pixel else 3, int(round(bw * 0.04)))
    pad_y = max(1 if pixel else 3, int(round(bh * 0.04)))

    cx0 = max(0, x0 - pad_x)
    cy0 = max(0, y0 - pad_y)
    cx1 = min(arr.shape[1], x1 + pad_x)
    cy1 = min(arr.shape[0], y1 + pad_y)

    cropped = img.crop((cx0, cy0, cx1, cy1))
    cw, ch = cropped.size
    scale = min(max_w / max(1, cw), max_h / max(1, ch))
    nw = max(2, int(round(cw * scale)))
    nh = max(2, int(round(ch * scale)))
    resample = Image.Resampling.NEAREST if pixel else Image.Resampling.LANCZOS
    return cropped.resize((nw, nh), resample)


def cmd_cutout(
    in_path: str,
    out_path: str,
    max_w: int,
    max_h: int,
    bg_mode: str,
    tol: float,
    pixel: bool,
    strip_white: bool = False,
) -> None:
    os.makedirs(os.path.dirname(os.path.abspath(out_path)), exist_ok=True)
    raw = Image.open(in_path).convert("RGBA")
    cleaned = Image.fromarray(
        remove_bg_bfs(np.array(raw), bg_mode=bg_mode, tol=tol, pixel=pixel, strip_white=strip_white),
        mode="RGBA",
    )
    final_img = tight_crop_and_resize(cleaned, max_w=max_w, max_h=max_h, pixel=pixel)
    final_img.save(out_path)
    print(f"OK cutout: {out_path} ({final_img.size[0]}x{final_img.size[1]})")


def cmd_frame(in_path: str, out_path: str, w: int, h: int, inner_rect: tuple[int, int, int, int], tol: float, pixel: bool) -> None:
    os.makedirs(os.path.dirname(os.path.abspath(out_path)), exist_ok=True)
    resample = Image.Resampling.NEAREST if pixel else Image.Resampling.LANCZOS
    img = Image.open(in_path).convert("RGBA").resize((w, h), resample)
    arr = np.array(img, dtype=np.float32)
    rgb = arr[:, :, :3]

    ix0, iy0, ix1, iy1 = inner_rect
    cx, cy = (ix0 + ix1) // 2, (iy0 + iy1) // 2
    center_col = rgb[cy, cx]
    dist = np.linalg.norm(rgb - center_col[None, None, :], axis=2)

    visited = np.zeros((h, w), dtype=bool)
    cut_mask = np.zeros((h, w), dtype=bool)
    q = collections.deque()

    # Seed from center and safe inner points
    for sy, sx in ((cy, cx), (iy0 + 16, ix0 + 16), (iy0 + 16, ix1 - 16), (iy1 - 16, ix0 + 16), (iy1 - 16, ix1 - 16)):
        if 0 <= sy < h and 0 <= sx < w and not visited[sy, sx]:
            if dist[sy, sx] <= tol:
                visited[sy, sx] = True
                cut_mask[sy, sx] = True
                q.append((sy, sx))

    while q:
        qy, qx = q.popleft()
        for dy, dx in ((-1, 0), (1, 0), (0, -1), (0, 1)):
            ny, nx = qy + dy, qx + dx
            if 0 <= ny < h and 0 <= nx < w and not visited[ny, nx]:
                visited[ny, nx] = True
                if dist[ny, nx] <= tol:
                    cut_mask[ny, nx] = True
                    q.append((ny, nx))

    # Ensure safe inner playfield rectangle is always clear
    pad = 8
    if ix1 - ix0 > pad * 2 and iy1 - iy0 > pad * 2:
        cut_mask[iy0 + pad : iy1 - pad, ix0 + pad : ix1 - pad] = True

    arr = _despill_edges(arr, cut_mask, dist, center_col, tol)
    alpha = np.where(cut_mask, 0.0, arr[:, :, 3])
    if not pixel:
        a_img = Image.fromarray(alpha.astype(np.uint8), mode="L")
        blurred = np.array(a_img.filter(ImageFilter.GaussianBlur(radius=0.8)), dtype=np.float32)
        alpha = np.where(cut_mask, 0.0, np.minimum(alpha, blurred))

    arr[:, :, 3] = np.clip(alpha, 0.0, 255.0)
    Image.fromarray(arr.astype(np.uint8), mode="RGBA").save(out_path)
    print(f"OK frame: {out_path} ({w}x{h})")


def cmd_floor(in_path: str, out_path: str, w: int, h: int, pixel: bool) -> None:
    os.makedirs(os.path.dirname(os.path.abspath(out_path)), exist_ok=True)
    img = Image.open(in_path).convert("RGBA")
    iw, ih = img.size
    scale = max(w / max(1, iw), h / max(1, ih))
    nw = max(w, int(round(iw * scale)))
    nh = max(h, int(round(ih * scale)))
    resample = Image.Resampling.NEAREST if pixel else Image.Resampling.LANCZOS
    resized = img.resize((nw, nh), resample)
    x0 = (nw - w) // 2
    y0 = (nh - h) // 2
    cropped = resized.crop((x0, y0, x0 + w, y0 + h))
    cropped.save(out_path)
    print(f"OK floor: {out_path} ({w}x{h})")


def _pick_asset(style_dir: str, role: str, version: str) -> Image.Image | None:
    seen: set[str] = set()
    for ver in (version, "v3", "v2", "v1"):
        if ver in seen:
            continue
        seen.add(ver)
        p = os.path.join(style_dir, f"{role}_{ver}.png")
        if os.path.isfile(p):
            return Image.open(p).convert("RGBA")
    p_plain = os.path.join(style_dir, f"{role}.png")
    if os.path.isfile(p_plain):
        return Image.open(p_plain).convert("RGBA")
    return None


def _enhance_rgb_keep_alpha(
    img: Image.Image,
    color: float = 1.0,
    contrast: float = 1.0,
    brightness: float = 1.0,
) -> Image.Image:
    rgba = img.convert("RGBA")
    r, g, b, a = rgba.split()
    rgb = Image.merge("RGB", (r, g, b))
    if color != 1.0:
        rgb = ImageEnhance.Color(rgb).enhance(color)
    if contrast != 1.0:
        rgb = ImageEnhance.Contrast(rgb).enhance(contrast)
    if brightness != 1.0:
        rgb = ImageEnhance.Brightness(rgb).enhance(brightness)
    nr, ng, nb = rgb.split()
    return Image.merge("RGBA", (nr, ng, nb, a))


def _pad_rgba(img: Image.Image, pad: int = 4) -> Image.Image:
    w, h = img.size
    out = Image.new("RGBA", (w + pad * 2, h + pad * 2), (0, 0, 0, 0))
    out.alpha_composite(img, (pad, pad))
    return out


def _add_outline(
    img: Image.Image,
    color: tuple[int, int, int] = (44, 30, 22),
    filter_size: int = 5,
    pad: int = 4,
) -> Image.Image:
    padded = _pad_rgba(img.convert("RGBA"), pad=pad)
    alpha = padded.getchannel("A")
    # Dilate alpha for crisp ~2px outline and slightly soften outer edge
    dilated = alpha.filter(ImageFilter.MaxFilter(filter_size))
    soft = dilated.filter(ImageFilter.GaussianBlur(radius=0.35))
    arr_d = np.array(dilated, dtype=np.float32)
    arr_s = np.array(soft, dtype=np.float32)
    # Keep solid core and boost anti-aliased edge cleanly
    outline_a = np.clip(np.maximum(arr_d, arr_s * 1.15), 0.0, 255.0).astype(np.uint8)
    outline_layer = Image.new("RGBA", padded.size, (color[0], color[1], color[2], 255))
    outline_layer.putalpha(Image.fromarray(outline_a, mode="L"))
    outline_layer.alpha_composite(padded)
    return outline_layer


def _add_top_bevel_highlight(img: Image.Image, height_px: int = 2, strength: float = 0.24) -> Image.Image:
    arr = np.array(img.convert("RGBA"), dtype=np.float32)
    alpha = arr[:, :, 3]
    visible = alpha > 40.0
    h, w = alpha.shape
    mask = np.zeros((h, w), dtype=bool)
    for dy in range(1, height_px + 1):
        shifted = np.zeros((h, w), dtype=bool)
        shifted[dy:, :] = visible[:-dy, :]
        mask |= visible & (~shifted)
    if np.any(mask):
        for ch, target in enumerate((255.0, 246.0, 228.0)):
            arr[:, :, ch] = np.where(mask, arr[:, :, ch] * (1.0 - strength) + target * strength, arr[:, :, ch])
    return Image.fromarray(np.clip(arr, 0.0, 255.0).astype(np.uint8), mode="RGBA")


def _tune_floor_v2(in_path: str, out_path: str) -> None:
    src = Image.open(in_path).convert("RGBA")
    tuned = _enhance_rgb_keep_alpha(src, color=0.78, contrast=0.74, brightness=0.78)
    arr = np.array(tuned, dtype=np.float32)
    rgb = arr[:, :, :3]
    # Softly compress brightest sandy patches (lum > 155)
    lum = 0.299 * rgb[:, :, 0] + 0.587 * rgb[:, :, 1] + 0.114 * rgb[:, :, 2]
    excess = np.maximum(0.0, lum - 155.0)
    comp_scale = np.where(lum > 155.0, (lum - excess * 0.45) / np.maximum(lum, 1e-6), 1.0)
    rgb = rgb * comp_scale[:, :, None]

    # Subtle soft vignette on outer 6% edges
    h, w, _ = rgb.shape
    edge_x = max(1.0, w * 0.06)
    edge_y = max(1.0, h * 0.06)
    xs = np.arange(w, dtype=np.float32)
    ys = np.arange(h, dtype=np.float32)
    dist_x = np.minimum(xs, (w - 1) - xs) / edge_x
    dist_y = np.minimum(ys, (h - 1) - ys) / edge_y
    edge_t = np.clip(np.minimum(dist_x[None, :], dist_y[:, None]), 0.0, 1.0)
    # Smoothstep
    smooth_t = edge_t * edge_t * (3.0 - 2.0 * edge_t)
    vignette = 0.84 + 0.16 * smooth_t
    rgb = rgb * vignette[:, :, None]

    arr[:, :, :3] = np.clip(rgb, 0.0, 255.0)
    Image.fromarray(arr.astype(np.uint8), mode="RGBA").save(out_path)
    print(f"OK tune floor: {out_path} ({w}x{h})")


def _make_brick_special(in_path: str, out_path: str) -> None:
    src = Image.open(in_path).convert("RGBA")
    arr = np.array(src, dtype=np.float32)
    r, g, b, a = arr[:, :, 0], arr[:, :, 1], arr[:, :, 2], arr[:, :, 3]
    lum = 0.299 * r + 0.587 * g + 0.114 * b
    # Map warm wood/terracotta tones to cool armored steel-turquoise/crystal
    nr = lum * 0.46 + 18.0
    ng = lum * 0.82 + 26.0
    nb = lum * 1.06 + 42.0
    out = np.stack([nr, ng, nb, a], axis=2)
    cool = Image.fromarray(np.clip(out, 0.0, 255.0).astype(np.uint8), mode="RGBA")
    cool = _enhance_rgb_keep_alpha(cool, color=1.18, contrast=1.22, brightness=1.04)
    cool = _add_top_bevel_highlight(cool, height_px=2, strength=0.30)
    cool = _add_outline(cool, color=(44, 30, 22), filter_size=5, pad=4)
    cool.save(out_path)
    print(f"OK tune brick_special: {out_path} ({cool.size[0]}x{cool.size[1]})")


def cmd_tune_w5(proto_root: str = os.path.join("assets", "prototypes")) -> None:
    w1_dir = os.path.join(proto_root, "v1_cel2d")
    w5_dir = os.path.join(proto_root, "v5_paper")
    os.makedirs(w5_dir, exist_ok=True)

    # 1. Floor v2
    _tune_floor_v2(
        os.path.join(w5_dir, "bg_floor_v1.png"),
        os.path.join(w5_dir, "bg_floor_v2.png"),
    )

    # 2. Room frame v2 (preserve arena opening alpha)
    frame = Image.open(os.path.join(w5_dir, "room_frame_v1.png")).convert("RGBA")
    frame_v2 = _enhance_rgb_keep_alpha(frame, color=1.0, contrast=1.14, brightness=0.88)
    frame_out = os.path.join(w5_dir, "room_frame_v2.png")
    frame_v2.save(frame_out)
    print(f"OK tune room_frame: {frame_out} ({frame_v2.size[0]}x{frame_v2.size[1]})")

    # 3. Paddle v3 (from liked v1_cel2d/paddle_v1.png, width ~232px)
    paddle = Image.open(os.path.join(w1_dir, "paddle_v1.png")).convert("RGBA")
    pw, ph = paddle.size
    target_w = 232
    target_h = max(2, int(round(ph * (target_w / max(1, pw)))))
    paddle_r = paddle.resize((target_w, target_h), Image.Resampling.LANCZOS)
    paddle_v3 = _enhance_rgb_keep_alpha(paddle_r, color=1.08, contrast=1.06, brightness=1.0)
    paddle_v3 = _add_outline(paddle_v3, color=(44, 30, 22), filter_size=5, pad=4)
    paddle_out = os.path.join(w5_dir, "paddle_v3.png")
    paddle_v3.save(paddle_out)
    print(f"OK tune paddle: {paddle_out} ({paddle_v3.size[0]}x{paddle_v3.size[1]})")

    # 4. Enemy heavy v2 (from liked v1_cel2d/enemy_heavy_v1.png)
    eh = Image.open(os.path.join(w1_dir, "enemy_heavy_v1.png")).convert("RGBA")
    eh_v2 = _enhance_rgb_keep_alpha(eh, color=1.08, contrast=1.08, brightness=1.0)
    eh_v2 = _add_outline(eh_v2, color=(44, 30, 22), filter_size=5, pad=4)
    eh_out = os.path.join(w5_dir, "enemy_heavy_v2.png")
    eh_v2.save(eh_out)
    print(f"OK tune enemy_heavy: {eh_out} ({eh_v2.size[0]}x{eh_v2.size[1]})")

    # 5. Ball v3 (from v5_paper/ball_v2.png)
    ball = Image.open(os.path.join(w5_dir, "ball_v2.png")).convert("RGBA")
    ball_v3 = _enhance_rgb_keep_alpha(ball, color=1.25, contrast=1.15, brightness=1.12)
    ball_v3 = _add_outline(ball_v3, color=(44, 30, 22), filter_size=5, pad=4)
    ball_out = os.path.join(w5_dir, "ball_v3.png")
    ball_v3.save(ball_out)
    print(f"OK tune ball: {ball_out} ({ball_v3.size[0]}x{ball_v3.size[1]})")

    # 6. Brick normal v3 (from v5_paper/brick_normal_v2.png)
    bn = Image.open(os.path.join(w5_dir, "brick_normal_v2.png")).convert("RGBA")
    bn_v3 = _enhance_rgb_keep_alpha(bn, color=1.26, contrast=1.18, brightness=1.08)
    bn_v3 = _add_top_bevel_highlight(bn_v3, height_px=2, strength=0.26)
    bn_v3 = _add_outline(bn_v3, color=(44, 30, 22), filter_size=5, pad=4)
    bn_out = os.path.join(w5_dir, "brick_normal_v3.png")
    bn_v3.save(bn_out)
    print(f"OK tune brick_normal: {bn_out} ({bn_v3.size[0]}x{bn_v3.size[1]})")

    # 7. Brick special v1 (cool steel-turquoise armored brick)
    _make_brick_special(
        os.path.join(w5_dir, "brick_normal_v2.png"),
        os.path.join(w5_dir, "brick_special_v1.png"),
    )

    # 8. Enemy basic v2 (from v5_paper/enemy_basic_v1.png)
    eb = Image.open(os.path.join(w5_dir, "enemy_basic_v1.png")).convert("RGBA")
    eb_v2 = _enhance_rgb_keep_alpha(eb, color=1.28, contrast=1.16, brightness=1.06)
    eb_v2 = _add_outline(eb_v2, color=(44, 30, 22), filter_size=5, pad=4)
    eb_out = os.path.join(w5_dir, "enemy_basic_v2.png")
    eb_v2.save(eb_out)
    print(f"OK tune enemy_basic: {eb_out} ({eb_v2.size[0]}x{eb_v2.size[1]})")


def _fit_img(img: Image.Image, target_w: int, target_h: int, pixel: bool) -> Image.Image:
    iw, ih = img.size
    scale = min(target_w / max(1, iw), target_h / max(1, ih))
    nw = max(2, int(round(iw * scale)))
    nh = max(2, int(round(ih * scale)))
    resample = Image.Resampling.NEAREST if pixel else Image.Resampling.LANCZOS
    return img.resize((nw, nh), resample)


def _paste_center(canvas: Image.Image, img: Image.Image, cx: int, cy: int) -> None:
    x0 = cx - img.size[0] // 2
    y0 = cy - img.size[1] // 2
    canvas.alpha_composite(img, (x0, y0))


def cmd_compose(style_dir: str, version: str, pixel: bool) -> None:
    canvas = Image.new("RGBA", (860, 720), (130, 186, 79, 255))

    floor = _pick_asset(style_dir, "bg_floor", version)
    if floor is not None:
        resample = Image.Resampling.NEAREST if pixel else Image.Resampling.LANCZOS
        floor_fit = floor.resize((788, 612), resample)
        canvas.alpha_composite(floor_fit, (36, 72))

    # Bricks: 2 rows x 5 cols
    b_norm = _pick_asset(style_dir, "brick_normal", version)
    b_spec = _pick_asset(style_dir, "brick_special", version)
    start_x, gap_x = 186, 122
    row_ys = [215, 272]
    for r_idx, ry in enumerate(row_ys):
        for c_idx in range(5):
            use_spec = (r_idx == 0 and c_idx in (1, 3)) or (r_idx == 1 and c_idx == 2)
            src_b = b_spec if (use_spec and b_spec is not None) else b_norm
            if src_b is not None:
                _paste_center(canvas, _fit_img(src_b, 108, 42, pixel), start_x + c_idx * gap_x, ry)

    # Enemies
    e_basic = _pick_asset(style_dir, "enemy_basic", version)
    e_heavy = _pick_asset(style_dir, "enemy_heavy", version)
    e_ranged = _pick_asset(style_dir, "enemy_ranged", version)
    if e_basic is not None:
        _paste_center(canvas, _fit_img(e_basic, 58, 58, pixel), 220, 145)
    if e_heavy is not None:
        _paste_center(canvas, _fit_img(e_heavy, 76, 76, pixel), 430, 142)
    if e_ranged is not None:
        _paste_center(canvas, _fit_img(e_ranged, 54, 54, pixel), 640, 145)

    # Paddle & Ball
    paddle = _pick_asset(style_dir, "paddle", version)
    if paddle is not None:
        _paste_center(canvas, _fit_img(paddle, 116, 32, pixel), 430, 596)

    ball = _pick_asset(style_dir, "ball", version)
    if ball is not None:
        _paste_center(canvas, _fit_img(ball, 26, 26, pixel), 430, 530)

    # Room frame on top
    frame = _pick_asset(style_dir, "room_frame", version)
    if frame is not None:
        resample = Image.Resampling.NEAREST if pixel else Image.Resampling.LANCZOS
        frame_fit = frame.resize((860, 720), resample)
        canvas.alpha_composite(frame_fit, (0, 0))

    mockup_path = os.path.join(style_dir, f"room_mockup_{version}.png")
    canvas.save(mockup_path)
    print(f"OK mockup: {mockup_path}")

    # Scale check strip (860x260): top row 1:1 game size, bottom row 3x zoomed
    strip = Image.new("RGBA", (860, 260), (240, 244, 248, 255))
    if floor is not None:
        floor_crop = floor.resize((788, 612), Image.Resampling.NEAREST if pixel else Image.Resampling.LANCZOS).crop((0, 0, 788, 240))
        strip.alpha_composite(floor_crop.resize((860, 260), Image.Resampling.NEAREST), (0, 0))

    specs = [
        ("paddle", 116, 32),
        ("ball", 26, 26),
        ("brick_normal", 108, 42),
        ("brick_special", 108, 42),
        ("enemy_basic", 58, 58),
        ("enemy_heavy", 76, 76),
        ("enemy_ranged", 54, 54),
    ]
    draw = ImageDraw.Draw(strip)
    col_w = 860 // len(specs)
    for i, (role, gw, gh) in enumerate(specs):
        cx = i * col_w + col_w // 2
        spr = _pick_asset(style_dir, role, version)
        if spr is None:
            continue
        fit_1x = _fit_img(spr, gw, gh, pixel)
        _paste_center(strip, fit_1x, cx, 48)
        zoom_3x = fit_1x.resize((fit_1x.size[0] * 2, fit_1x.size[1] * 2), Image.Resampling.NEAREST if pixel else Image.Resampling.LANCZOS)
        _paste_center(strip, zoom_3x, cx, 175)
        draw.text((i * col_w + 8, 238), f"{role} ({gw}x{gh})", fill=(255, 255, 255, 230))

    scale_path = os.path.join(style_dir, f"scale_check_{version}.png")
    strip.save(scale_path)
    print(f"OK scale_check: {scale_path}")


def main() -> None:
    parser = argparse.ArgumentParser(description="ARPGnoid v2 Sprite & Mockup Pipeline (Unlit)")
    parser.add_argument("--cutout", nargs=2, metavar=("IN", "OUT"))
    parser.add_argument("--max-w", type=int, default=128)
    parser.add_argument("--max-h", type=int, default=128)
    parser.add_argument("--bg", choices=["auto", "magenta", "green", "white"], default="auto")
    parser.add_argument("--tol", type=float, default=55.0)
    parser.add_argument("--pixel", action="store_true")
    parser.add_argument("--strip-white", action="store_true")

    parser.add_argument("--frame", nargs=2, metavar=("IN", "OUT"))
    parser.add_argument("--w", type=int, default=860)
    parser.add_argument("--h", type=int, default=720)
    parser.add_argument("--inner", default="36,72,824,684")

    parser.add_argument("--floor", nargs=2, metavar=("IN", "OUT"))
    parser.add_argument("--compose", nargs=2, metavar=("STYLE_DIR", "VERSION"))
    parser.add_argument("--tune-w5", action="store_true")

    args = parser.parse_args()

    if args.tune_w5:
        cmd_tune_w5()

    if args.cutout:
        cmd_cutout(
            args.cutout[0],
            args.cutout[1],
            args.max_w,
            args.max_h,
            args.bg,
            args.tol,
            args.pixel,
            args.strip_white,
        )
    if args.frame:
        parts = [int(x.strip()) for x in args.inner.split(",")]
        cmd_frame(args.frame[0], args.frame[1], args.w, args.h, (parts[0], parts[1], parts[2], parts[3]), args.tol, args.pixel)
    if args.floor:
        fw = 788 if args.w == 860 and not args.frame else args.w
        fh = 612 if args.h == 720 and not args.frame else args.h
        cmd_floor(args.floor[0], args.floor[1], fw, fh, args.pixel)
    if args.compose:
        cmd_compose(args.compose[0], args.compose[1], args.pixel)


if __name__ == "__main__":
    main()
