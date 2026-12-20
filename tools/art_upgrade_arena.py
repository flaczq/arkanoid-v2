"""Arena Art Upgrade Pass 2 for W5 (Paper/Gouache).

Generates:
  - assets/prototypes/v5_paper/bg_floor_v4.png        (788x612)
  - assets/prototypes/v5_paper/room_frame_v4.png      (860x720)
  - assets/prototypes/v5_paper/tree_shadow_v1.png     (206x168)
  - assets/prototypes/v5_paper/tree_trunk_v1.png      (100x116)
  - assets/prototypes/v5_paper/tree_canopy_v1.png     (188x172)
  - assets/prototypes/v5_paper/brick_explosive_v1.png (224x87)
  - assets/prototypes/v5_paper/brick_treasure_v1.png  (224x87)
  - assets/prototypes/v5_paper/enemy_ranged_v1.png    (120x124)
  - assets/prototypes/v5_paper/ball_v4.png            (64x64)

Run with:
  uv run --with pillow --with numpy python tools/art_upgrade_arena.py
"""

from __future__ import annotations

import json
import math
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parents[1]
OUT_DIR = ROOT / "assets" / "prototypes" / "v5_paper"
OUTLINE_COLOR = (0x2C, 0x1E, 0x16)  # #2C1E16


# ---------------------------------------------------------------------------
# Noise & painterly utilities
# ---------------------------------------------------------------------------

def smoothstep(t: np.ndarray | float) -> np.ndarray | float:
    t = np.clip(t, 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def value_noise(h: int, w: int, scale: int, rng: np.random.Generator) -> np.ndarray:
    gh = max(2, h // scale + 2)
    gw = max(2, w // scale + 2)
    grid = rng.random((gh, gw), dtype=np.float32)
    img = Image.fromarray((grid * 255.0).astype(np.uint8), mode="L")
    up = img.resize((w, h), resample=Image.Resampling.BICUBIC)
    return np.asarray(up, dtype=np.float32) / 255.0


def fbm_noise(h: int, w: int, scales: tuple[int, ...], seed: int) -> np.ndarray:
    rng = np.random.default_rng(seed)
    acc = np.zeros((h, w), dtype=np.float32)
    weight_sum = 0.0
    weight = 1.0
    for sc in scales:
        acc += value_noise(h, w, sc, rng) * weight
        weight_sum += weight
        weight *= 0.55
    acc /= max(weight_sum, 1e-6)
    return acc


def apply_outline(
    img: Image.Image,
    thickness: float = 2.0,
    color: tuple[int, int, int] = OUTLINE_COLOR,
    strength: float = 0.90,
) -> Image.Image:
    """Adds a smooth warm hand-inked outline behind an RGBA image."""
    arr = np.asarray(img, dtype=np.float32)
    alpha = arr[:, :, 3] / 255.0
    alpha_img = Image.fromarray((alpha * 255.0).astype(np.uint8), mode="L")

    blur_r = max(0.75, thickness * 0.68)
    dilated = alpha_img.filter(ImageFilter.GaussianBlur(radius=blur_r))
    d_arr = np.asarray(dilated, dtype=np.float32) / 255.0
    edge = smoothstep((d_arr - 0.06) / 0.25) * strength

    comp_a = alpha + edge * (1.0 - alpha)
    safe_a = np.maximum(comp_a, 1e-5)
    out = np.zeros_like(arr)
    for c in range(3):
        out[:, :, c] = (arr[:, :, c] * alpha + color[c] * edge * (1.0 - alpha)) / safe_a
    out[:, :, 3] = comp_a * 255.0
    return Image.fromarray(np.clip(out, 0, 255).astype(np.uint8), mode="RGBA")


def jitter_color(
    base: tuple[int, int, int],
    rng: np.random.Generator,
    spread: int = 12,
) -> tuple[int, int, int]:
    return tuple(int(np.clip(c + rng.integers(-spread, spread + 1), 0, 255)) for c in base)


def lerp_rgb(
    c0: tuple[int, int, int],
    c1: tuple[int, int, int],
    t: float,
) -> tuple[int, int, int]:
    t = max(0.0, min(1.0, t))
    return (
        int(c0[0] + (c1[0] - c0[0]) * t),
        int(c0[1] + (c1[1] - c0[1]) * t),
        int(c0[2] + (c1[2] - c0[2]) * t),
    )


def blend_over(dst: np.ndarray, src: np.ndarray) -> np.ndarray:
    sa = src[:, :, 3:4] / 255.0
    da = dst[:, :, 3:4] / 255.0
    out_a = sa + da * (1.0 - sa)
    safe_a = np.maximum(out_a, 1e-5)
    out_rgb = (src[:, :, :3] * sa + dst[:, :, :3] * da * (1.0 - sa)) / safe_a
    out = np.empty_like(dst)
    out[:, :, :3] = out_rgb
    out[:, :, 3:4] = out_a * 255.0
    return out


def sample_cubic_bezier(
    p0: tuple[float, float],
    p1: tuple[float, float],
    p2: tuple[float, float],
    p3: tuple[float, float],
    steps: int = 20,
) -> list[tuple[float, float]]:
    pts = []
    for i in range(steps + 1):
        t = i / steps
        mt = 1.0 - t
        x = mt**3 * p0[0] + 3 * mt**2 * t * p1[0] + 3 * mt * t**2 * p2[0] + t**3 * p3[0]
        y = mt**3 * p0[1] + 3 * mt**2 * t * p1[1] + 3 * mt * t**2 * p2[1] + t**3 * p3[1]
        pts.append((x, y))
    return pts


def draw_tapered_stroke(
    draw: ImageDraw.ImageDraw,
    pts: list[tuple[float, float]],
    w_start: float,
    w_end: float,
    fill_rgba: tuple[int, int, int, int],
) -> None:
    if len(pts) < 2:
        return
    left_side = []
    right_side = []
    n = len(pts)
    for i, (px, py) in enumerate(pts):
        t = i / (n - 1)
        half_w = 0.5 * (w_start * (1.0 - t) + w_end * t)
        if i == 0:
            dx, dy = pts[1][0] - px, pts[1][1] - py
        elif i == n - 1:
            dx, dy = px - pts[i - 1][0], py - pts[i - 1][1]
        else:
            dx, dy = pts[i + 1][0] - pts[i - 1][0], pts[i + 1][1] - pts[i - 1][1]
        ln = max(math.hypot(dx, dy), 1e-5)
        nx, ny = -dy / ln, dx / ln
        left_side.append((px + nx * half_w, py + ny * half_w))
        right_side.append((px - nx * half_w, py - ny * half_w))
    draw.polygon(left_side + right_side[::-1], fill=fill_rgba)


def organic_blob_poly(
    cx: float,
    cy: float,
    rx: float,
    ry: float,
    rng: np.random.Generator,
    n_pts: int = 28,
    wobble: float = 0.28,
    lobes: int = 5,
) -> list[tuple[float, float]]:
    """Generates an irregular, non-circular organic polygon silhouette."""
    p1 = rng.uniform(0, math.pi * 2)
    p2 = rng.uniform(0, math.pi * 2)
    p3 = rng.uniform(0, math.pi * 2)
    f2 = int(rng.integers(lobes, lobes + 4))
    f3 = int(rng.integers(lobes + 4, lobes + 9))
    pts = []
    for i in range(n_pts):
        ang = (i / n_pts) * math.pi * 2.0
        r_mod = (
            1.0
            + wobble * 0.55 * math.sin(ang * lobes + p1)
            + wobble * 0.35 * math.cos(ang * f2 + p2)
            + wobble * 0.22 * math.sin(ang * f3 + p3)
            + rng.uniform(-wobble * 0.22, wobble * 0.22)
        )
        r_mod = max(0.45, r_mod)
        pts.append((cx + math.cos(ang) * rx * r_mod, cy + math.sin(ang) * ry * r_mod))
    return pts


def draw_leaf(
    draw: ImageDraw.ImageDraw,
    cx: float,
    cy: float,
    angle: float,
    length: float,
    width: float,
    fill_rgba: tuple[int, int, int, int],
    highlight_rgba: tuple[int, int, int, int] | None = None,
    vein_rgba: tuple[int, int, int, int] | None = None,
    pointed: bool = False,
) -> None:
    cos_a = math.cos(angle)
    sin_a = math.sin(angle)

    def rot(lx: float, ly: float) -> tuple[float, float]:
        return (cx + lx * cos_a - ly * sin_a, cy + lx * sin_a + ly * cos_a)

    pts = []
    steps = 18
    for i in range(steps):
        t = i / steps * 2.0 * math.pi
        u = math.cos(t)
        if pointed:
            tip_taper = (1.0 - 0.42 * u) * (1.0 + 0.14 * math.sin(t * 3.0))
            v = math.sin(t) * tip_taper
        else:
            v = math.sin(t) * (1.0 - 0.28 * u)
        pts.append(rot(u * length * 0.5, v * width * 0.5))
    draw.polygon(pts, fill=fill_rgba)

    if highlight_rgba is not None:
        h_pts = []
        for i in range(14):
            t = i / 14 * 2.0 * math.pi
            u = math.cos(t) * 0.62 - 0.12
            v = math.sin(t) * 0.44 * (1.0 - 0.28 * u) - 0.14
            h_pts.append(rot(u * length * 0.45, v * width * 0.42))
        draw.polygon(h_pts, fill=highlight_rgba)

    if vein_rgba is not None:
        draw.line(
            [rot(-length * 0.36, 0.0), rot(length * 0.30, 0.0)],
            fill=vein_rgba,
            width=max(1, int(length * 0.05)),
        )


def draw_oak_leaf(
    draw: ImageDraw.ImageDraw,
    cx: float,
    cy: float,
    angle: float,
    length: float,
    width: float,
    fill_rgba: tuple[int, int, int, int],
    highlight_rgba: tuple[int, int, int, int] | None = None,
) -> None:
    """Draws a scalloped/lobed oak leaf cluster silhouette (not an oval)."""
    cos_a = math.cos(angle)
    sin_a = math.sin(angle)

    def rot(lx: float, ly: float) -> tuple[float, float]:
        return (cx + lx * cos_a - ly * sin_a, cy + lx * sin_a + ly * cos_a)

    pts = []
    steps = 24
    for i in range(steps):
        t = i / steps * 2.0 * math.pi
        u = math.cos(t)
        lobe = 1.0 + 0.28 * math.sin(abs(u) * 3.2 * math.pi)
        taper = (0.72 + 0.28 * (1.0 - u) * 0.5) * (0.45 + 0.55 * math.sqrt(max(0.0, 1.0 - u * u * 0.85)))
        v = math.sin(t) * lobe * taper
        pts.append(rot(u * length * 0.5, v * width * 0.55))
    draw.polygon(pts, fill=fill_rgba)

    if highlight_rgba is not None:
        h_pts = []
        for i in range(16):
            t = i / 16 * 2.0 * math.pi
            u = math.cos(t) * 0.55 - 0.12
            v = math.sin(t) * 0.38 - 0.14
            h_pts.append(rot(u * length * 0.45, v * width * 0.45))
        draw.polygon(h_pts, fill=highlight_rgba)


def draw_organic_moss_tuft(
    draw: ImageDraw.ImageDraw,
    cx: float,
    cy: float,
    rx: float,
    ry: float,
    rng: np.random.Generator,
    ss: int = 2,
    light_dir: tuple[float, float] = (-0.55, -0.75),
    with_sprigs: bool = True,
) -> None:
    """Draws an irregular painterly gouache moss tuft (NO uniform round beads)."""
    # 1. Irregular dark forest base silhouette
    base_poly = organic_blob_poly(cx, cy, rx, ry, rng, n_pts=26, wobble=0.34, lobes=int(rng.integers(4, 7)))
    draw.polygon(base_poly, fill=(*jitter_color((36, 56, 28), rng, 8), 255))

    # 2. Overlapping organic sub-lobes for rich painterly contour
    n_sub = max(3, int((rx + ry) / (16 * ss)))
    for _ in range(n_sub):
        ox = rng.uniform(-rx * 0.52, rx * 0.52)
        oy = rng.uniform(-ry * 0.48, ry * 0.48)
        srx = rx * rng.uniform(0.30, 0.58)
        sry = ry * rng.uniform(0.28, 0.55)
        spoly = organic_blob_poly(cx + ox, cy + oy, srx, sry, rng, n_pts=16, wobble=0.30, lobes=4)
        draw.polygon(spoly, fill=(*jitter_color((44, 68, 32), rng, 9), 255))

    # 3. Mid moss gouache brush strokes
    n_mid = max(6, int((rx + ry) / (7.5 * ss)))
    for _ in range(n_mid):
        ox = rng.uniform(-rx * 0.58, rx * 0.58)
        oy = rng.uniform(-ry * 0.52, ry * 0.42)
        ang = rng.uniform(-math.pi, math.pi)
        ln = rng.uniform(5.0, 12.0) * ss
        wid = ln * rng.uniform(0.42, 0.65)
        col = jitter_color((78, 108, 46), rng, 15)
        draw_leaf(draw, cx + ox, cy + oy, ang, ln, wid, (*col, 245))

    # 4. Sunlit warm olive-chartreuse top-left moss tips
    n_hi = max(4, int((rx + ry) / (10.0 * ss)))
    for _ in range(n_hi):
        ox = rng.uniform(-rx * 0.48, rx * 0.34) + light_dir[0] * rx * 0.18
        oy = rng.uniform(-ry * 0.45, ry * 0.18) + light_dir[1] * ry * 0.18
        ang = rng.uniform(-1.2, 0.9)
        ln = rng.uniform(3.8, 8.6) * ss
        wid = ln * rng.uniform(0.45, 0.68)
        col = jitter_color((142, 168, 70), rng, 16)
        draw_leaf(draw, cx + ox, cy + oy, ang, ln, wid, (*col, 235))

    # 5. Tiny directional moss/grass sprigs peeking from the rim
    if with_sprigs:
        n_sp = max(2, int(rx / (12 * ss)))
        for _ in range(n_sp):
            ang = rng.uniform(0, math.pi * 2)
            px = cx + math.cos(ang) * rx * rng.uniform(0.62, 0.90)
            py = cy + math.sin(ang) * ry * rng.uniform(0.62, 0.90)
            l_len = rng.uniform(4.5, 9.0) * ss
            tip_col = jitter_color((120, 148, 58), rng, 16)
            draw_leaf(draw, px, py, ang, l_len, l_len * 0.42, (*tip_col, 245), pointed=True)


def draw_mossy_pebble(
    draw: ImageDraw.ImageDraw,
    cx: float,
    cy: float,
    rx: float,
    ry: float,
    rng: np.random.Generator,
    ss: int = 2,
) -> None:
    """Draws a softly faceted mossy corner river stone."""
    base_poly = organic_blob_poly(cx, cy, rx, ry, rng, n_pts=14, wobble=0.18, lobes=3)
    draw.polygon(base_poly, fill=(*jitter_color((72, 74, 68), rng, 8), 255))

    # Lower-right cool shadow face
    sh_poly = organic_blob_poly(cx + rx * 0.14, cy + ry * 0.16, rx * 0.78, ry * 0.72, rng, n_pts=12, wobble=0.14, lobes=3)
    draw.polygon(sh_poly, fill=(*jitter_color((52, 56, 52), rng, 7), 195))

    # Upper-left sunlit warm-grey stone facet
    lit_poly = organic_blob_poly(cx - rx * 0.16, cy - ry * 0.18, rx * 0.62, ry * 0.54, rng, n_pts=12, wobble=0.14, lobes=3)
    draw.polygon(lit_poly, fill=(*jitter_color((116, 114, 102), rng, 9), 235))

    # Crisp soft specular pebble highlight
    draw.ellipse(
        [cx - rx * 0.46, cy - ry * 0.46, cx - rx * 0.10, cy - ry * 0.20],
        fill=(162, 158, 140, 175),
    )

    # Small irregular moss cap hugging the upper corner edge
    draw_organic_moss_tuft(
        draw,
        cx - rx * 0.18,
        cy - ry * 0.26,
        rx * 0.54,
        ry * 0.36,
        rng,
        ss=ss,
        with_sprigs=False,
    )


def draw_twisting_vine(
    draw: ImageDraw.ImageDraw,
    pts: list[tuple[float, float]],
    w_start: float,
    w_end: float,
    rng: np.random.Generator,
    ss: int = 2,
    leaf_density: float = 1.0,
    with_tendril: bool = True,
) -> None:
    """Draws a twisting organic vine with tapered stem, paired leaves & spiral tendril."""
    # Main woody-green vine stem
    draw_tapered_stroke(draw, pts, w_start * ss, w_end * ss, (52, 70, 30, 255))
    # Subtle warm highlight thread along upper edge
    hi_pts = [(x - 0.55 * ss, y - 0.65 * ss) for x, y in pts[:-2]]
    draw_tapered_stroke(draw, hi_pts, w_start * 0.30 * ss, w_end * 0.25 * ss, (124, 148, 66, 165))

    n = len(pts)
    step = max(2, int(4.2 / max(leaf_density, 0.3)))
    side = 1 if rng.random() > 0.5 else -1
    for idx in range(3, n - 2, step):
        px, py = pts[idx]
        qx, qy = pts[min(idx + 1, n - 1)]
        tang = math.atan2(qy - py, qx - px)
        t = idx / max(n - 1, 1)
        scale = 1.05 - 0.42 * t

        # Main leaf
        ang = tang + side * rng.uniform(0.52, 1.08)
        ll = rng.uniform(9.5, 15.0) * ss * scale
        lw = ll * rng.uniform(0.48, 0.62)
        base_col = jitter_color((70, 108, 44), rng, 14)
        hi_col = jitter_color((148, 178, 76), rng, 14)
        draw_leaf(
            draw,
            px + math.cos(ang) * ll * 0.44,
            py + math.sin(ang) * ll * 0.44,
            ang,
            ll,
            lw,
            (*base_col, 255),
            (*hi_col, 225),
            (42, 64, 24, 185),
            pointed=True,
        )

        # Occasional small companion bud leaf on opposite side
        if rng.random() < 0.45:
            ang2 = tang - side * rng.uniform(0.65, 1.15)
            ll2 = ll * rng.uniform(0.58, 0.78)
            draw_leaf(
                draw,
                px + math.cos(ang2) * ll2 * 0.44,
                py + math.sin(ang2) * ll2 * 0.44,
                ang2,
                ll2,
                ll2 * 0.54,
                (*jitter_color((88, 126, 48), rng, 12), 255),
                (*jitter_color((162, 186, 84), rng, 12), 210),
                pointed=True,
            )
        side *= -1

    # Delicate curling tendril near the tip
    if with_tendril and n >= 4:
        tx, ty = pts[-2]
        qx, qy = pts[-1]
        base_ang = math.atan2(qy - ty, qx - tx)
        curl_pts = []
        curl_dir = 1 if rng.random() > 0.5 else -1
        for k in range(14):
            u = k / 13.0
            r = (4.5 - 3.4 * u) * ss
            a = base_ang + curl_dir * u * 3.6
            cx = qx + math.cos(base_ang) * u * 5.0 * ss + math.cos(a) * r * u
            cy = qy + math.sin(base_ang) * u * 5.0 * ss + math.sin(a) * r * u
            curl_pts.append((cx, cy))
        draw_tapered_stroke(draw, curl_pts, 1.2 * ss, 0.45 * ss, (78, 108, 42, 230))


# ---------------------------------------------------------------------------
# 1. bg_floor_v4.png (788x612)
# ---------------------------------------------------------------------------

def build_bg_floor_v4() -> Path:
    src = Image.open(OUT_DIR / "bg_floor_v2.png").convert("RGBA")
    arr = np.asarray(src, dtype=np.float32)
    h, w, _ = arr.shape
    assert (w, h) == (788, 612), f"Unexpected bg_floor_v2 size: {(w, h)}"

    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    nx = xx / (w - 1)
    ny = yy / (h - 1)

    dapple = fbm_noise(h, w, (150, 76, 36), seed=111)
    grain = fbm_noise(h, w, (20, 9), seed=212)

    # Warm golden sunlit clearing in the center
    dx = (nx - 0.48) / 0.42
    dy = (ny - 0.45) / 0.40
    dist = np.sqrt(dx * dx + dy * dy)
    sun_mask = smoothstep(1.16 - dist * 0.92)
    sun_mask *= (0.72 + 0.48 * smoothstep((dapple - 0.25) / 0.54))
    sun_mask = np.clip(sun_mask, 0.0, 1.0)

    # Secondary gentle warm sun pool upper-center-left
    d2 = np.sqrt(((nx - 0.32) / 0.26) ** 2 + ((ny - 0.30) / 0.24) ** 2)
    sun2 = smoothstep(1.0 - d2) * 0.38

    # Deeper mossy-emerald vignette along edges under the wooden frame
    edge_left = smoothstep(1.0 - nx / 0.19)
    edge_right = smoothstep(1.0 - (1.0 - nx) / 0.16)
    edge_top = smoothstep(1.0 - ny / 0.21)
    edge_bot = smoothstep(1.0 - (1.0 - ny) / 0.15)

    ao = np.clip(
        0.84 * edge_top + 0.70 * edge_left + 0.56 * edge_right + 0.50 * edge_bot
        + 0.38 * (edge_top * edge_left + edge_top * edge_right + edge_bot * edge_left + edge_bot * edge_right),
        0.0,
        1.0,
    )
    ao *= (0.76 + 0.38 * dapple)
    ao = np.clip(ao, 0.0, 1.0)

    rgb = arr[:, :, :3].copy()

    sun_tint = np.array([255.0, 236.0, 174.0], dtype=np.float32)
    sun_total = np.clip(sun_mask + sun2 * 0.6, 0.0, 1.0)
    rgb = rgb + (sun_tint - rgb) * (sun_total[:, :, None] * 0.20)
    rgb = rgb * (1.0 + sun_total[:, :, None] * 0.10)

    # Deep mossy-emerald edge tint (richer than neutral grey)
    emerald_ao = np.array([20.0, 38.0, 24.0], dtype=np.float32)
    rgb = rgb * (1.0 - ao[:, :, None] * 0.56) + emerald_ao * (ao[:, :, None] * 0.52)

    # Deep corner pockets
    cd_tl = np.sqrt((nx / 0.28) ** 2 + (ny / 0.28) ** 2)
    cd_tr = np.sqrt(((1.0 - nx) / 0.26) ** 2 + (ny / 0.28) ** 2)
    cd_bl = np.sqrt((nx / 0.24) ** 2 + ((1.0 - ny) / 0.24) ** 2)
    cd_br = np.sqrt(((1.0 - nx) / 0.24) ** 2 + ((1.0 - ny) / 0.24) ** 2)
    corner_ao = np.clip(
        smoothstep(1.0 - cd_tl) * 0.48
        + smoothstep(1.0 - cd_tr) * 0.42
        + smoothstep(1.0 - cd_bl) * 0.34
        + smoothstep(1.0 - cd_br) * 0.34,
        0.0,
        0.62,
    )
    rgb = rgb * (1.0 - corner_ao[:, :, None]) + emerald_ao * (corner_ao[:, :, None] * 0.78)
    rgb += (grain[:, :, None] - 0.5) * 6.5

    base = np.dstack([np.clip(rgb, 0, 255), arr[:, :, 3]])

    # Subtle low-contrast painterly clover, pebbles & grass tufts (2x supersampled)
    ss = 2
    rng = np.random.default_rng(1414)
    acc = Image.new("RGBA", (w * ss, h * ss), (0, 0, 0, 0))
    adraw = ImageDraw.Draw(acc)

    # Tiny smooth pebbles scattered near edges and mid-ground
    for _ in range(34):
        px = rng.uniform(28, w - 28) * ss
        py = rng.uniform(28, h - 28) * ss
        prx = rng.uniform(2.5, 5.8) * ss
        pry = prx * rng.uniform(0.62, 0.85)
        col = jitter_color((114, 110, 96), rng, 14)
        adraw.ellipse([px - prx, py - pry, px + prx, py + pry], fill=(*col, 72))
        adraw.ellipse([px - prx * 0.55, py - pry * 0.6, px + prx * 0.1, py - pry * 0.1], fill=(168, 160, 136, 56))

    # Subtle low-contrast clover patches (3 rounded leaflets)
    for _ in range(28):
        cx = rng.uniform(34, w - 34) * ss
        cy = rng.uniform(34, h - 34) * ss
        base_a = rng.uniform(0, math.pi * 2)
        c_col = jitter_color((92, 120, 62), rng, 14)
        for k in range(3):
            a = base_a + k * (2.0 * math.pi / 3.0) + rng.uniform(-0.18, 0.18)
            r = rng.uniform(2.8, 4.4) * ss
            lx = cx + math.cos(a) * r * 0.92
            ly = cy + math.sin(a) * r * 0.92
            adraw.ellipse([lx - r * 0.72, ly - r * 0.68, lx + r * 0.72, ly + r * 0.68], fill=(*c_col, 78))

    # Tiny grass blade wisps
    for _ in range(42):
        gx = rng.uniform(22, w - 22) * ss
        gy = rng.uniform(22, h - 22) * ss
        n_blades = int(rng.integers(2, 4))
        for _ in range(n_blades):
            ang = rng.uniform(-1.9, -1.2)
            bl = rng.uniform(5.0, 9.5) * ss
            col = jitter_color((78, 108, 52), rng, 14)
            draw_leaf(adraw, gx + rng.uniform(-3, 3) * ss, gy, ang, bl, bl * 0.30, (*col, 68), pointed=True)

    # Very rare tiny cream wildflower specks (near edges so center stays clean)
    for _ in range(12):
        side = rng.integers(0, 4)
        if side == 0:
            fx, fy = rng.uniform(30, w - 30), rng.uniform(26, 120)
        elif side == 1:
            fx, fy = rng.uniform(30, w - 30), rng.uniform(h - 110, h - 28)
        elif side == 2:
            fx, fy = rng.uniform(26, 140), rng.uniform(40, h - 40)
        else:
            fx, fy = rng.uniform(w - 140, w - 26), rng.uniform(40, h - 40)
        fxs, fys = fx * ss, fy * ss
        fr = rng.uniform(1.6, 2.6) * ss
        for p in range(5):
            pa = p / 5.0 * math.pi * 2
            px = fxs + math.cos(pa) * fr * 1.35
            py = fys + math.sin(pa) * fr * 1.35
            adraw.ellipse([px - fr * 0.72, py - fr * 0.72, px + fr * 0.72, py + fr * 0.72], fill=(238, 226, 184, 88))
        adraw.ellipse([fxs - fr * 0.55, fys - fr * 0.55, fxs + fr * 0.55, fys + fr * 0.55], fill=(208, 168, 86, 105))

    acc_lo = np.asarray(acc.resize((w, h), resample=Image.Resampling.LANCZOS), dtype=np.float32)
    comp = blend_over(base, acc_lo)
    out_path = OUT_DIR / "bg_floor_v4.png"
    Image.fromarray(np.clip(comp, 0, 255).astype(np.uint8), mode="RGBA").save(out_path)
    return out_path


# ---------------------------------------------------------------------------
# 2. room_frame_v4.png (860x720) — organic moss tufts, corner pebbles, vines
# ---------------------------------------------------------------------------

def _draw_branch_twig_ss(
    draw: ImageDraw.ImageDraw,
    x0: float,
    y0: float,
    angle: float,
    length: float,
    w_start: float,
    rng: np.random.Generator,
    ss: int = 2,
) -> None:
    c1 = angle + rng.uniform(-0.32, 0.32)
    c2 = angle + rng.uniform(-0.38, 0.38)
    p0 = (x0, y0)
    p1 = (x0 + math.cos(c1) * length * 0.35, y0 + math.sin(c1) * length * 0.35)
    p2 = (x0 + math.cos(c2) * length * 0.70, y0 + math.sin(c2) * length * 0.70)
    p3 = (x0 + math.cos(angle) * length, y0 + math.sin(angle) * length)
    pts = sample_cubic_bezier(p0, p1, p2, p3, steps=20)

    draw_tapered_stroke(draw, pts, w_start * ss, 0.9 * ss, (72, 48, 28, 255))
    hi_pts = [(x - 0.7 * ss, y - 0.8 * ss) for x, y in pts[:-3]]
    draw_tapered_stroke(draw, hi_pts, w_start * 0.30 * ss, 0.45 * ss, (148, 108, 62, 165))

    # Small side sub-twig
    mid_idx = len(pts) // 2
    mx, my = pts[mid_idx]
    sub_ang = angle + (1 if rng.random() > 0.5 else -1) * rng.uniform(0.45, 0.82)
    sub_len = length * rng.uniform(0.38, 0.52)
    sp = sample_cubic_bezier(
        (mx, my),
        (mx + math.cos(sub_ang) * sub_len * 0.5, my + math.sin(sub_ang) * sub_len * 0.5),
        (mx + math.cos(sub_ang + 0.15) * sub_len * 0.8, my + math.sin(sub_ang + 0.15) * sub_len * 0.8),
        (mx + math.cos(sub_ang) * sub_len, my + math.sin(sub_ang) * sub_len),
        steps=10,
    )
    draw_tapered_stroke(draw, sp, w_start * 0.48 * ss, 0.7 * ss, (76, 52, 30, 255))
    draw_leaf(
        draw,
        sp[-1][0],
        sp[-1][1],
        sub_ang,
        rng.uniform(9.5, 13.5) * ss,
        rng.uniform(5.2, 7.2) * ss,
        (*jitter_color((80, 118, 48), rng, 12), 255),
        (*jitter_color((156, 182, 82), rng, 12), 220),
        pointed=True,
    )

    for idx in (len(pts) - 9, len(pts) - 5, len(pts) - 2):
        px, py = pts[idx]
        qx, qy = pts[min(idx + 1, len(pts) - 1)]
        tang = math.atan2(qy - py, qx - px)
        for side in (-1, 1):
            if rng.random() < 0.72:
                la = tang + side * rng.uniform(0.48, 1.05)
                ll = rng.uniform(8.5, 13.5) * ss
                draw_leaf(
                    draw,
                    px + math.cos(la) * ll * 0.42,
                    py + math.sin(la) * ll * 0.42,
                    la,
                    ll,
                    ll * 0.52,
                    (*jitter_color((74, 112, 46), rng, 13), 255),
                    (*jitter_color((150, 178, 78), rng, 13), 220),
                    pointed=True,
                )


def build_room_frame_v4() -> Path:
    base_img = Image.open(OUT_DIR / "room_frame_v2.png").convert("RGBA")
    w, h = base_img.size
    assert (w, h) == (860, 720), f"Unexpected room_frame_v2 size: {(w, h)}"
    base_arr = np.asarray(base_img, dtype=np.float32)

    ys, xs = np.where(base_arr[:, :, 3] < 10)
    ox0, oy0, ox1, oy1 = int(xs.min()), int(ys.min()), int(xs.max()) + 1, int(ys.max()) + 1

    # 1) Deep soft 3D inner cast shadow onto the arena floor
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    shadow_noise = fbm_noise(h, w, (70, 32, 16), seed=313)

    d_top = yy - oy0
    d_left = xx - ox0
    d_right = (ox1 - 1) - xx
    d_bot = (oy1 - 1) - yy
    inside = (xx >= ox0) & (xx < ox1) & (yy >= oy0) & (yy < oy1)

    sh_top = np.exp(-np.clip(d_top, 0.0, 220.0) / 18.5) * 0.78 * (d_top >= 0)
    sh_left = np.exp(-np.clip(d_left, 0.0, 220.0) / 15.0) * 0.66 * (d_left >= 0)
    sh_right = np.exp(-np.clip(d_right, 0.0, 220.0) / 10.5) * 0.46 * (d_right >= 0)
    sh_bot = np.exp(-np.clip(d_bot, 0.0, 220.0) / 9.5) * 0.38 * (d_bot >= 0)

    sh = 1.0 - (1.0 - sh_top) * (1.0 - sh_left) * (1.0 - sh_right) * (1.0 - sh_bot)
    lip = np.maximum.reduce([
        np.exp(-np.clip(d_top, 0.0, 44.0) / 4.6) * 0.62,
        np.exp(-np.clip(d_left, 0.0, 44.0) / 3.8) * 0.50,
        np.exp(-np.clip(d_right, 0.0, 44.0) / 3.2) * 0.38,
        np.exp(-np.clip(d_bot, 0.0, 44.0) / 3.2) * 0.32,
    ])
    sh = np.clip(sh + lip * 0.56, 0.0, 0.90)
    sh *= (0.84 + 0.30 * shadow_noise)
    sh = np.where(inside, np.clip(sh, 0.0, 0.86), 0.0)

    shadow_img = np.zeros((h, w, 4), dtype=np.float32)
    shadow_img[:, :, 0] = 16.0
    shadow_img[:, :, 1] = 28.0
    shadow_img[:, :, 2] = 18.0
    shadow_img[:, :, 3] = sh * 255.0
    shadow_pil = Image.fromarray(shadow_img.astype(np.uint8), mode="RGBA").filter(
        ImageFilter.GaussianBlur(radius=3.2)
    )
    s_arr = np.asarray(shadow_pil, dtype=np.float32)
    s_arr[:, :, 3] = np.where(inside, s_arr[:, :, 3], 0.0)

    # 2) Supersampled organic moss tufts, mossy corner pebbles, twisting vines & twigs
    ss = 2
    rng = np.random.default_rng(2026)
    fol_hi = Image.new("RGBA", (w * ss, h * ss), (0, 0, 0, 0))
    fdraw = ImageDraw.Draw(fol_hi)

    # Asymmetric corner wooden twigs reaching into the arena opening
    _draw_branch_twig_ss(fdraw, (ox0 - 8) * ss, (oy0 + 4) * ss, math.radians(33), 56 * ss, 5.6, rng, ss)
    _draw_branch_twig_ss(fdraw, (ox0 + 14) * ss, (oy0 - 8) * ss, math.radians(60), 36 * ss, 3.8, rng, ss)
    _draw_branch_twig_ss(fdraw, (ox1 + 8) * ss, (oy0 + 6) * ss, math.radians(148), 50 * ss, 5.2, rng, ss)
    _draw_branch_twig_ss(fdraw, (ox1 - 24) * ss, (oy0 - 6) * ss, math.radians(122), 34 * ss, 3.6, rng, ss)
    _draw_branch_twig_ss(fdraw, (ox0 - 6) * ss, (oy1 - 4) * ss, math.radians(-38), 32 * ss, 4.0, rng, ss)
    _draw_branch_twig_ss(fdraw, (ox1 + 6) * ss, (oy1 - 4) * ss, math.radians(-144), 34 * ss, 4.2, rng, ss)

    # Asymmetric top beam joint twigs
    _draw_branch_twig_ss(fdraw, (ox0 + 206) * ss, (oy0 - 6) * ss, math.radians(112), 28 * ss, 3.2, rng, ss)
    _draw_branch_twig_ss(fdraw, (ox0 + 542) * ss, (oy0 - 6) * ss, math.radians(68), 30 * ss, 3.4, rng, ss)

    # Organic irregular moss tufts clustered asymmetrically (NO straight row of circles!)
    tuft_specs = [
        # Top-left heavy cluster
        (ox0 + 12, oy0 + 3, 28, 17),
        (ox0 + 44, oy0 + 2, 22, 13),
        (ox0 + 78, oy0 - 1, 16, 10),
        # Upper beam left-center joint
        (ox0 + 194, oy0 + 2, 26, 15),
        (ox0 + 224, oy0 + 0, 17, 11),
        (ox0 + 252, oy0 - 2, 13, 8),
        # Small isolated tuft near middle
        (ox0 + 368, oy0 - 1, 15, 9),
        # Upper beam right-center joint
        (ox0 + 528, oy0 + 2, 25, 14),
        (ox0 + 558, oy0 + 0, 18, 12),
        # Top-right lush cluster
        (ox1 - 76, oy0 + 1, 20, 12),
        (ox1 - 38, oy0 + 3, 28, 16),
        (ox1 - 8, oy0 + 4, 24, 15),
        # Left beam asymmetric patches
        (ox0 + 0, oy0 + 54, 13, 22),
        (ox0 - 1, oy0 + 128, 11, 20),
        (ox0 + 1, oy0 + 312, 10, 18),
        (ox0 + 0, oy0 + 478, 12, 22),
        (ox0 + 4, oy1 - 14, 16, 20),
        # Right beam asymmetric patches
        (ox1 + 1, oy0 + 76, 12, 22),
        (ox1 + 0, oy0 + 258, 11, 19),
        (ox1 + 1, oy0 + 432, 12, 24),
        (ox1 - 3, oy1 - 14, 16, 20),
        # Sparse low bottom-edge tufts (keep paddle area wide open!)
        (ox0 + 48, oy1 + 1, 20, 10),
        (ox0 + 132, oy1 + 2, 14, 8),
        (ox1 - 138, oy1 + 2, 15, 8),
        (ox1 - 46, oy1 + 1, 22, 10),
    ]
    for tx, ty, trx, try_ in tuft_specs:
        draw_organic_moss_tuft(fdraw, tx * ss, ty * ss, trx * ss, try_ * ss, rng, ss=ss)

    # Mossy corner river pebbles anchoring the 4 corners
    corner_pebbles = [
        # Top-left
        (ox0 + 8, oy0 + 8, 12, 9),
        (ox0 + 23, oy0 + 4, 8, 6.5),
        (ox0 + 5, oy0 + 22, 7.5, 6),
        # Top-right
        (ox1 - 9, oy0 + 7, 11.5, 8.5),
        (ox1 - 24, oy0 + 3, 7.5, 6),
        # Bottom-left
        (ox0 + 10, oy1 - 6, 11, 8),
        (ox0 + 25, oy1 - 3, 7.5, 5.5),
        # Bottom-right
        (ox1 - 10, oy1 - 6, 11.5, 8.5),
        (ox1 - 26, oy1 - 3, 7.5, 5.5),
    ]
    for px, py, prx, pry in corner_pebbles:
        draw_mossy_pebble(fdraw, px * ss, py * ss, prx * ss, pry * ss, rng, ss=ss)

    # Twisting organic vines with leaves and spiral tendrils
    vine_specs = [
        ((ox0 + 62, oy0 - 4), (ox0 + 48, oy0 + 16), (ox0 + 74, oy0 + 30), (ox0 + 66, oy0 + 48), 3.1, 0.9, 1.15),
        ((ox0 + 204, oy0 - 4), (ox0 + 190, oy0 + 18), (ox0 + 216, oy0 + 34), (ox0 + 198, oy0 + 52), 3.0, 0.9, 1.10),
        ((ox0 + 368, oy0 - 4), (ox0 + 356, oy0 + 12), (ox0 + 380, oy0 + 22), (ox0 + 372, oy0 + 36), 2.4, 0.8, 0.95),
        ((ox0 + 538, oy0 - 4), (ox0 + 556, oy0 + 14), (ox0 + 526, oy0 + 32), (ox0 + 544, oy0 + 48), 3.0, 0.9, 1.10),
        ((ox1 - 56, oy0 - 4), (ox1 - 40, oy0 + 16), (ox1 - 74, oy0 + 32), (ox1 - 64, oy0 + 46), 3.0, 0.9, 1.10),
        # Side vines peeking inward
        ((ox0 - 4, oy0 + 146), (ox0 + 14, oy0 + 158), (ox0 + 10, oy0 + 178), (ox0 + 26, oy0 + 188), 2.5, 0.8, 1.0),
        ((ox1 + 4, oy0 + 272), (ox1 - 14, oy0 + 286), (ox1 - 8, oy0 + 306), (ox1 - 24, oy0 + 318), 2.5, 0.8, 1.0),
    ]
    for p0, p1, p2, p3, ws, we, ld in vine_specs:
        pts = sample_cubic_bezier(
            (p0[0] * ss, p0[1] * ss),
            (p1[0] * ss, p1[1] * ss),
            (p2[0] * ss, p2[1] * ss),
            (p3[0] * ss, p3[1] * ss),
            steps=24,
        )
        draw_twisting_vine(fdraw, pts, ws, we, rng, ss=ss, leaf_density=ld, with_tendril=True)

    # Downsample foliage smoothly & add thin warm #2C1E16 outline
    fol_lo = fol_hi.resize((w, h), resample=Image.Resampling.LANCZOS)
    foliage_outlined = apply_outline(fol_lo, thickness=1.40, color=OUTLINE_COLOR, strength=0.76)

    # Soft cast shadow from overhanging moss/vines/pebbles onto arena floor
    fol_a = np.asarray(foliage_outlined, dtype=np.float32)[:, :, 3]
    fol_sh_img = Image.fromarray(fol_a.astype(np.uint8), mode="L").filter(ImageFilter.GaussianBlur(radius=5.2))
    fol_sh_shifted = Image.new("L", (w, h), 0)
    fol_sh_shifted.paste(fol_sh_img, (4, 6))
    fs_arr = np.zeros((h, w, 4), dtype=np.float32)
    fs_arr[:, :, 0] = 16.0
    fs_arr[:, :, 1] = 28.0
    fs_arr[:, :, 2] = 18.0
    fs_arr[:, :, 3] = np.where(inside, np.asarray(fol_sh_shifted, dtype=np.float32) * 0.46, 0.0)

    comp = blend_over(np.zeros_like(base_arr), s_arr)
    comp = blend_over(comp, fs_arr)
    comp = blend_over(comp, base_arr)
    comp = blend_over(comp, np.asarray(foliage_outlined, dtype=np.float32))

    out_path = OUT_DIR / "room_frame_v4.png"
    Image.fromarray(np.clip(comp, 0, 255).astype(np.uint8), mode="RGBA").save(out_path)
    return out_path


# ---------------------------------------------------------------------------
# 3. tree_shadow_v1.png (206x168)
# ---------------------------------------------------------------------------

def build_tree_shadow_v1() -> Path:
    w, h = 206, 168
    rng = np.random.default_rng(424)
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)

    cx, cy = w * 0.50, h * 0.51
    # Irregular organic oak shadow silhouette
    outer_poly = organic_blob_poly(cx, cy, 80, 62, rng, n_pts=40, wobble=0.18, lobes=7)
    draw.polygon(outer_poly, fill=(18, 36, 30, 148))

    for ang in np.linspace(0, math.pi * 2, 10, endpoint=False):
        ox = math.cos(ang) * rng.uniform(34, 54)
        oy = math.sin(ang) * rng.uniform(24, 38)
        sub_poly = organic_blob_poly(cx + ox, cy + oy, rng.uniform(24, 36), rng.uniform(18, 28), rng, n_pts=18, wobble=0.24, lobes=5)
        draw.polygon(sub_poly, fill=(16, 34, 28, 128))

    # Natural lacy sunlight dapples filtering between leaves
    hole_layer = Image.new("L", (w, h), 255)
    hdraw = ImageDraw.Draw(hole_layer)
    for _ in range(30):
        ang = rng.uniform(0, math.pi * 2)
        dist = rng.uniform(14, 68)
        hx = cx + math.cos(ang) * dist
        hy = cy + math.sin(ang) * dist * 0.78
        hrx = rng.uniform(3.2, 8.6)
        hry = hrx * rng.uniform(0.65, 0.92)
        hp = organic_blob_poly(hx, hy, hrx, hry, rng, n_pts=10, wobble=0.22, lobes=3)
        hdraw.polygon(hp, fill=int(rng.integers(125, 178)))

    hole_arr = np.asarray(hole_layer.filter(ImageFilter.GaussianBlur(radius=4.0)), dtype=np.float32) / 255.0
    blurred = img.filter(ImageFilter.GaussianBlur(radius=8.5))
    arr = np.asarray(blurred, dtype=np.float32)
    arr[:, :, 0] = 16.0
    arr[:, :, 1] = 36.0
    arr[:, :, 2] = 30.0
    noise = fbm_noise(h, w, (32, 14), seed=425)
    arr[:, :, 3] = np.clip(arr[:, :, 3] * hole_arr * (0.76 + 0.36 * noise) * 0.92, 0, 158)

    out_path = OUT_DIR / "tree_shadow_v1.png"
    Image.fromarray(arr.astype(np.uint8), mode="RGBA").save(out_path)
    return out_path


# ---------------------------------------------------------------------------
# 4. tree_trunk_v1.png (100x116) — rich gnarled bark & mossy roots
# ---------------------------------------------------------------------------

def build_tree_trunk_v1() -> Path:
    w, h = 100, 116
    ss = 4
    sw, sh = w * ss, h * ss
    rng = np.random.default_rng(525)

    img = Image.new("RGBA", (sw, sh), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)

    # Organic curved spreading oak roots
    root_specs = [
        ((40, 62), (31, 78), (18, 89), (9, 97), 16.5, 2.4, (98, 66, 40)),
        ((38, 68), (26, 77), (14, 82), (7, 86), 12.5, 2.0, (86, 56, 34)),
        ((45, 70), (42, 86), (37, 98), (33, 108), 15.0, 2.6, (88, 58, 36)),
        ((52, 70), (55, 86), (58, 97), (61, 106), 13.0, 2.4, (74, 48, 28)),
        ((57, 64), (67, 78), (79, 89), (90, 96), 16.0, 2.4, (72, 46, 28)),
        ((59, 68), (72, 74), (84, 78), (92, 82), 11.5, 2.0, (64, 42, 26)),
    ]

    sh_layer = Image.new("RGBA", (sw, sh), (0, 0, 0, 0))
    sdraw = ImageDraw.Draw(sh_layer)
    for p0, p1, p2, p3, w0, w1, _ in root_specs:
        pts = sample_cubic_bezier(
            (p0[0] * ss, (p0[1] + 2.8) * ss),
            (p1[0] * ss, (p1[1] + 2.8) * ss),
            (p2[0] * ss, (p2[1] + 2.8) * ss),
            (p3[0] * ss, (p3[1] + 2.8) * ss),
            22,
        )
        draw_tapered_stroke(sdraw, pts, w0 * 1.25 * ss, w1 * 1.9 * ss, (24, 20, 14, 125))
    sh_layer = sh_layer.filter(ImageFilter.GaussianBlur(radius=2.5 * ss))

    for p0, p1, p2, p3, w0, w1, rgb in root_specs:
        pts = sample_cubic_bezier(
            (p0[0] * ss, p0[1] * ss),
            (p1[0] * ss, p1[1] * ss),
            (p2[0] * ss, p2[1] * ss),
            (p3[0] * ss, p3[1] * ss),
            22,
        )
        draw_tapered_stroke(draw, pts, w0 * ss, w1 * ss, (*rgb, 255))
        # Dark crevice shadow on lower side of root
        sh_pts = [(x + 0.6 * ss, y + 1.8 * ss) for x, y in pts]
        draw_tapered_stroke(draw, sh_pts, w0 * 0.28 * ss, w1 * 0.25 * ss, (40, 26, 16, 140))
        # Warm rim highlight on upper-left roots
        if p3[0] < 54:
            hpts = [(x - 0.9 * ss, y - 1.3 * ss) for x, y in pts[:-3]]
            draw_tapered_stroke(draw, hpts, w0 * 0.28 * ss, 0.8 * ss, (164, 118, 70, 185))

    # Gnarled flared oak trunk body with rounded top tucked under canopy
    left_edge = sample_cubic_bezier((35 * ss, 14 * ss), (37 * ss, 36 * ss), (33 * ss, 60 * ss), (25 * ss, 89 * ss), 24)
    right_edge = sample_cubic_bezier((63 * ss, 14 * ss), (61 * ss, 36 * ss), (64 * ss, 60 * ss), (74 * ss, 89 * ss), 24)
    top_arc = sample_cubic_bezier((63 * ss, 14 * ss), (54 * ss, 8 * ss), (44 * ss, 8 * ss), (35 * ss, 14 * ss), 12)
    bottom_arc = sample_cubic_bezier((74 * ss, 89 * ss), (58 * ss, 102 * ss), (41 * ss, 102 * ss), (25 * ss, 89 * ss), 14)
    trunk_poly = left_edge + bottom_arc[1:] + right_edge[::-1][1:] + top_arc[1:-1]
    draw.polygon(trunk_poly, fill=(94, 62, 38, 255))

    # Sinuous carved bark furrows & warm ridge highlights
    detail = Image.new("RGBA", (sw, sh), (0, 0, 0, 0))
    ddraw = ImageDraw.Draw(detail)
    ridge_specs = [
        ((38, 16), (39, 34), (34, 58), (24, 88), 2.1, (48, 30, 18, 225)),
        ((42, 14), (44, 38), (39, 62), (35, 93), 2.3, (44, 27, 17, 230)),
        ((48, 13), (47, 36), (51, 64), (49, 95), 2.2, (46, 28, 18, 220)),
        ((54, 14), (56, 36), (55, 62), (62, 92), 2.1, (42, 26, 16, 220)),
        ((59, 16), (59, 38), (63, 60), (72, 86), 1.9, (38, 24, 15, 210)),
        # Smaller secondary bark cracks
        ((45, 22), (46, 32), (44, 42), (44, 52), 1.2, (52, 32, 19, 175)),
        ((52, 58), (54, 68), (52, 78), (54, 88), 1.3, (50, 30, 18, 180)),
    ]
    for p0, p1, p2, p3, rw, col in ridge_specs:
        pts = sample_cubic_bezier(
            (p0[0] * ss, p0[1] * ss),
            (p1[0] * ss, p1[1] * ss),
            (p2[0] * ss, p2[1] * ss),
            (p3[0] * ss, p3[1] * ss),
            20,
        )
        draw_tapered_stroke(ddraw, pts, rw * 0.72 * ss, rw * 1.15 * ss, col)

    lit_specs = [
        ((36.5, 18), (37.5, 36), (32.5, 58), (27, 80), 3.1, (172, 124, 74, 190)),
        ((40.8, 19), (41.8, 38), (37.5, 58), (34, 78), 2.4, (152, 108, 62, 170)),
        ((46.0, 22), (45.2, 36), (48.0, 56), (46.5, 76), 1.6, (132, 92, 52, 130)),
    ]
    for p0, p1, p2, p3, rw, col in lit_specs:
        pts = sample_cubic_bezier(
            (p0[0] * ss, p0[1] * ss),
            (p1[0] * ss, p1[1] * ss),
            (p2[0] * ss, p2[1] * ss),
            (p3[0] * ss, p3[1] * ss),
            18,
        )
        draw_tapered_stroke(ddraw, pts, rw * ss, rw * 0.60 * ss, col)

    # Cozy oak hollow/knot with warm bark lip
    ddraw.ellipse([43 * ss, 42 * ss, 54 * ss, 57 * ss], fill=(48, 30, 18, 255))
    ddraw.ellipse([45 * ss, 44.5 * ss, 52 * ss, 54.5 * ss], fill=(28, 18, 12, 255))
    ddraw.arc([41.5 * ss, 41 * ss, 55.5 * ss, 58 * ss], start=120, end=255, fill=(154, 108, 62, 210), width=int(2.0 * ss))

    base_arr = np.asarray(img, dtype=np.float32)
    comp = blend_over(base_arr, np.asarray(detail, dtype=np.float32))
    mask = base_arr[:, :, 3] > 20

    yy, xx = np.mgrid[0:sh, 0:sw].astype(np.float32)
    nx = xx / ss
    ny = yy / ss
    bark_noise = fbm_noise(sh, sw, (36, 16, 8), seed=526)
    light_l = smoothstep(1.0 - (nx - 24.0) / 40.0) * smoothstep(1.0 - (ny - 12.0) / 90.0)
    shade_r = smoothstep((nx - 50.0) / 28.0)
    top_sh = smoothstep(1.0 - (ny - 8.0) / 26.0) * 0.62

    rgb = comp[:, :, :3]
    rgb += light_l[:, :, None] * np.array([34.0, 22.0, 9.0])
    rgb -= shade_r[:, :, None] * np.array([28.0, 21.0, 15.0])
    rgb -= top_sh[:, :, None] * np.array([40.0, 34.0, 26.0])
    rgb += (bark_noise[:, :, None] - 0.5) * 18.0
    comp[:, :, :3] = np.where(mask[:, :, None], np.clip(rgb, 0, 255), comp[:, :, :3])

    trunk_hi = Image.fromarray(comp.astype(np.uint8), mode="RGBA")

    # Organic mossy cushions tucked smoothly into root crevices (NOT round pancakes!)
    moss = Image.new("RGBA", (sw, sh), (0, 0, 0, 0))
    mdraw = ImageDraw.Draw(moss)
    draw_organic_moss_tuft(mdraw, 29 * ss, 86 * ss, 11 * ss, 6.5 * ss, rng, ss=ss, with_sprigs=False)
    draw_organic_moss_tuft(mdraw, 65 * ss, 84 * ss, 12 * ss, 6.8 * ss, rng, ss=ss, with_sprigs=False)
    draw_organic_moss_tuft(mdraw, 48 * ss, 94 * ss, 8 * ss, 4.5 * ss, rng, ss=ss, with_sprigs=False)
    draw_organic_moss_tuft(mdraw, 59 * ss, 64 * ss, 6.5 * ss, 4.5 * ss, rng, ss=ss, with_sprigs=False)

    combined_hi = blend_over(np.asarray(trunk_hi, dtype=np.float32), np.asarray(moss, dtype=np.float32))
    trunk_lo = Image.fromarray(np.clip(combined_hi, 0, 255).astype(np.uint8), mode="RGBA").resize(
        (w, h), resample=Image.Resampling.LANCZOS
    )
    outlined = apply_outline(trunk_lo, thickness=1.65, color=OUTLINE_COLOR, strength=0.90)

    sh_lo = sh_layer.resize((w, h), resample=Image.Resampling.LANCZOS)
    final = blend_over(np.asarray(sh_lo, dtype=np.float32), np.asarray(outlined, dtype=np.float32))

    out_path = OUT_DIR / "tree_trunk_v1.png"
    Image.fromarray(np.clip(final, 0, 255).astype(np.uint8), mode="RGBA").save(out_path)
    return out_path


# ---------------------------------------------------------------------------
# 5. tree_canopy_v1.png (188x172) — jagged organic oak crown, golden rim-light
# ---------------------------------------------------------------------------

def _draw_oak_cluster_ss(
    draw: ImageDraw.ImageDraw,
    cx: float,
    cy: float,
    rx: float,
    ry: float,
    rng: np.random.Generator,
    base_rgb: tuple[int, int, int],
    rim_rgb: tuple[int, int, int],
    n_leaves: int = 16,
    ss: int = 3,
) -> None:
    # Irregular organic core mass (NOT circles!)
    core = organic_blob_poly(cx, cy, rx * 0.88, ry * 0.84, rng, n_pts=24, wobble=0.28, lobes=6)
    draw.polygon(core, fill=(*jitter_color(base_rgb, rng, 9), 255))

    # Jagged ring of overlapping oak leaves forming a lush textured canopy silhouette
    for i in range(n_leaves):
        ang = (i / n_leaves) * math.pi * 2.0 + rng.uniform(-0.22, 0.22)
        dist = rng.uniform(0.56, 0.82)
        ox = math.cos(ang) * rx * dist
        oy = math.sin(ang) * ry * dist
        ll = rng.uniform(13.0, 20.0) * ss
        lw = ll * rng.uniform(0.56, 0.72)
        col = jitter_color(rim_rgb, rng, 12)
        draw_oak_leaf(draw, cx + ox, cy + oy, ang, ll, lw, (*col, 255))


def build_tree_canopy_v1() -> Path:
    w, h = 188, 172
    ss = 3
    sw, sh = w * ss, h * ss
    rng = np.random.default_rng(626)
    img = Image.new("RGBA", (sw, sh), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)

    # Layer 1: Deep emerald-pine shadow canopy
    under_clusters = [
        (94, 108, 60, 42),
        (52, 102, 38, 32),
        (134, 100, 38, 32),
        (38, 80, 30, 28),
        (148, 78, 30, 28),
        (94, 122, 46, 28),
        (64, 118, 30, 24),
        (124, 116, 30, 24),
    ]
    for cx, cy, rx, ry in under_clusters:
        _draw_oak_cluster_ss(
            draw, cx * ss, cy * ss, rx * ss, ry * ss, rng,
            base_rgb=(28, 60, 38), rim_rgb=(40, 74, 44), n_leaves=14, ss=ss,
        )

    # Layer 2: Rich mid forest-olive body
    mid_clusters = [
        (94, 82, 56, 40),
        (52, 78, 36, 30),
        (132, 76, 36, 30),
        (66, 56, 36, 28),
        (118, 56, 36, 28),
        (94, 46, 40, 30),
        (76, 98, 34, 24),
        (114, 96, 32, 24),
    ]
    for cx, cy, rx, ry in mid_clusters:
        _draw_oak_cluster_ss(
            draw, cx * ss, cy * ss, rx * ss, ry * ss, rng,
            base_rgb=(66, 106, 46), rim_rgb=(84, 124, 54), n_leaves=16, ss=ss,
        )

    # Layer 3: Upper-left warm sunlit crown
    sun_clusters = [
        (74, 48, 34, 26),
        (100, 42, 32, 24),
        (50, 62, 26, 22),
        (78, 72, 28, 22),
        (114, 66, 24, 18),
        (92, 32, 26, 18),
    ]
    for cx, cy, rx, ry in sun_clusters:
        _draw_oak_cluster_ss(
            draw, cx * ss, cy * ss, rx * ss, ry * ss, rng,
            base_rgb=(126, 156, 62), rim_rgb=(146, 174, 72), n_leaves=14, ss=ss,
        )

    # Layer 4: Strong golden-sunlit rim-light dabs in upper-left
    hi_spots = [
        (64, 38, 18, 13),
        (88, 28, 20, 12),
        (46, 54, 14, 10),
        (72, 62, 14, 10),
        (104, 42, 12, 9),
    ]
    for cx, cy, rx, ry in hi_spots:
        for _ in range(9):
            ox = rng.uniform(-rx, rx) * ss
            oy = rng.uniform(-ry, ry) * ss
            ll = rng.uniform(8.5, 13.5) * ss
            ang = rng.uniform(-0.9, 0.7)
            col = jitter_color((196, 208, 92), rng, 15)
            draw_oak_leaf(draw, cx * ss + ox, cy * ss + oy, ang, ll, ll * 0.58, (*col, 245))

    # Warm coral berries & cream blossoms nestled into foliage
    berries = [
        (58, 68), (62, 70), (56, 72),
        (120, 76), (124, 78),
        (84, 58), (88, 60),
        (102, 88), (105, 90),
    ]
    for bx, by in berries:
        r = rng.uniform(2.2, 3.0) * ss
        draw.ellipse([bx * ss - r, by * ss - r, bx * ss + r, by * ss + r], fill=(214, 88, 62, 255))
        draw.ellipse(
            [bx * ss - r * 0.55, by * ss - r * 0.6, bx * ss - r * 0.08, by * ss - r * 0.12],
            fill=(252, 186, 138, 245),
        )

    blossoms = [(70, 48), (94, 38), (112, 58), (46, 68), (86, 78)]
    for fx, fy in blossoms:
        for p in range(5):
            pa = p / 5.0 * math.pi * 2
            px = (fx + math.cos(pa) * 2.7) * ss
            py = (fy + math.sin(pa) * 2.7) * ss
            pr = 1.7 * ss
            draw.ellipse([px - pr, py - pr, px + pr, py + pr], fill=(250, 238, 194, 240))
        cr = 1.35 * ss
        draw.ellipse([fx * ss - cr, fy * ss - cr, fx * ss + cr, fy * ss + cr], fill=(228, 168, 70, 255))

    # Downsample cleanly, add subtle gouache grain & soft warm #2C1E16 outline
    lo = img.resize((w, h), resample=Image.Resampling.LANCZOS)
    arr = np.asarray(lo, dtype=np.float32)
    paint = fbm_noise(h, w, (22, 10), seed=627)
    mask = arr[:, :, 3] > 20
    for c in range(3):
        arr[:, :, c] = np.where(mask, np.clip(arr[:, :, c] + (paint - 0.5) * 18.0, 0, 255), arr[:, :, c])
    painted = Image.fromarray(arr.astype(np.uint8), mode="RGBA")

    outlined = apply_outline(painted, thickness=1.80, color=OUTLINE_COLOR, strength=0.88)
    out_path = OUT_DIR / "tree_canopy_v1.png"
    outlined.save(out_path)
    return out_path


# ---------------------------------------------------------------------------
# 6. brick_explosive_v1.png (224x87) — charred iron-wood + glowing fire cracks
# ---------------------------------------------------------------------------

def build_brick_explosive_v1() -> Path:
    w, h = 224, 87
    ss = 3
    sw, sh = w * ss, h * ss
    rng = np.random.default_rng(707)

    img = Image.new("RGBA", (sw, sh), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)

    pad = 8 * ss
    x0, y0, x1, y1 = pad, pad, sw - pad, sh - pad
    r = 10 * ss

    # Main charred iron-wood body
    draw.rounded_rectangle([x0, y0, x1, y1], radius=r, fill=(68, 42, 34, 255))

    # Plank seams & warm-dark gouache bevel shading
    mid_y = (y0 + y1) // 2
    draw.rounded_rectangle([x0 + 3 * ss, y0 + 3 * ss, x1 - 3 * ss, mid_y - 2 * ss], radius=4 * ss, fill=(84, 52, 40, 255))
    draw.rounded_rectangle([x0 + 3 * ss, mid_y + 2 * ss, x1 - 3 * ss, y1 - 3 * ss], radius=4 * ss, fill=(62, 38, 30, 255))
    # Subtle top highlight bevel
    draw.rounded_rectangle([x0 + 5 * ss, y0 + 4 * ss, x1 - 5 * ss, y0 + 13 * ss], radius=3 * ss, fill=(116, 74, 54, 150))

    # Dark woodgrain lines
    for y_g in (y0 + 16 * ss, y0 + 28 * ss, mid_y + 15 * ss, mid_y + 26 * ss):
        pts = [(x0 + 12 * ss, y_g), (sw * 0.35, y_g + rng.uniform(-2, 2) * ss),
               (sw * 0.65, y_g + rng.uniform(-2, 2) * ss), (x1 - 12 * ss, y_g)]
        draw.line(pts, fill=(44, 26, 20, 145), width=max(1, int(1.6 * ss)))

    # Riveted dark-iron corner bands (left & right)
    for bx0, bx1 in ((x0, x0 + 24 * ss), (x1 - 24 * ss, x1)):
        draw.rounded_rectangle([bx0, y0, bx1, y1], radius=6 * ss, fill=(56, 54, 58, 255))
        draw.rounded_rectangle([bx0 + 3 * ss, y0 + 2 * ss, bx1 - 3 * ss, y0 + 8 * ss], radius=2 * ss, fill=(102, 98, 102, 200))
        # Iron rivets
        for ry_pos in (y0 + 18 * ss, mid_y, y1 - 15 * ss):
            rx_pos = (bx0 + bx1) * 0.5
            rr = 3.8 * ss
            draw.ellipse([rx_pos - rr, ry_pos - rr, rx_pos + rr, ry_pos + rr], fill=(34, 30, 34, 255))
            draw.ellipse([rx_pos - rr * 0.72, ry_pos - rr * 0.72, rx_pos + rr * 0.5, ry_pos + rr * 0.5], fill=(128, 124, 126, 240))

    # Jagged molten fire fissures radiating organically from the fiery core
    cx, cy = sw * 0.5, sh * 0.5
    crack_paths = [
        [(cx, cy), (cx - 14 * ss, cy - 6 * ss), (cx - 32 * ss, cy - 4 * ss), (cx - 48 * ss, cy - 16 * ss), (cx - 64 * ss, cy - 14 * ss), (cx - 76 * ss, cy - 22 * ss)],
        [(cx - 32 * ss, cy - 4 * ss), (cx - 44 * ss, cy + 4 * ss), (cx - 56 * ss, cy + 2 * ss)],
        [(cx, cy), (cx + 16 * ss, cy - 5 * ss), (cx + 34 * ss, cy - 14 * ss), (cx + 50 * ss, cy - 10 * ss), (cx + 68 * ss, cy - 20 * ss), (cx + 78 * ss, cy - 16 * ss)],
        [(cx + 34 * ss, cy - 14 * ss), (cx + 42 * ss, cy - 24 * ss)],
        [(cx, cy), (cx - 18 * ss, cy + 8 * ss), (cx - 38 * ss, cy + 16 * ss), (cx - 56 * ss, cy + 12 * ss), (cx - 72 * ss, cy + 22 * ss)],
        [(cx, cy), (cx + 18 * ss, cy + 9 * ss), (cx + 36 * ss, cy + 18 * ss), (cx + 56 * ss, cy + 12 * ss), (cx + 74 * ss, cy + 21 * ss)],
        [(cx, cy), (cx - 6 * ss, cy - 14 * ss), (cx - 14 * ss, cy - 22 * ss), (cx - 9 * ss, cy - 30 * ss)],
        [(cx, cy), (cx + 8 * ss, cy + 13 * ss), (cx + 14 * ss, cy + 22 * ss), (cx + 22 * ss, cy + 29 * ss)],
    ]

    glow = Image.new("RGBA", (sw, sh), (0, 0, 0, 0))
    gdraw = ImageDraw.Draw(glow)
    for path in crack_paths:
        draw_tapered_stroke(gdraw, path, 9.0 * ss, 2.4 * ss, (238, 60, 18, 195))
    gdraw.ellipse([cx - 30 * ss, cy - 26 * ss, cx + 30 * ss, cy + 26 * ss], fill=(255, 84, 22, 220))
    glow = glow.filter(ImageFilter.GaussianBlur(radius=4.8 * ss))

    # Crisp molten crack cores
    cracks = Image.new("RGBA", (sw, sh), (0, 0, 0, 0))
    cdraw = ImageDraw.Draw(cracks)
    for path in crack_paths:
        draw_tapered_stroke(cdraw, path, 4.8 * ss, 1.1 * ss, (255, 112, 24, 255))
        draw_tapered_stroke(cdraw, path, 2.1 * ss, 0.55 * ss, (255, 234, 128, 255))

    # Glowing irregular volcanic diamond core (less bullseye, more explosive rune)
    core_outer = organic_blob_poly(cx, cy, 17 * ss, 16 * ss, rng, n_pts=12, wobble=0.16, lobes=4)
    core_mid = organic_blob_poly(cx, cy, 12 * ss, 11.5 * ss, rng, n_pts=10, wobble=0.14, lobes=4)
    core_hot = organic_blob_poly(cx - 1 * ss, cy - 1 * ss, 7 * ss, 6.5 * ss, rng, n_pts=8, wobble=0.12, lobes=3)
    cdraw.polygon(core_outer, fill=(198, 42, 18, 255))
    cdraw.polygon(core_mid, fill=(255, 142, 28, 255))
    cdraw.polygon(core_hot, fill=(255, 248, 182, 255))

    # Composite with gouache grain & soot vignette inside brick mask
    base_arr = np.asarray(img, dtype=np.float32)
    mask = base_arr[:, :, 3] > 20
    glow_arr = np.asarray(glow, dtype=np.float32)
    glow_arr[:, :, 3] = np.where(mask, glow_arr[:, :, 3], 0.0)
    comp = blend_over(base_arr, glow_arr)
    comp = blend_over(comp, np.asarray(cracks, dtype=np.float32))

    noise = fbm_noise(sh, sw, (36, 16, 8), seed=708)
    for c in range(3):
        comp[:, :, c] = np.where(mask, np.clip(comp[:, :, c] + (noise - 0.5) * 18.0, 0, 255), comp[:, :, c])

    lo = Image.fromarray(np.clip(comp, 0, 255).astype(np.uint8), mode="RGBA").resize(
        (w, h), resample=Image.Resampling.LANCZOS
    )
    outlined = apply_outline(lo, thickness=2.1, color=OUTLINE_COLOR, strength=0.95)
    out_path = OUT_DIR / "brick_explosive_v1.png"
    outlined.save(out_path)
    return out_path


# ---------------------------------------------------------------------------
# 7. brick_treasure_v1.png (224x87) — forest chest-brick with gold & gem lock
# ---------------------------------------------------------------------------

def build_brick_treasure_v1() -> Path:
    w, h = 224, 87
    ss = 3
    sw, sh = w * ss, h * ss
    rng = np.random.default_rng(808)

    img = Image.new("RGBA", (sw, sh), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)

    pad = 8 * ss
    x0, y0, x1, y1 = pad, pad, sw - pad, sh - pad
    r = 10 * ss

    # Rich warm mahogany/oak treasure chest body
    draw.rounded_rectangle([x0, y0, x1, y1], radius=r, fill=(138, 72, 34, 255))
    mid_y = int(y0 + (y1 - y0) * 0.44)
    # Upper curved lid highlight
    draw.rounded_rectangle([x0 + 3 * ss, y0 + 3 * ss, x1 - 3 * ss, mid_y - 1 * ss], radius=5 * ss, fill=(166, 92, 42, 255))
    draw.rounded_rectangle([x0 + 5 * ss, y0 + 5 * ss, x1 - 5 * ss, y0 + 16 * ss], radius=4 * ss, fill=(208, 134, 68, 185))
    # Lower chest front (deeper warm wood)
    draw.rounded_rectangle([x0 + 3 * ss, mid_y + 2 * ss, x1 - 3 * ss, y1 - 3 * ss], radius=5 * ss, fill=(116, 58, 28, 255))

    # Woodgrain lines
    for y_g in (y0 + 21 * ss, mid_y + 13 * ss, mid_y + 24 * ss, mid_y + 34 * ss):
        pts = [(x0 + 14 * ss, y_g), (sw * 0.36, y_g + rng.uniform(-1.5, 1.5) * ss),
               (sw * 0.66, y_g + rng.uniform(-1.5, 1.5) * ss), (x1 - 14 * ss, y_g)]
        draw.line(pts, fill=(78, 38, 18, 120), width=max(1, int(1.4 * ss)))

    # Brushed gold trim border
    draw.rounded_rectangle([x0, y0, x1, y1], radius=r, outline=(228, 178, 62, 255), width=int(5.5 * ss))
    draw.rounded_rectangle([x0 + 3 * ss, y0 + 3 * ss, x1 - 3 * ss, y1 - 3 * ss], radius=max(2, r - 2 * ss),
                           outline=(252, 224, 122, 165), width=int(1.8 * ss))

    # Vertical gold reinforcing straps
    for sx_c in (x0 + 34 * ss, x1 - 34 * ss):
        bx0, bx1 = sx_c - 10 * ss, sx_c + 10 * ss
        draw.rectangle([bx0, y0 + 2 * ss, bx1, y1 - 2 * ss], fill=(208, 152, 46, 255))
        draw.rectangle([bx0 + 2 * ss, y0 + 4 * ss, bx0 + 7 * ss, y1 - 4 * ss], fill=(248, 214, 102, 220))
        draw.rectangle([bx1 - 4 * ss, y0 + 4 * ss, bx1 - 1 * ss, y1 - 4 * ss], fill=(142, 92, 24, 210))
        for ry_pos in (y0 + 13 * ss, mid_y - 6 * ss, mid_y + 12 * ss, y1 - 13 * ss):
            rr = 3.2 * ss
            draw.ellipse([sx_c - rr, ry_pos - rr, sx_c + rr, ry_pos + rr], fill=(132, 84, 22, 255))
            draw.ellipse([sx_c - rr * 0.68, ry_pos - rr * 0.68, sx_c + rr * 0.48, ry_pos + rr * 0.48], fill=(255, 236, 148, 255))

    # Horizontal gold lid seam clasp band
    draw.rectangle([x0 + 3 * ss, mid_y - 2 * ss, x1 - 3 * ss, mid_y + 3 * ss], fill=(162, 108, 28, 255))
    draw.rectangle([x0 + 3 * ss, mid_y - 2 * ss, x1 - 3 * ss, mid_y], fill=(246, 210, 104, 220))

    # Ornate central golden lockplate + glowing emerald/teal jewel
    cx, cy = sw * 0.5, mid_y + 2 * ss
    plate = [
        (cx - 22 * ss, cy - 16 * ss),
        (cx + 22 * ss, cy - 16 * ss),
        (cx + 26 * ss, cy + 4 * ss),
        (cx + 14 * ss, cy + 20 * ss),
        (cx - 14 * ss, cy + 20 * ss),
        (cx - 26 * ss, cy + 4 * ss),
    ]
    draw.polygon(plate, fill=(178, 122, 28, 255))
    inner_plate = [
        (cx - 19 * ss, cy - 13 * ss),
        (cx + 19 * ss, cy - 13 * ss),
        (cx + 22 * ss, cy + 3 * ss),
        (cx + 11 * ss, cy + 16 * ss),
        (cx - 11 * ss, cy + 16 * ss),
        (cx - 22 * ss, cy + 3 * ss),
    ]
    draw.polygon(inner_plate, fill=(244, 198, 78, 255))

    # Faceted glowing emerald gem in center
    gem = [
        (cx, cy - 11 * ss),
        (cx + 10 * ss, cy - 1 * ss),
        (cx, cy + 12 * ss),
        (cx - 10 * ss, cy - 1 * ss),
    ]
    draw.polygon(gem, fill=(24, 136, 98, 255))
    gem_hi = [(cx, cy - 11 * ss), (cx + 10 * ss, cy - 1 * ss), (cx, cy + 1 * ss), (cx - 10 * ss, cy - 1 * ss)]
    draw.polygon(gem_hi, fill=(78, 218, 158, 255))
    gem_core = [(cx - 3 * ss, cy - 6 * ss), (cx + 2 * ss, cy - 4 * ss), (cx - 1 * ss, cy + 1 * ss), (cx - 6 * ss, cy - 1 * ss)]
    draw.polygon(gem_core, fill=(204, 255, 228, 245))

    # Subtle warm sparkles on gold top edge
    for sx, sy, sr in ((x0 + 68 * ss, y0 + 8 * ss, 6 * ss), (x1 - 74 * ss, y0 + 9 * ss, 5 * ss)):
        star = [
            (sx, sy - sr), (sx + sr * 0.28, sy - sr * 0.28),
            (sx + sr, sy), (sx + sr * 0.28, sy + sr * 0.28),
            (sx, sy + sr), (sx - sr * 0.28, sy + sr * 0.28),
            (sx - sr, sy), (sx - sr * 0.28, sy - sr * 0.28),
        ]
        draw.polygon(star, fill=(255, 248, 198, 235))

    arr = np.asarray(img, dtype=np.float32)
    mask = arr[:, :, 3] > 20
    noise = fbm_noise(sh, sw, (36, 16, 8), seed=809)
    for c in range(3):
        arr[:, :, c] = np.where(mask, np.clip(arr[:, :, c] + (noise - 0.5) * 14.0, 0, 255), arr[:, :, c])

    lo = Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), mode="RGBA").resize(
        (w, h), resample=Image.Resampling.LANCZOS
    )
    outlined = apply_outline(lo, thickness=2.1, color=OUTLINE_COLOR, strength=0.95)
    out_path = OUT_DIR / "brick_treasure_v1.png"
    outlined.save(out_path)
    return out_path


# ---------------------------------------------------------------------------
# 8. enemy_ranged_v1.png (120x124) — hooded forest scout/archer with bow
# ---------------------------------------------------------------------------

def build_enemy_ranged_v1() -> Path:
    w, h = 120, 124
    ss = 3
    sw, sh = w * ss, h * ss
    img = Image.new("RGBA", (sw, sh), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)

    # 1. Quiver peeking over left shoulder + feathered arrows
    quiver_pts = [(32 * ss, 36 * ss), (44 * ss, 30 * ss), (52 * ss, 62 * ss), (38 * ss, 66 * ss)]
    draw.polygon(quiver_pts, fill=(108, 66, 36, 255))
    draw.line([(34 * ss, 38 * ss), (44 * ss, 33 * ss)], fill=(178, 126, 72, 220), width=int(2.2 * ss))
    for fx, fy, ang in ((34, 29, -1.9), (38, 26, -1.75), (42, 28, -1.6)):
        x0, y0 = fx * ss, fy * ss
        x1, y1 = x0 + math.cos(ang) * 13 * ss, y0 + math.sin(ang) * 13 * ss
        draw.line([(x0, y0), (x1, y1)], fill=(158, 114, 68, 255), width=int(2.0 * ss))
        # Cream-coral fletching feathers
        draw_leaf(draw, x1, y1, ang + 0.4, 8 * ss, 4 * ss, (238, 220, 178, 255), pointed=True)
        draw_leaf(draw, x1, y1, ang - 0.4, 8 * ss, 4 * ss, (206, 92, 68, 255), pointed=True)

    # 2. Cute sturdy forest boots
    draw.ellipse([42 * ss, 98 * ss, 58 * ss, 112 * ss], fill=(82, 50, 28, 255))
    draw.ellipse([62 * ss, 98 * ss, 78 * ss, 112 * ss], fill=(74, 44, 24, 255))
    draw.ellipse([45 * ss, 100 * ss, 55 * ss, 106 * ss], fill=(132, 88, 50, 185))

    # 3. Flowing deep emerald cloak / tunic body
    cloak = [
        (36 * ss, 58 * ss),
        (58 * ss, 52 * ss),
        (82 * ss, 58 * ss),
        (88 * ss, 96 * ss),
        (72 * ss, 104 * ss),
        (58 * ss, 98 * ss),
        (44 * ss, 105 * ss),
        (29 * ss, 94 * ss),
    ]
    draw.polygon(cloak, fill=(38, 86, 52, 255))
    # Sunlit left-upper cloak fold
    cloak_hi = [
        (36 * ss, 58 * ss), (52 * ss, 54 * ss), (48 * ss, 94 * ss), (33 * ss, 92 * ss),
    ]
    draw.polygon(cloak_hi, fill=(68, 128, 68, 220))
    # Deep shadow right fold
    cloak_sh = [
        (64 * ss, 56 * ss), (82 * ss, 58 * ss), (87 * ss, 94 * ss), (68 * ss, 100 * ss),
    ]
    draw.polygon(cloak_sh, fill=(24, 58, 36, 200))

    # Leather belt & brass buckle
    draw.rectangle([38 * ss, 78 * ss, 80 * ss, 86 * ss], fill=(104, 62, 32, 255))
    draw.rounded_rectangle([54 * ss, 76 * ss, 66 * ss, 88 * ss], radius=2 * ss, fill=(214, 168, 66, 255))
    draw.rounded_rectangle([57 * ss, 79 * ss, 63 * ss, 85 * ss], radius=1 * ss, fill=(84, 50, 26, 255))

    # 4. Pointed forest scout hood (rich layered emerald gouache)
    hood = sample_cubic_bezier((26 * ss, 62 * ss), (28 * ss, 30 * ss), (46 * ss, 14 * ss), (62 * ss, 10 * ss), 16)
    hood += sample_cubic_bezier((62 * ss, 10 * ss), (56 * ss, 18 * ss), (76 * ss, 20 * ss), (86 * ss, 36 * ss), 14)[1:]
    hood += sample_cubic_bezier((86 * ss, 36 * ss), (94 * ss, 48 * ss), (90 * ss, 60 * ss), (84 * ss, 64 * ss), 10)[1:]
    hood += [(58 * ss, 68 * ss), (26 * ss, 62 * ss)]
    draw.polygon(hood, fill=(44, 98, 56, 255))

    # Sunlit hood crown highlight
    hood_hi = [
        (32 * ss, 54 * ss), (36 * ss, 34 * ss), (52 * ss, 18 * ss), (62 * ss, 16 * ss), (48 * ss, 38 * ss),
    ]
    draw.polygon(hood_hi, fill=(88, 146, 74, 215))

    # Leaf feather accent pinned to hood
    draw_leaf(draw, 39 * ss, 30 * ss, -2.2, 18 * ss, 8 * ss, (186, 118, 52, 255), (242, 188, 92, 225), pointed=True)

    # 5. Shadowed face opening + glowing warm amber eyes
    draw.ellipse([42 * ss, 36 * ss, 79 * ss, 66 * ss], fill=(24, 18, 16, 255))
    # Subtle deep brow shadow rim
    draw.arc([38 * ss, 32 * ss, 82 * ss, 64 * ss], start=190, end=350, fill=(104, 152, 78, 195), width=int(2.2 * ss))

    # Expressive glowing amber eyes
    for ex in (52 * ss, 69 * ss):
        ey = 51 * ss
        draw.ellipse([ex - 6.5 * ss, ey - 5.0 * ss, ex + 6.5 * ss, ey + 5.0 * ss], fill=(238, 128, 28, 255))
        draw.ellipse([ex - 4.2 * ss, ey - 3.6 * ss, ex + 4.2 * ss, ey + 3.6 * ss], fill=(255, 206, 68, 255))
        draw.ellipse([ex - 2.0 * ss, ey - 2.2 * ss, ex + 1.2 * ss, ey + 1.0 * ss], fill=(255, 250, 212, 255))

    # 6. Scarf / shoulder mantle
    mantle = [(32 * ss, 58 * ss), (60 * ss, 66 * ss), (86 * ss, 58 * ss), (88 * ss, 68 * ss), (60 * ss, 76 * ss), (30 * ss, 68 * ss)]
    draw.polygon(mantle, fill=(56, 114, 62, 255))
    draw.line([(33 * ss, 60 * ss), (60 * ss, 67 * ss), (84 * ss, 60 * ss)], fill=(128, 174, 88, 190), width=int(2.0 * ss))

    # 7. Curved wooden recurve bow on right side + taut string + nocked arrow
    bow_pts = sample_cubic_bezier((86 * ss, 28 * ss), (104 * ss, 46 * ss), (104 * ss, 76 * ss), (86 * ss, 94 * ss), 24)
    draw_tapered_stroke(draw, bow_pts, 4.2 * ss, 4.2 * ss, (118, 72, 36, 255))
    bow_hi = [(x - 1.2 * ss, y - 0.8 * ss) for x, y in bow_pts[3:-3]]
    draw_tapered_stroke(draw, bow_hi, 1.8 * ss, 1.8 * ss, (186, 128, 68, 210))

    # Taut bowstring
    draw.line([(86 * ss, 29 * ss), (82 * ss, 61 * ss), (86 * ss, 93 * ss)], fill=(236, 224, 192, 235), width=max(1, int(1.5 * ss)))
    # Nocked arrow pointing slightly outward-right
    draw.line([(78 * ss, 61 * ss), (108 * ss, 61 * ss)], fill=(168, 122, 70, 255), width=int(2.4 * ss))
    arrow_head = [(113 * ss, 61 * ss), (105 * ss, 56 * ss), (105 * ss, 66 * ss)]
    draw.polygon(arrow_head, fill=(198, 206, 214, 255))

    # Little leather-gloved bow hand gripping bow
    draw.ellipse([93 * ss, 56 * ss, 103 * ss, 66 * ss], fill=(116, 72, 38, 255))

    arr = np.asarray(img, dtype=np.float32)
    mask = arr[:, :, 3] > 20
    noise = fbm_noise(sh, sw, (28, 12), seed=909)
    for c in range(3):
        arr[:, :, c] = np.where(mask, np.clip(arr[:, :, c] + (noise - 0.5) * 16.0, 0, 255), arr[:, :, c])

    lo = Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), mode="RGBA").resize(
        (w, h), resample=Image.Resampling.LANCZOS
    )
    outlined = apply_outline(lo, thickness=2.0, color=OUTLINE_COLOR, strength=0.94)
    out_path = OUT_DIR / "enemy_ranged_v1.png"
    outlined.save(out_path)
    return out_path


# ---------------------------------------------------------------------------
# 9. ball_v4.png (64x64) — faceted runic-crystal orb (modulate-friendly!)
# ---------------------------------------------------------------------------

def build_ball_v4() -> Path:
    w, h = 64, 64
    ss = 4
    sw, sh = w * ss, h * ss
    img = Image.new("RGBA", (sw, sh), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)

    cx, cy = sw * 0.5, sh * 0.5
    rad = 26.5 * ss

    # Neutral bright alabaster-pearl base (takes dynamic bounce modulate cleanly!)
    draw.ellipse([cx - rad, cy - rad, cx + rad, cy + rad], fill=(230, 232, 238, 255))

    # Faceted crystal gem polygons around the sphere
    n_facets = 8
    outer_ring = []
    inner_ring = []
    for i in range(n_facets):
        ang = (i / n_facets) * math.pi * 2.0 - math.pi * 0.5
        outer_ring.append((cx + math.cos(ang) * rad * 0.94, cy + math.sin(ang) * rad * 0.94))
        inner_ring.append((cx + math.cos(ang + math.pi / n_facets) * rad * 0.50,
                           cy + math.sin(ang + math.pi / n_facets) * rad * 0.50))

    facet_vals = [248, 224, 198, 178, 168, 188, 218, 242]
    for i in range(n_facets):
        ni = (i + 1) % n_facets
        v = facet_vals[i]
        # Outer rim facet
        poly1 = [outer_ring[i], outer_ring[ni], inner_ring[i]]
        draw.polygon(poly1, fill=(v, v, min(255, v + 5), 255))
        # Inner slope facet
        v2 = min(255, v + 12)
        poly2 = [inner_ring[i], outer_ring[ni], inner_ring[ni]]
        draw.polygon(poly2, fill=(v2, v2, min(255, v2 + 4), 255))

    # Inner radiant crystal core polygon
    draw.polygon(inner_ring, fill=(252, 252, 255, 255))

    # Crisp subtle facet ridge lines for crystalline feel
    for i in range(n_facets):
        ni = (i + 1) % n_facets
        draw.line([inner_ring[i], inner_ring[ni]], fill=(186, 192, 208, 145), width=max(1, int(0.9 * ss)))
        draw.line([outer_ring[i], inner_ring[i]], fill=(176, 182, 198, 120), width=max(1, int(0.8 * ss)))

    # Overlay specular glints & delicate rune ring using proper alpha-over compositing
    overlay = Image.new("RGBA", (sw, sh), (0, 0, 0, 0))
    odraw = ImageDraw.Draw(overlay)
    odraw.ellipse(
        [cx - rad * 0.66, cy - rad * 0.66, cx + rad * 0.66, cy + rad * 0.66],
        outline=(255, 255, 255, 130),
        width=max(1, int(1.1 * ss)),
    )
    odraw.ellipse([cx - 10 * ss, cy - 10 * ss, cx + 10 * ss, cy + 10 * ss], fill=(255, 255, 255, 215))
    odraw.ellipse([cx - 14 * ss, cy - 16 * ss, cx - 2 * ss, cy - 6 * ss], fill=(255, 255, 255, 255))
    odraw.ellipse([cx + 7 * ss, cy + 8 * ss, cx + 13 * ss, cy + 13 * ss], fill=(255, 255, 255, 195))

    comp = blend_over(np.asarray(img, dtype=np.float32), np.asarray(overlay, dtype=np.float32))
    lo = Image.fromarray(np.clip(comp, 0, 255).astype(np.uint8), mode="RGBA").resize(
        (w, h), resample=Image.Resampling.LANCZOS
    )
    outlined = apply_outline(lo, thickness=2.0, color=OUTLINE_COLOR, strength=0.95)
    out_path = OUT_DIR / "ball_v4.png"
    outlined.save(out_path)
    return out_path


# ---------------------------------------------------------------------------
# 10. Update manifest.json
# ---------------------------------------------------------------------------

def update_manifest() -> None:
    manifest_path = OUT_DIR / "manifest.json"
    data = json.loads(manifest_path.read_text(encoding="utf-8"))

    demote_ids = {
        "V5-BG-FLOOR-V1",
        "V5-BG-FLOOR-V2",
        "V5-BG-FLOOR-V3",
        "V5-ROOM-FRAME-V1",
        "V5-ROOM-FRAME-V2",
        "V5-ROOM-FRAME-V3",
        "V5-BALL-V2",
        "V5-BALL-V3",
    }
    for entry in data:
        if entry.get("id") in demote_ids:
            entry["is_latest"] = False

    replace_ids = {
        "V5-BG-FLOOR-V4",
        "V5-ROOM-FRAME-V4",
        "V5-BALL-V4",
        "V5-BRICK-EXPLOSIVE-V1",
        "V5-BRICK-TREASURE-V1",
        "V5-ENEMY-RANGED-V1",
        "V5-TREE-SHADOW-V1",
        "V5-TREE-TRUNK-V1",
        "V5-TREE-CANOPY-V1",
    }
    data = [e for e in data if e.get("id") not in replace_ids]

    new_entries = [
        {
            "id": "V5-BG-FLOOR-V4",
            "style_id": "v5_paper",
            "style_name": "W5: Książkowa Wycinanka / Gwasz",
            "role": "bg_floor",
            "role_label": "Tło areny",
            "name": "Leśna Polana Gwaszowa (V4)",
            "version": 4,
            "is_latest": True,
            "pixel_art": False,
            "game_w": 788,
            "game_h": 612,
            "diffuse": "v5_paper/bg_floor_v4.png",
            "notes": "V4: Ciepłe światło słoneczne w centrum polany, głębsza mchowo-szmaragdowa winieta przy krawędziach pod ramą oraz subtelne akcenty koniczyny i kamyków.",
        },
        {
            "id": "V5-ROOM-FRAME-V4",
            "style_id": "v5_paper",
            "style_name": "W5: Książkowa Wycinanka / Gwasz",
            "role": "room_frame",
            "role_label": "Rama pokoju",
            "name": "Rama Leśnego Pokoju (V4)",
            "version": 4,
            "is_latest": True,
            "pixel_art": False,
            "game_w": 860,
            "game_h": 720,
            "diffuse": "v5_paper/room_frame_v4.png",
            "notes": "V4: Organiczne, nieregularne kępy mchu (bez rzędów kuleczek), omszałe kamyki narożne, kręte pnącza z listkami i wąsami oraz asymetryczne gałązki + głęboki cień 3D.",
        },
        {
            "id": "V5-BALL-V4",
            "style_id": "v5_paper",
            "style_name": "W5: Książkowa Wycinanka / Gwasz",
            "role": "ball",
            "role_label": "Kulka",
            "name": "Runiczna Kula Kryształowa (V4)",
            "version": 4,
            "is_latest": True,
            "pixel_art": False,
            "game_w": 26,
            "game_h": 26,
            "diffuse": "v5_paper/ball_v4.png",
            "notes": "V4: Lśniąca fasetowana kula runiczno-kryształowa w neutralnej perłowej tonacji pod dynamiczne kolory odbić z konturem #2C1E16.",
        },
        {
            "id": "V5-BRICK-EXPLOSIVE-V1",
            "style_id": "v5_paper",
            "style_name": "W5: Książkowa Wycinanka / Gwasz",
            "role": "brick_explosive",
            "role_label": "Klocek wybuchowy",
            "name": "Klocek Żelazno-Ognisty (V1)",
            "version": 1,
            "is_latest": True,
            "pixel_art": False,
            "game_w": 108,
            "game_h": 42,
            "diffuse": "v5_paper/brick_explosive_v1.png",
            "notes": "V1: Ciemny żelazno-drewniany klocek wybuchowy z rozżarzonymi pomarańczowo-karmazynowymi pęknięciami, świecącym rdzeniem ognia i konturem #2C1E16.",
        },
        {
            "id": "V5-BRICK-TREASURE-V1",
            "style_id": "v5_paper",
            "style_name": "W5: Książkowa Wycinanka / Gwasz",
            "role": "brick_treasure",
            "role_label": "Klocek skarb",
            "name": "Leśna Skrzynia-Klocek (V1)",
            "version": 1,
            "is_latest": True,
            "pixel_art": False,
            "game_w": 108,
            "game_h": 42,
            "diffuse": "v5_paper/brick_treasure_v1.png",
            "notes": "V1: Mahoniowa skrzynia ze złotymi okuciami, błyszczącym szmaragdowym klejnotem-zamkiem pośrodku i ciepłym połyskiem + kontur #2C1E16.",
        },
        {
            "id": "V5-ENEMY-RANGED-V1",
            "style_id": "v5_paper",
            "style_name": "W5: Książkowa Wycinanka / Gwasz",
            "role": "enemy_ranged",
            "role_label": "Wróg dystansowy",
            "name": "Leśny Zwiadowca-Łucznik (V1)",
            "version": 1,
            "is_latest": True,
            "pixel_art": False,
            "game_w": 60,
            "game_h": 62,
            "diffuse": "v5_paper/enemy_ranged_v1.png",
            "notes": "V1: Leśny zwiadowca/łucznik w ciemnozielonym kapturze z bursztynowymi oczami, kołczanem i łukiem w stylu W5 gwasz + kontur #2C1E16.",
        },
        {
            "id": "V5-TREE-SHADOW-V1",
            "style_id": "v5_paper",
            "style_name": "W5: Książkowa Wycinanka / Gwasz",
            "role": "tree_shadow",
            "role_label": "Cień drzewa",
            "name": "Ażurowy Cień Korony (V1)",
            "version": 1,
            "is_latest": True,
            "pixel_art": False,
            "game_w": 206,
            "game_h": 168,
            "diffuse": "v5_paper/tree_shadow_v1.png",
            "notes": "V1 (Pass 2): Szerszy, bardziej naturalny ażurowy cień korony drzewa z nieregularnymi prześwitami światła.",
        },
        {
            "id": "V5-TREE-TRUNK-V1",
            "style_id": "v5_paper",
            "style_name": "W5: Książkowa Wycinanka / Gwasz",
            "role": "tree_trunk",
            "role_label": "Pień drzewa",
            "name": "Pień Dębu 2.5D (V1)",
            "version": 1,
            "is_latest": True,
            "pixel_art": False,
            "game_w": 100,
            "game_h": 116,
            "diffuse": "v5_paper/tree_trunk_v1.png",
            "notes": "V1 (Pass 2): Bogatsza kręta kora, wyraźniejsze omszałe korzenie i organiczne kępki mchu w szczelinach + miękki cień u podstawy.",
        },
        {
            "id": "V5-TREE-CANOPY-V1",
            "style_id": "v5_paper",
            "style_name": "W5: Książkowa Wycinanka / Gwasz",
            "role": "tree_canopy",
            "role_label": "Korona drzewa",
            "name": "Korona Dębu 2.5D (V1)",
            "version": 1,
            "is_latest": True,
            "pixel_art": False,
            "game_w": 188,
            "game_h": 172,
            "diffuse": "v5_paper/tree_canopy_v1.png",
            "notes": "V1 (Pass 2): Postrzępiona organiczna korona z liści dębu, złocisto-słoneczny rim-light w lewym górnym rogu, głęboki szmaragdowy cień i jagody/kwiatki.",
        },
    ]

    data.extend(new_entries)
    manifest_path.write_text(json.dumps(data, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")


def main() -> None:
    paths = [
        build_bg_floor_v4(),
        build_room_frame_v4(),
        build_tree_shadow_v1(),
        build_tree_trunk_v1(),
        build_tree_canopy_v1(),
        build_brick_explosive_v1(),
        build_brick_treasure_v1(),
        build_enemy_ranged_v1(),
        build_ball_v4(),
    ]
    update_manifest()
    for p in paths:
        im = Image.open(p)
        print(f"Generated {p.relative_to(ROOT)}  {im.size} {im.mode}")
    print("Updated manifest.json")


if __name__ == "__main__":
    main()
