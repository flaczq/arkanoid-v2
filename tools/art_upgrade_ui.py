"""Generate painterly W5-style inventory panel background: assets/ui/inventory_bg.png (420x720).

Design references:
- tools/dashboard/refs/ref3_cozy.jpg (warm wood, moss/vines, cozy amber lantern glow)
- tools/dashboard/refs/ref5_ori_sunset.jpg (soft warm golden-peach painterly glow)
- assets/prototypes/v5_paper/room_frame_v2.png (W5 carved warm wood + sepia ink outlines + olive moss)

Run with:
    uv run --with pillow --with numpy python tools/art_upgrade_ui.py
"""

from pathlib import Path
import math
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parent.parent
OUT_PATH = ROOT / "assets" / "ui" / "inventory_bg.png"

# Render at 2x and downsample with LANCZOS for crisp painterly anti-aliasing.
SCALE = 2
W, H = 420 * SCALE, 720 * SCALE

# Palette harmonized with room_frame_v2.png (W5 gouache) & ref3_cozy.jpg
INK = (45, 29, 18)              # warm sepia-espresso outline
WOOD_DARK = (72, 43, 24)        # deep groove / shadow wood
WOOD_MID = (132, 86, 48)        # primary warm honey-chestnut plank
WOOD_WARM = (162, 108, 59)      # sunlit plank tone
WOOD_HI = (196, 146, 88)        # bevel highlight
WOOD_END = (104, 65, 36)        # chamfered corner cap base

BRASS_DARK = (92, 66, 30)
BRASS_MID = (176, 136, 66)
BRASS_HI = (232, 198, 120)

MOSS_DARK = (62, 78, 36)
MOSS_MID = (102, 124, 58)
MOSS_HI = (142, 162, 84)

PARCHMENT_BASE = np.array([216.0, 196.0, 162.0], dtype=np.float32)   # #D8C4A2 warm linen-parchment
PARCHMENT_DARK = np.array([172.0, 146.0, 112.0], dtype=np.float32)   # #AC9270 shaded edge
PARCHMENT_LIGHT = np.array([232.0, 215.0, 184.0], dtype=np.float32)  # #E8D7B8 calm center
AMBER_GLOW = np.array([248.0, 194.0, 104.0], dtype=np.float32)       # warm lantern amber
PEACH_GLOW = np.array([236.0, 168.0, 102.0], dtype=np.float32)       # soft sunset warmth

TEAL_DARK = (24, 102, 114)
TEAL_MID = (52, 188, 184)
TEAL_HI = (158, 246, 238)
GOLD_ACCENT = (242, 206, 112)
STITCH_DARK = (118, 88, 58)
STITCH_LIGHT = (238, 222, 192)
LEATHER_WASH = (182, 148, 108)


def smooth_noise(h: int, w: int, grid_h: int, grid_w: int, seed: int) -> np.ndarray:
    """Generate smooth value noise in [0, 1] using bicubic resize."""
    rng = np.random.default_rng(seed)
    small = rng.random((grid_h, grid_w), dtype=np.float32)
    img = Image.fromarray((small * 255).astype(np.uint8), mode="L")
    img = img.resize((w, h), resample=Image.Resampling.BICUBIC)
    return np.asarray(img, dtype=np.float32) / 255.0


def build_parchment_backdrop() -> Image.Image:
    """Warm painted parchment-linen backdrop with subtle texture and upper-right amber lantern glow."""
    yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
    nx = xx / W
    ny = yy / H

    # Multi-scale gouache mottling (gentle, never noisy)
    n_coarse = smooth_noise(H, W, 10, 7, seed=101)
    n_med = smooth_noise(H, W, 28, 18, seed=202)
    n_fine = smooth_noise(H, W, 96, 60, seed=303)
    mottle = 0.55 * n_coarse + 0.30 * n_med + 0.15 * n_fine

    # Subtle woven linen grain (horizontal + vertical soft threads)
    rng = np.random.default_rng(404)
    row_var = rng.normal(0.0, 1.0, (H, 1)).astype(np.float32)
    col_var = rng.normal(0.0, 1.0, (1, W)).astype(np.float32)
    linen = 0.5 * np.sin(yy * (math.pi / 2.2)) * (0.4 + 0.6 * n_med)
    linen += 0.5 * np.sin(xx * (math.pi / 2.6)) * (0.4 + 0.6 * n_med)
    linen += 0.25 * (row_var + col_var)

    # Start from warm parchment base with gentle gouache variation
    rgb = np.empty((H, W, 3), dtype=np.float32)
    for c in range(3):
        rgb[..., c] = PARCHMENT_BASE[c]

    # Calm lighter wash inside the 3 zones so grid & icons stay 100% readable
    def zone_calm_mask(y0: float, y1: float) -> np.ndarray:
        cy = 0.5 * (y0 + y1)
        hy = 0.5 * (y1 - y0)
        dy = np.abs(ny - cy) / max(hy, 1e-4)
        dx = np.abs(nx - 0.5) / 0.44
        d = np.sqrt((dx * 0.85) ** 2 + (dy * 0.80) ** 2)
        return np.clip(1.0 - d ** 2.2, 0.0, 1.0)

    calm = np.maximum.reduce([
        zone_calm_mask(0.020, 0.105) * 0.65,   # top stat tiles (y=0..76)
        zone_calm_mask(0.114, 0.680) * 0.90,   # backpack 6x5 + combo pills (y=82..490)
        zone_calm_mask(0.692, 0.900) * 0.78,   # stash zone (y=498..648)
    ])
    rgb = rgb * (1.0 - 0.48 * calm[..., None]) + PARCHMENT_LIGHT * (0.48 * calm[..., None])

    # Apply subtle gouache mottling and linen tooth (dampened in calm centers)
    tex_strength = 1.0 - 0.40 * calm
    rgb += ((mottle - 0.5) * 22.0 * tex_strength)[..., None]
    rgb += (linen * 3.0 * tex_strength)[..., None]

    # Subtle slightly deeper warm shade in footer zone (y > 652)
    footer_t = np.clip((ny - (652 / 720.0)) / 0.035, 0.0, 1.0)
    rgb = rgb * (1.0 - 0.11 * footer_t[..., None]) + PARCHMENT_DARK * (0.11 * footer_t[..., None])

    # Subtle inner soft darkening near outer wooden frame
    edge_x = np.minimum(nx, 1.0 - nx)
    edge_y = np.minimum(ny, 1.0 - ny)
    edge_d = np.minimum(edge_x * 1.0, edge_y * 1.35)
    edge_vig = np.clip(1.0 - edge_d / 0.20, 0.0, 1.0) ** 1.65
    rgb = rgb * (1.0 - 0.42 * edge_vig[..., None]) + PARCHMENT_DARK * (0.42 * edge_vig[..., None])

    # Cozy amber lantern glow from upper-right corner (referencing ref3_cozy.jpg)
    lx, ly = 0.93, 0.045
    dist = np.sqrt(((nx - lx) * 1.02) ** 2 + ((ny - ly) * 1.55) ** 2)
    glow_wide = np.exp(-(dist ** 1.75) * 3.2)
    glow_core = np.exp(-(dist ** 2.0) * 15.0)
    glow_sunset = np.exp(-(((nx - 0.84) * 0.88) ** 2 + ((ny - 0.17) * 1.25) ** 2) * 3.2)

    # Blend gently so upper-right stat area stays completely legible
    rgb = rgb * (1.0 - 0.19 * glow_sunset[..., None]) + PEACH_GLOW * (0.19 * glow_sunset[..., None])
    rgb = rgb * (1.0 - 0.27 * glow_wide[..., None]) + AMBER_GLOW * (0.27 * glow_wide[..., None])
    rgb += np.array([20.0, 13.0, 2.0], dtype=np.float32) * glow_core[..., None]

    # Subtle bottom-left cool-olive grounding bounce for painterly depth
    bl_dist = np.sqrt(((nx - 0.08) * 1.1) ** 2 + ((ny - 0.92) * 1.5) ** 2)
    bl_shade = np.exp(-(bl_dist ** 2) * 4.5)
    cool_tint = np.array([172.0, 160.0, 134.0], dtype=np.float32)
    rgb = rgb * (1.0 - 0.16 * bl_shade[..., None]) + cool_tint * (0.16 * bl_shade[..., None])

    rgb = np.clip(rgb, 0, 255).astype(np.uint8)
    return Image.fromarray(rgb, mode="RGB").convert("RGBA")


def draw_wood_strip(
    canvas: Image.Image,
    x0: int,
    y0: int,
    x1: int,
    y1: int,
    horizontal: bool = True,
    seed: int = 1,
    bevel_top: bool = True,
    bevel_bottom: bool = True,
    outline: int = 3,
    highlight_right: bool = False,
) -> None:
    """Paint a warm gouache wooden plank strip with organic grain and beveled edges."""
    pw, ph = x1 - x0, y1 - y0
    if pw <= 0 or ph <= 0:
        return
    rng = np.random.default_rng(seed)

    yy, xx = np.mgrid[0:ph, 0:pw].astype(np.float32)
    if horizontal:
        along = xx / max(pw, 1)
        across = yy / max(ph, 1)
        n_grain = smooth_noise(ph, pw, max(4, ph // 5), max(3, pw // 70), seed=seed + 10)
        wave = np.sin(across * math.pi * (4.0 + rng.uniform(0.5, 2.0)) + n_grain * 4.5)
        fine = smooth_noise(ph, pw, max(6, ph // 2), max(4, pw // 36), seed=seed + 20)
    else:
        along = yy / max(ph, 1)
        across = xx / max(pw, 1)
        n_grain = smooth_noise(ph, pw, max(3, ph // 70), max(4, pw // 5), seed=seed + 10)
        wave = np.sin(across * math.pi * (4.0 + rng.uniform(0.5, 2.0)) + n_grain * 4.5)
        fine = smooth_noise(ph, pw, max(4, ph // 36), max(6, pw // 2), seed=seed + 20)

    # Base warm plank tone
    grain_val = 0.5 + 0.30 * wave + 0.20 * (fine - 0.5) * 2.0
    grain_val = np.clip(grain_val, 0.0, 1.0)

    dark = np.array(WOOD_DARK, dtype=np.float32)
    mid = np.array(WOOD_MID, dtype=np.float32)
    warm = np.array(WOOD_WARM, dtype=np.float32)
    hi = np.array(WOOD_HI, dtype=np.float32)

    rgb = np.where(
        grain_val[..., None] < 0.5,
        dark + (mid - dark) * (grain_val[..., None] * 2.0),
        mid + (warm - mid) * ((grain_val[..., None] - 0.5) * 2.0),
    )

    # Soft longitudinal color warmth shift (sunlit from upper-right)
    if horizontal:
        sun = 0.78 + 0.26 * along
    else:
        sun = (1.02 - 0.22 * along) * (1.08 if highlight_right else 0.96)
    rgb *= sun[..., None]

    # Bevel shading along plank edges (richer chiaroscuro for carved gouache wood)
    edge_px = max(3, min(11, (ph if horizontal else pw) // 3))
    d_start = yy if horizontal else xx
    d_end = (ph - 1 - yy) if horizontal else (pw - 1 - xx)

    if bevel_top:
        t = np.clip(1.0 - d_start / edge_px, 0.0, 1.0) ** 1.45
        rgb = rgb * (1.0 - 0.58 * t[..., None]) + hi * (0.58 * t[..., None])
    if bevel_bottom:
        t = np.clip(1.0 - d_end / edge_px, 0.0, 1.0) ** 1.35
        rgb = rgb * (1.0 - 0.66 * t[..., None]) + dark * (0.66 * t[..., None])

    # A couple of subtle hand-painted wood grain groove lines
    strip_img = Image.fromarray(np.clip(rgb, 0, 255).astype(np.uint8), mode="RGB").convert("RGBA")
    sd = ImageDraw.Draw(strip_img)

    # Carved inner molding highlight/shadow ridge along thicker outer frame planks
    thick = ph if horizontal else pw
    if thick >= 22:
        ridge_off = int(thick * 0.24)
        ridge_end = thick - ridge_off - 1
        if horizontal:
            sd.line([(6, ridge_off), (pw - 7, ridge_off)], fill=(*WOOD_HI, 105), width=max(1, SCALE // 2))
            sd.line([(6, ridge_end), (pw - 7, ridge_end)], fill=(*INK, 125), width=max(1, SCALE // 2))
        else:
            sd.line([(ridge_off, 6), (ridge_off, ph - 7)], fill=(*WOOD_HI, 95), width=max(1, SCALE // 2))
            sd.line([(ridge_end, 6), (ridge_end, ph - 7)], fill=(*INK, 125), width=max(1, SCALE // 2))

    groove_count = 3 if (horizontal and ph >= 20) or (not horizontal and pw >= 20) else 2
    for g in range(groove_count):
        frac = 0.24 + g * (0.54 / max(groove_count - 1, 1)) + rng.uniform(-0.05, 0.05)
        pts = []
        steps = 16
        phase = rng.uniform(0, math.tau)
        amp = (ph if horizontal else pw) * 0.055
        if horizontal:
            base_y = frac * ph
            for i in range(steps + 1):
                px = i * pw / steps
                py = base_y + math.sin(i * 0.65 + phase) * amp
                pts.append((px, py))
        else:
            base_x = frac * pw
            for i in range(steps + 1):
                py = i * ph / steps
                px = base_x + math.sin(i * 0.65 + phase) * amp
                pts.append((px, py))
        sd.line(pts, fill=(*WOOD_DARK, 120), width=max(1, SCALE))

    # Subtle organic wood knot (darker warm ring, never pale/pill-like)
    if rng.random() < 0.75 and ((horizontal and pw > 160 * SCALE) or (not horizontal and ph > 180 * SCALE)):
        if horizontal:
            kx = rng.uniform(0.20, 0.80) * pw
            ky = rng.uniform(0.38, 0.64) * ph
            rx, ry = rng.uniform(9, 15) * SCALE, rng.uniform(2.2, 3.2) * SCALE
        else:
            kx = rng.uniform(0.38, 0.64) * pw
            ky = rng.uniform(0.18, 0.82) * ph
            rx, ry = rng.uniform(2.2, 3.2) * SCALE, rng.uniform(9, 15) * SCALE
        knot_layer = Image.new("RGBA", (pw, ph), (0, 0, 0, 0))
        kd = ImageDraw.Draw(knot_layer)
        kd.ellipse((kx - rx, ky - ry, kx + rx, ky + ry), fill=(*WOOD_DARK, 70), outline=(*WOOD_DARK, 125), width=max(1, SCALE))
        kd.ellipse((kx - rx * 0.48, ky - ry * 0.48, kx + rx * 0.48, ky + ry * 0.48), fill=(*INK, 75))
        strip_img.alpha_composite(knot_layer)

    # Crisp sepia ink border around the plank
    if outline > 0:
        sd.rectangle((0, 0, pw - 1, ph - 1), outline=(*INK, 235), width=outline)

    canvas.alpha_composite(strip_img, (x0, y0))


def draw_corner_block(canvas: Image.Image, x0: int, y0: int, size: int, rivet_offset: int | None = None) -> None:
    """Paint a carved wooden corner block with diamond inset, deeper bevels, and brass rivet."""
    blk = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    d = ImageDraw.Draw(blk)

    d.rectangle((0, 0, size - 1, size - 1), fill=(*WOOD_END, 255))
    # Stronger beveled quadrants for tactile carved chiaroscuro
    m = 5 * SCALE
    d.polygon([(0, 0), (size, 0), (size - m, m), (m, m)], fill=(*WOOD_HI, 150))
    d.polygon([(0, 0), (m, m), (m, size - m), (0, size)], fill=(*WOOD_HI, 90))
    d.polygon([(0, size), (m, size - m), (size - m, size - m), (size, size)], fill=(*WOOD_DARK, 175))
    d.polygon([(size, 0), (size, size), (size - m, size - m), (size - m, m)], fill=(*WOOD_DARK, 135))

    # Inner carved square with subtle highlight lip
    pad = 4 * SCALE
    d.rectangle((pad, pad, size - pad - 1, size - pad - 1), fill=(*WOOD_MID, 255), outline=(*INK, 215), width=2)
    d.line([(pad + 1, pad + 1), (size - pad - 2, pad + 1)], fill=(*WOOD_HI, 140), width=1)
    d.line([(pad + 1, pad + 1), (pad + 1, size - pad - 2)], fill=(*WOOD_HI, 95), width=1)
    d.rectangle((0, 0, size - 1, size - 1), outline=(*INK, 250), width=3)

    canvas.alpha_composite(blk, (x0, y0))

    cx = x0 + size // 2 if rivet_offset is None else x0 + rivet_offset
    cy = y0 + size // 2 if rivet_offset is None else y0 + rivet_offset
    draw_brass_rivet(canvas, cx, cy, radius=int(4.2 * SCALE))


def draw_brass_rivet(canvas: Image.Image, cx: int, cy: int, radius: int) -> None:
    """Paint a rounded antiqued brass rivet with warm specular dot and tiny drop shadow."""
    r = radius
    pad = r + 4
    layer = Image.new("RGBA", (pad * 2, pad * 2), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    c = pad

    # Contact shadow
    d.ellipse((c - r, c - r + 2, c + r + 1, c + r + 3), fill=(*INK, 115))
    # Outer dark brass rim
    d.ellipse((c - r, c - r, c + r, c + r), fill=(*BRASS_DARK, 255), outline=(*INK, 235), width=2)
    # Main domed brass body
    ir = max(2, r - 2)
    d.ellipse((c - ir, c - ir, c + ir, c + ir), fill=(*BRASS_MID, 255))
    # Warm specular highlight top-right/top-left
    hr = max(1, int(r * 0.42))
    hx = c - int(r * 0.22)
    hy = c - int(r * 0.26)
    d.ellipse((hx - hr, hy - hr, hx + hr, hy + hr), fill=(*BRASS_HI, 240))
    # Tiny bright pinpoint
    pr = max(1, int(r * 0.16))
    d.ellipse((hx - pr, hy - pr, hx + pr, hy + pr), fill=(255, 244, 210, 230))

    canvas.alpha_composite(layer, (cx - pad, cy - pad))


def draw_inner_recess_shadow(canvas: Image.Image, x0: int, y0: int, x1: int, y1: int, depth: int = 16, alpha: int = 85) -> None:
    """Soft inward contact shadow inside a wooden frame or beneath a shelf."""
    sh = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(sh)
    # Top shadow (strongest)
    for i in range(depth):
        t = (1.0 - i / depth) ** 1.8
        a = int(alpha * t)
        d.line([(x0, y0 + i), (x1, y0 + i)], fill=(*INK, a))
    # Left shadow
    for i in range(int(depth * 0.85)):
        t = (1.0 - i / (depth * 0.85)) ** 1.8
        a = int(alpha * 0.78 * t)
        d.line([(x0 + i, y0), (x0 + i, y1)], fill=(*INK, a))
    # Right shadow (softer because amber glow comes from upper-right)
    for i in range(int(depth * 0.65)):
        t = (1.0 - i / (depth * 0.65)) ** 1.9
        a = int(alpha * 0.50 * t)
        d.line([(x1 - i, y0), (x1 - i, y1)], fill=(*INK, a))
    # Bottom shadow (subtle)
    for i in range(int(depth * 0.55)):
        t = (1.0 - i / (depth * 0.55)) ** 2.0
        a = int(alpha * 0.45 * t)
        d.line([(x0, y1 - i), (x1, y1 - i)], fill=(*INK, a))
    canvas.alpha_composite(sh)


def draw_backpack_stitching(canvas: Image.Image, frame_w: int) -> None:
    """Paint a very subtle leather-linen stitched border framing the 6x5 backpack zone (y=82..490)."""
    layer = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)

    x0 = frame_w + 8 * SCALE
    x1 = W - frame_w - 8 * SCALE
    y0 = 92 * SCALE
    y1 = 480 * SCALE
    r = 8 * SCALE

    # Whisper-soft leather-tinted inset mat so the grid zone feels stitched onto linen
    d.rounded_rectangle((x0 - 2 * SCALE, y0 - 2 * SCALE, x1 + 2 * SCALE, y1 + 2 * SCALE), radius=r + 2 * SCALE, fill=(*LEATHER_WASH, 26))
    d.rounded_rectangle((x0, y0, x1, y1), radius=r, outline=(*STITCH_DARK, 48), width=max(1, SCALE))

    # Subtle stitched dash perimeter
    dash = 6 * SCALE
    gap = 5 * SCALE
    lw = max(1, int(1.1 * SCALE))
    hi_lw = max(1, int(0.8 * SCALE))

    def draw_dashed_h(y: int, sx: int, ex: int) -> None:
        x = sx
        while x < ex:
            nx = min(x + dash, ex)
            d.line([(x, y + SCALE), (nx, y + SCALE)], fill=(*STITCH_LIGHT, 82), width=hi_lw)
            d.line([(x, y), (nx, y)], fill=(*STITCH_DARK, 95), width=lw)
            x += dash + gap

    def draw_dashed_v(x: int, sy: int, ey: int) -> None:
        y = sy
        while y < ey:
            ny = min(y + dash, ey)
            d.line([(x + SCALE, y), (x + SCALE, ny)], fill=(*STITCH_LIGHT, 78), width=hi_lw)
            d.line([(x, y), (x, ny)], fill=(*STITCH_DARK, 95), width=lw)
            y += dash + gap

    pad = 4 * SCALE
    draw_dashed_h(y0 + pad, x0 + r, x1 - r)
    draw_dashed_h(y1 - pad, x0 + r, x1 - r)
    draw_dashed_v(x0 + pad, y0 + r, y1 - r)
    draw_dashed_v(x1 - pad, y0 + r, y1 - r)

    # Tiny hand-sewn corner cross-tacks
    for cx, cy in [
        (x0 + pad + 3 * SCALE, y0 + pad + 3 * SCALE),
        (x1 - pad - 3 * SCALE, y0 + pad + 3 * SCALE),
        (x0 + pad + 3 * SCALE, y1 - pad - 3 * SCALE),
        (x1 - pad - 3 * SCALE, y1 - pad - 3 * SCALE),
    ]:
        t = 3 * SCALE
        d.line([(cx - t, cy - t), (cx + t, cy + t)], fill=(*STITCH_DARK, 110), width=lw)
        d.line([(cx - t, cy + t), (cx + t, cy - t)], fill=(*STITCH_DARK, 110), width=lw)

    # Delicate second inner stitch hint on stash zone floor (y=498..648) for cohesion
    sy0, sy1 = 506 * SCALE, 642 * SCALE
    d.rounded_rectangle((x0, sy0, x1, sy1), radius=r, outline=(*STITCH_DARK, 34), width=max(1, SCALE))

    canvas.alpha_composite(layer)


def draw_shelf_divider(canvas: Image.Image, frame_w: int, y0_px: int, y1_px: int, seed: int) -> None:
    """Paint a carved horizontal wooden shelf at exact 1x pixel bounds [y0_px, y1_px]."""
    x0 = frame_w - 2
    x1 = W - frame_w + 2
    y0 = y0_px * SCALE
    y1 = y1_px * SCALE
    height = y1 - y0
    center_y = (y0 + y1) // 2

    # Deeper soft drop shadow cast downward onto the parchment zone below
    shadow = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    sd = ImageDraw.Draw(shadow)
    sh_h = int(12 * SCALE)
    for i in range(sh_h):
        t = (1.0 - i / sh_h) ** 1.7
        sd.line([(x0, y1 + i), (x1, y1 + i)], fill=(*INK, int(86 * t)))
    # Slight ambient shadow right above the shelf too
    ab_h = int(5 * SCALE)
    for i in range(ab_h):
        t = (1.0 - i / ab_h) ** 1.8
        sd.line([(x0, y0 - 1 - i), (x1, y0 - 1 - i)], fill=(*INK, int(44 * t)))
    canvas.alpha_composite(shadow)

    # Wooden shelf plank
    draw_wood_strip(
        canvas, x0, y0, x1, y1,
        horizontal=True, seed=seed,
        bevel_top=True, bevel_bottom=True,
        outline=2,
    )

    # Small recessed groove / lip line along upper third for carved shelf look
    groove = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    gd = ImageDraw.Draw(groove)
    gy = y0 + max(2, int(height * 0.32))
    gd.line([(x0 + 18 * SCALE, gy), (x1 - 18 * SCALE, gy)], fill=(*WOOD_HI, 115), width=max(1, SCALE))
    canvas.alpha_composite(groove)

    # Small brass rivets pinning the shelf endcaps to the frame
    r_y = center_y
    rivet_r = max(2, int(min(2.6, (y1_px - y0_px) * 0.40) * SCALE))
    draw_brass_rivet(canvas, frame_w + int(9 * SCALE), r_y, radius=rivet_r)
    draw_brass_rivet(canvas, W - frame_w - int(9 * SCALE), r_y, radius=rivet_r)


def draw_leaf(draw: ImageDraw.ImageDraw, cx: float, cy: float, angle_rad: float, length: float, width: float, color_mix: float = 0.0) -> None:
    """Draw a hand-painted almond-shaped leaf with dark sepia outline and central vein."""
    cos_a = math.cos(angle_rad)
    sin_a = math.sin(angle_rad)

    def rot(lx: float, ly: float) -> tuple[float, float]:
        return (cx + lx * cos_a - ly * sin_a, cy + lx * sin_a + ly * cos_a)

    pts = [
        rot(0, 0),
        rot(length * 0.30, -width * 0.55),
        rot(length * 0.72, -width * 0.38),
        rot(length, 0),
        rot(length * 0.72, width * 0.38),
        rot(length * 0.30, width * 0.55),
    ]
    fill = (
        int(MOSS_MID[0] * (1 - color_mix) + MOSS_HI[0] * color_mix),
        int(MOSS_MID[1] * (1 - color_mix) + MOSS_HI[1] * color_mix),
        int(MOSS_MID[2] * (1 - color_mix) + MOSS_HI[2] * color_mix),
        250,
    )
    draw.polygon(pts, fill=fill)
    draw.polygon(pts, outline=(*INK, 215), width=max(1, int(1.3 * SCALE)))
    # Central vein
    draw.line([rot(length * 0.14, 0), rot(length * 0.80, 0)], fill=(*MOSS_DARK, 165), width=max(1, int(0.9 * SCALE)))


def draw_moss_clump(draw: ImageDraw.ImageDraw, cx: float, cy: float, radius: float, seed: int) -> None:
    """Draw a soft painted moss tuft hugging the frame edge."""
    rng = np.random.default_rng(seed)
    n = 7
    for i in range(n):
        ox = rng.uniform(-radius * 0.8, radius * 0.8)
        oy = rng.uniform(-radius * 0.45, radius * 0.45)
        r = radius * rng.uniform(0.35, 0.70)
        mix = rng.random()
        col = (
            int(MOSS_DARK[0] * (1 - mix) + MOSS_MID[0] * mix),
            int(MOSS_DARK[1] * (1 - mix) + MOSS_MID[1] * mix),
            int(MOSS_DARK[2] * (1 - mix) + MOSS_MID[2] * mix),
            245,
        )
        draw.ellipse((cx + ox - r, cy + oy - r * 0.8, cx + ox + r, cy + oy + r * 0.8), fill=col, outline=(*INK, 160), width=1)
    # Tiny bright moss dots
    for _ in range(4):
        ox = rng.uniform(-radius * 0.65, radius * 0.65)
        oy = rng.uniform(-radius * 0.35, radius * 0.25)
        r = radius * rng.uniform(0.16, 0.28)
        draw.ellipse((cx + ox - r, cy + oy - r, cx + ox + r, cy + oy + r), fill=(*MOSS_HI, 220))


def draw_corner_vines(canvas: Image.Image, frame_w: int) -> None:
    """Paint delicate creeping vines & leaves hugging the upper-left and upper-right corners."""
    layer = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)

    # Upper-left corner vine + moss (compact so top stat tiles stay completely unobstructed)
    ul_stem_1 = [
        (frame_w - 2 * SCALE, frame_w + 6 * SCALE),
        (frame_w + 18 * SCALE, frame_w + 13 * SCALE),
        (frame_w + 38 * SCALE, frame_w + 9 * SCALE),
        (frame_w + 56 * SCALE, frame_w + 16 * SCALE),
    ]
    d.line(ul_stem_1, fill=(*INK, 195), width=int(2.2 * SCALE))
    d.line(ul_stem_1, fill=(*MOSS_DARK, 255), width=int(1.1 * SCALE))

    ul_stem_2 = [
        (frame_w + 4 * SCALE, frame_w + 8 * SCALE),
        (frame_w + 10 * SCALE, frame_w + 27 * SCALE),
        (frame_w + 7 * SCALE, frame_w + 43 * SCALE),
    ]
    d.line(ul_stem_2, fill=(*INK, 195), width=int(2.0 * SCALE))
    d.line(ul_stem_2, fill=(*MOSS_DARK, 255), width=int(1.0 * SCALE))

    draw_moss_clump(d, frame_w + 16 * SCALE, frame_w + 3 * SCALE, 10 * SCALE, seed=51)
    draw_moss_clump(d, frame_w + 4 * SCALE, frame_w + 14 * SCALE, 8 * SCALE, seed=52)

    draw_leaf(d, frame_w + 19 * SCALE, frame_w + 12 * SCALE, -0.30, 14 * SCALE, 8.2 * SCALE, 0.25)
    draw_leaf(d, frame_w + 32 * SCALE, frame_w + 11 * SCALE, 0.55, 12.5 * SCALE, 7.2 * SCALE, 0.55)
    draw_leaf(d, frame_w + 46 * SCALE, frame_w + 13 * SCALE, -0.15, 11 * SCALE, 6.4 * SCALE, 0.72)
    draw_leaf(d, frame_w + 10 * SCALE, frame_w + 22 * SCALE, 1.02, 11.5 * SCALE, 6.8 * SCALE, 0.35)
    draw_leaf(d, frame_w + 9 * SCALE, frame_w + 34 * SCALE, 1.78, 10.5 * SCALE, 6.2 * SCALE, 0.62)
    draw_leaf(d, frame_w + 7 * SCALE, frame_w + 42 * SCALE, 1.20, 8.8 * SCALE, 5.2 * SCALE, 0.78)

    # Upper-right corner vine + moss (sunlit warmer olive leaves catching lantern glow)
    ur_stem_1 = [
        (W - frame_w + 2 * SCALE, frame_w + 6 * SCALE),
        (W - frame_w - 18 * SCALE, frame_w + 12 * SCALE),
        (W - frame_w - 40 * SCALE, frame_w + 9 * SCALE),
        (W - frame_w - 58 * SCALE, frame_w + 15 * SCALE),
    ]
    d.line(ur_stem_1, fill=(*INK, 195), width=int(2.2 * SCALE))
    d.line(ur_stem_1, fill=(*MOSS_DARK, 255), width=int(1.1 * SCALE))

    ur_stem_2 = [
        (W - frame_w - 4 * SCALE, frame_w + 10 * SCALE),
        (W - frame_w - 10 * SCALE, frame_w + 33 * SCALE),
        (W - frame_w - 7 * SCALE, frame_w + 51 * SCALE),
    ]
    d.line(ur_stem_2, fill=(*INK, 195), width=int(2.0 * SCALE))
    d.line(ur_stem_2, fill=(*MOSS_DARK, 255), width=int(1.0 * SCALE))

    draw_moss_clump(d, W - frame_w - 16 * SCALE, frame_w + 3 * SCALE, 9.5 * SCALE, seed=61)

    draw_leaf(d, W - frame_w - 20 * SCALE, frame_w + 11 * SCALE, math.pi + 0.30, 14 * SCALE, 8.2 * SCALE, 0.55)
    draw_leaf(d, W - frame_w - 34 * SCALE, frame_w + 11 * SCALE, math.pi - 0.48, 12.5 * SCALE, 7.2 * SCALE, 0.72)
    draw_leaf(d, W - frame_w - 48 * SCALE, frame_w + 13 * SCALE, math.pi + 0.12, 10.5 * SCALE, 6.2 * SCALE, 0.85)
    draw_leaf(d, W - frame_w - 9 * SCALE, frame_w + 25 * SCALE, math.pi - 1.02, 12 * SCALE, 7.0 * SCALE, 0.65)
    draw_leaf(d, W - frame_w - 10 * SCALE, frame_w + 41 * SCALE, math.pi - 1.70, 10.5 * SCALE, 6.0 * SCALE, 0.85)

    # Bottom-left corner vine + moss (hugging outer frame corner, well clear of footer buttons)
    bl_stem_1 = [
        (frame_w - 2 * SCALE, H - frame_w - 6 * SCALE),
        (frame_w + 16 * SCALE, H - frame_w - 11 * SCALE),
        (frame_w + 34 * SCALE, H - frame_w - 6 * SCALE),
    ]
    d.line(bl_stem_1, fill=(*INK, 195), width=int(2.0 * SCALE))
    d.line(bl_stem_1, fill=(*MOSS_DARK, 255), width=int(1.0 * SCALE))

    bl_stem_2 = [
        (frame_w + 3 * SCALE, H - frame_w - 10 * SCALE),
        (frame_w + 8 * SCALE, H - frame_w - 25 * SCALE),
        (frame_w + 5 * SCALE, H - frame_w - 39 * SCALE),
    ]
    d.line(bl_stem_2, fill=(*INK, 195), width=int(1.8 * SCALE))
    d.line(bl_stem_2, fill=(*MOSS_DARK, 255), width=int(0.9 * SCALE))

    draw_moss_clump(d, frame_w + 13 * SCALE, H - frame_w - 3 * SCALE, 8.5 * SCALE, seed=71)
    draw_moss_clump(d, frame_w + 3 * SCALE, H - frame_w - 14 * SCALE, 7.0 * SCALE, seed=72)
    draw_leaf(d, frame_w + 15 * SCALE, H - frame_w - 10 * SCALE, 0.25, 11.5 * SCALE, 6.8 * SCALE, 0.28)
    draw_leaf(d, frame_w + 27 * SCALE, H - frame_w - 8 * SCALE, -0.45, 10.0 * SCALE, 5.8 * SCALE, 0.50)
    draw_leaf(d, frame_w + 8 * SCALE, H - frame_w - 21 * SCALE, -1.08, 10.0 * SCALE, 5.8 * SCALE, 0.38)
    draw_leaf(d, frame_w + 6 * SCALE, H - frame_w - 32 * SCALE, -1.80, 9.0 * SCALE, 5.2 * SCALE, 0.60)

    # Bottom-right corner vine + moss (compact margin framing)
    br_stem_1 = [
        (W - frame_w + 2 * SCALE, H - frame_w - 6 * SCALE),
        (W - frame_w - 15 * SCALE, H - frame_w - 11 * SCALE),
        (W - frame_w - 32 * SCALE, H - frame_w - 7 * SCALE),
    ]
    d.line(br_stem_1, fill=(*INK, 195), width=int(2.0 * SCALE))
    d.line(br_stem_1, fill=(*MOSS_DARK, 255), width=int(1.0 * SCALE))

    br_stem_2 = [
        (W - frame_w - 3 * SCALE, H - frame_w - 10 * SCALE),
        (W - frame_w - 8 * SCALE, H - frame_w - 24 * SCALE),
        (W - frame_w - 6 * SCALE, H - frame_w - 38 * SCALE),
    ]
    d.line(br_stem_2, fill=(*INK, 195), width=int(1.8 * SCALE))
    d.line(br_stem_2, fill=(*MOSS_DARK, 255), width=int(0.9 * SCALE))

    draw_moss_clump(d, W - frame_w - 13 * SCALE, H - frame_w - 3 * SCALE, 8.5 * SCALE, seed=81)
    draw_leaf(d, W - frame_w - 15 * SCALE, H - frame_w - 10 * SCALE, math.pi - 0.25, 11.5 * SCALE, 6.8 * SCALE, 0.35)
    draw_leaf(d, W - frame_w - 26 * SCALE, H - frame_w - 8 * SCALE, math.pi + 0.45, 9.8 * SCALE, 5.6 * SCALE, 0.58)
    draw_leaf(d, W - frame_w - 8 * SCALE, H - frame_w - 20 * SCALE, math.pi + 1.08, 10.0 * SCALE, 5.8 * SCALE, 0.45)
    draw_leaf(d, W - frame_w - 7 * SCALE, H - frame_w - 31 * SCALE, math.pi + 1.78, 8.8 * SCALE, 5.0 * SCALE, 0.68)

    canvas.alpha_composite(layer)


def draw_cozy_corner_crystal(canvas: Image.Image, frame_w: int) -> None:
    """Delicate turquoise-and-gold crystal cluster tucked strictly in the upper-right corner margin."""
    # Soft cyan-gold ambient sparkle behind the miniature crystal cluster
    cx = W - frame_w - 24 * SCALE
    cy = frame_w + 8 * SCALE

    glow = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    gd = ImageDraw.Draw(glow)
    for r, a in [(24, 24), (14, 38), (8, 52)]:
        rr = r * SCALE
        gd.ellipse((cx - rr, cy - rr, cx + rr, cy + rr), fill=(*TEAL_MID, a))
    glow = glow.filter(ImageFilter.GaussianBlur(radius=4 * SCALE))
    canvas.alpha_composite(glow)

    layer = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)

    def facet_crystal(bx: float, by: float, h: float, w: float, angle: float, gold_tip: bool = False) -> None:
        ca, sa = math.cos(angle), math.sin(angle)
        def p(lx: float, ly: float) -> tuple[float, float]:
            return (bx + lx * ca - ly * sa, by + lx * sa + ly * ca)

        body = [p(-w * 0.5, 0), p(-w * 0.42, h * 0.66), p(0, h), p(w * 0.42, h * 0.66), p(w * 0.5, 0)]
        left_f = [p(-w * 0.5, 0), p(-w * 0.42, h * 0.66), p(0, h), p(0, 0)]
        right_f = [p(0, 0), p(0, h), p(w * 0.42, h * 0.66), p(w * 0.5, 0)]
        d.polygon(body, fill=(*TEAL_MID, 245))
        d.polygon(left_f, fill=(*TEAL_HI, 225))
        d.polygon(right_f, fill=(*TEAL_DARK, 185))
        if gold_tip:
            tip = [p(-w * 0.22, h * 0.72), p(0, h), p(w * 0.22, h * 0.72)]
            d.polygon(tip, fill=(*GOLD_ACCENT, 210))
        d.polygon(body, outline=(*INK, 220), width=max(1, int(1.1 * SCALE)))
        d.line([p(0, 0.08 * h), p(0, h * 0.92)], fill=(235, 255, 252, 165), width=max(1, int(0.8 * SCALE)))

    # Three tiny hanging/sprouting crystals nestled inside the upper-right moss margin
    facet_crystal(cx - 5 * SCALE, frame_w + 1 * SCALE, 11 * SCALE, 4.6 * SCALE, 0.45, gold_tip=False)
    facet_crystal(cx + 2 * SCALE, frame_w + 1 * SCALE, 14.5 * SCALE, 5.6 * SCALE, 0.12, gold_tip=True)
    facet_crystal(cx + 7 * SCALE, frame_w + 1 * SCALE, 9.5 * SCALE, 4.2 * SCALE, -0.35, gold_tip=False)

    # Tiny gold glint star beside the main crystal tip
    sx, sy = cx + 1 * SCALE, frame_w + 16 * SCALE
    sr = 2.6 * SCALE
    d.line([(sx - sr, sy), (sx + sr, sy)], fill=(255, 246, 204, 225), width=max(1, SCALE))
    d.line([(sx, sy - sr), (sx, sy + sr)], fill=(255, 246, 204, 225), width=max(1, SCALE))

    canvas.alpha_composite(layer)


def draw_lantern_motes(canvas: Image.Image) -> None:
    """Miniature cozy hanging lantern + warm golden amber halo & dust motes in upper-right corner."""
    # Soft floating halo right inside upper-right corner frame
    lx, ly = int(W - 22 * SCALE), int(30 * SCALE)
    glow_layer = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    gd = ImageDraw.Draw(glow_layer)
    for r, a in [(98, 18), (64, 28), (38, 42), (20, 62), (10, 88)]:
        rr = r * SCALE
        gd.ellipse((lx - rr, ly - rr, lx + rr, ly + rr), fill=(255, 212, 122, a))
    glow_layer = glow_layer.filter(ImageFilter.GaussianBlur(radius=6 * SCALE))
    canvas.alpha_composite(glow_layer)

    # Miniature iron/brass lantern hanging right on the upper-right margin
    lan = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    ld = ImageDraw.Draw(lan)
    hook_y = 14 * SCALE
    # Tiny brass chain/hook from top frame edge
    ld.line([(lx, hook_y), (lx, ly - 9 * SCALE)], fill=(*INK, 225), width=max(1, int(1.6 * SCALE)))
    ld.line([(lx, hook_y), (lx, ly - 9 * SCALE)], fill=(*BRASS_MID, 255), width=max(1, int(0.8 * SCALE)))
    # Top cap
    ld.polygon([
        (lx - 6.5 * SCALE, ly - 5 * SCALE),
        (lx - 3 * SCALE, ly - 8.5 * SCALE),
        (lx + 3 * SCALE, ly - 8.5 * SCALE),
        (lx + 6.5 * SCALE, ly - 5 * SCALE),
    ], fill=(*BRASS_DARK, 255), outline=(*INK, 235), width=max(1, int(1.1 * SCALE)))
    # Glass body filled with warm glowing amber
    ld.rounded_rectangle(
        (lx - 5.2 * SCALE, ly - 5 * SCALE, lx + 5.2 * SCALE, ly + 5.5 * SCALE),
        radius=int(2 * SCALE),
        fill=(255, 218, 126, 250),
        outline=(*INK, 235),
        width=max(1, int(1.2 * SCALE)),
    )
    # Inner flame core
    ld.ellipse((lx - 2.6 * SCALE, ly - 2.6 * SCALE, lx + 2.6 * SCALE, ly + 3.2 * SCALE), fill=(255, 248, 215, 255))
    # Vertical cage bar
    ld.line([(lx - 2.2 * SCALE, ly - 5 * SCALE), (lx - 2.2 * SCALE, ly + 5.5 * SCALE)], fill=(*INK, 180), width=max(1, int(0.8 * SCALE)))
    ld.line([(lx + 2.2 * SCALE, ly - 5 * SCALE), (lx + 2.2 * SCALE, ly + 5.5 * SCALE)], fill=(*INK, 180), width=max(1, int(0.8 * SCALE)))
    # Bottom brass base
    ld.rounded_rectangle(
        (lx - 6 * SCALE, ly + 5.2 * SCALE, lx + 6 * SCALE, ly + 7.8 * SCALE),
        radius=int(1 * SCALE),
        fill=(*BRASS_DARK, 255),
        outline=(*INK, 235),
        width=max(1, int(1.1 * SCALE)),
    )
    canvas.alpha_composite(lan)

    # A few tiny delicate golden dust motes near the upper-right glow
    motes = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    md = ImageDraw.Draw(motes)
    pts = [
        (376, 36, 2.2, 185),
        (360, 50, 1.5, 148),
        (390, 58, 1.7, 158),
        (344, 30, 1.4, 130),
        (372, 66, 1.3, 120),
    ]
    for mx, my, mr, ma in pts:
        cx, cy, rr = mx * SCALE, my * SCALE, mr * SCALE
        md.ellipse((cx - rr * 2.2, cy - rr * 2.2, cx + rr * 2.2, cy + rr * 2.2), fill=(255, 216, 130, int(ma * 0.35)))
        md.ellipse((cx - rr, cy - rr, cx + rr, cy + rr), fill=(255, 240, 195, ma))
    canvas.alpha_composite(motes)


def main() -> None:
    OUT_PATH.parent.mkdir(parents=True, exist_ok=True)

    frame_w = 14 * SCALE
    corner_sz = 24 * SCALE

    # 1. Warm painted parchment-linen interior with amber lantern glow
    canvas = build_parchment_backdrop()

    # 2. Inner recessed shadow along outer wood frame (deeper chiaroscuro)
    draw_inner_recess_shadow(canvas, frame_w, frame_w, W - frame_w, H - frame_w, depth=18 * SCALE, alpha=108)

    # 2b. Subtle leather-linen stitched border framing the 6x5 backpack zone (y=82..490)
    draw_backpack_stitching(canvas, frame_w)

    # 3. Horizontal carved wooden shelves aligned strictly to InventoryPanel (420x720):
    #    - Top shelf under stat tiles: y=76..82
    #    - Backpack 6x5 + combo pills zone: y=82..490
    #    - Divider shelf (cleanly below combo pill & above "SCHOWEK"): y=492..498
    #    - Stash zone: y=498..648
    #    - Bottom shelf above 1x/2x/pause buttons: y=652..658
    draw_shelf_divider(canvas, frame_w, y0_px=76, y1_px=82, seed=31)
    draw_shelf_divider(canvas, frame_w, y0_px=492, y1_px=498, seed=37)
    draw_shelf_divider(canvas, frame_w, y0_px=652, y1_px=658, seed=43)

    # 4. Outer carved wooden frame strips
    draw_wood_strip(canvas, corner_sz - 2, 0, W - corner_sz + 2, frame_w, horizontal=True, seed=11, bevel_top=True, bevel_bottom=True, outline=3)
    draw_wood_strip(canvas, corner_sz - 2, H - frame_w, W - corner_sz + 2, H, horizontal=True, seed=12, bevel_top=True, bevel_bottom=True, outline=3)
    draw_wood_strip(canvas, 0, corner_sz - 2, frame_w, H - corner_sz + 2, horizontal=False, seed=13, bevel_top=True, bevel_bottom=True, outline=3, highlight_right=False)
    draw_wood_strip(canvas, W - frame_w, corner_sz - 2, W, H - corner_sz + 2, horizontal=False, seed=14, bevel_top=True, bevel_bottom=True, outline=3, highlight_right=True)

    # 5. Corner carved blocks with brass rivets
    draw_corner_block(canvas, 0, 0, corner_sz)
    draw_corner_block(canvas, W - corner_sz, 0, corner_sz)
    draw_corner_block(canvas, 0, H - corner_sz, corner_sz)
    draw_corner_block(canvas, W - corner_sz, H - corner_sz, corner_sz)

    # 6. Delicate moss & creeping vines hugging all 4 frame corners
    draw_corner_vines(canvas, frame_w)

    # 7. Cozy turquoise-gold crystal cluster & miniature hanging lantern in upper-right corner margin
    draw_cozy_corner_crystal(canvas, frame_w)
    draw_lantern_motes(canvas)

    # 8. Downsample to crisp 420x720 RGBA PNG
    final = canvas.resize((420, 720), resample=Image.Resampling.LANCZOS)
    final.save(OUT_PATH, format="PNG")
    print(f"Saved {OUT_PATH} ({final.size[0]}x{final.size[1]})")


if __name__ == "__main__":
    main()
