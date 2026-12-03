"""Build all 64-bit anime pixel-art assets for 2D Anime Arena MVP:
1. Post-process Blender 5.3 Shibuya prop renders & Limitless VFX into crisp pixel art with anime outlines.
2. Generate detailed Shibuya Scramble nighttime arena ground texture (960x640).
3. Generate Satoru Gojo 64x64 8-directional spritesheets (Idle 4f, Run 6f, Dash 2f), HUD portrait & reticle.
"""

import math
import os
import random
import numpy as np
from PIL import Image, ImageDraw

ROOT = r"C:\Users\Admin\Documents\GodotGames\2d-anime-arena"
RAW_DIR = os.path.join(ROOT, "tools", "blender_renders")
SHIBUYA_DIR = os.path.join(ROOT, "assets", "sprites", "shibuya")
GOJO_DIR = os.path.join(ROOT, "assets", "sprites", "gojo")
VFX_DIR = os.path.join(ROOT, "assets", "sprites", "vfx")

for d in (SHIBUYA_DIR, GOJO_DIR, VFX_DIR):
    os.makedirs(d, exist_ok=True)


# ---------------------------------------------------------------------------
# 1. BLENDER RENDER -> 64-BIT ANIME PIXEL ART POST-PROCESSOR
# ---------------------------------------------------------------------------
def pixelize_blender_sprite(src_path, dst_path, target_size, outline_color=(10, 8, 20, 255),
                            quantize_step=14, add_outline=True, boost_sat=1.18):
    img = Image.open(src_path).convert("RGBA")
    # Downscale to exact pixel-art resolution using BOX then threshold alpha
    small = img.resize(target_size, Image.Resampling.BOX)
    arr = np.array(small, dtype=np.float32)

    alpha = arr[:, :, 3]
    mask = alpha >= 96

    # Boost saturation & contrast slightly for crisp 64-bit anime punch
    rgb = arr[:, :, :3]
    lum = rgb[:, :, 0:1] * 0.299 + rgb[:, :, 1:2] * 0.587 + rgb[:, :, 2:3] * 0.114
    rgb = lum + (rgb - lum) * boost_sat
    rgb = np.clip((rgb - 128.0) * 1.08 + 128.0, 0, 255)

    # Quantize to crisp palette bands (64-bit anime cel look)
    if quantize_step > 1:
        rgb = np.round(rgb / quantize_step) * quantize_step
        rgb = np.clip(rgb, 0, 255)

    out = np.zeros_like(arr, dtype=np.uint8)
    out[mask, :3] = rgb[mask].astype(np.uint8)
    out[mask, 3] = 255

    # Crisp 1px 4-connected dark anime outline around silhouette
    if add_outline:
        h, w = mask.shape
        padded = np.pad(mask, 1, mode='constant', constant_values=False)
        dilated = (
            padded[:-2, 1:-1] | padded[2:, 1:-1] |
            padded[1:-1, :-2] | padded[1:-1, 2:]
        )
        outline_mask = dilated & (~mask)
        out[outline_mask] = outline_color

    Image.fromarray(out, "RGBA").save(dst_path)


def build_blender_props():
    jobs = [
        ("vending_machine.png", (48, 64), True),
        ("taxi_car.png", (96, 64), True),
        ("street_lamp.png", (48, 96), True),
        ("road_barricade.png", (64, 40), True),
        ("traffic_cone.png", (24, 28), True),
        ("subway_canopy.png", (128, 88), True),
        ("guardrail_h.png", (64, 28), True),
        ("neon_building.png", (144, 112), True),
    ]
    for fname, size, do_outline in jobs:
        src = os.path.join(RAW_DIR, fname)
        dst = os.path.join(SHIBUYA_DIR, fname)
        pixelize_blender_sprite(src, dst, size, add_outline=do_outline)

    # Add crisp pixel-art Tokyo neon sign details onto neon_building.png & subway_canopy.png
    bldg_p = os.path.join(SHIBUYA_DIR, "neon_building.png")
    bimg = Image.open(bldg_p).convert("RGBA")
    bd = ImageDraw.Draw(bimg)
    # Dark mullions on lower storefront windows
    for mx in (34, 48, 96, 110):
        bd.line((mx, 87, mx, 109), fill=(24, 28, 46, 255))
    bd.line((20, 98, 58, 98), fill=(24, 28, 46, 255))
    bd.line((80, 98, 124, 98), fill=(24, 28, 46, 255))
    # Stylized pixel katakana/kanji-like glowing strokes inside pink & cyan signs
    for gx in (26, 38, 50, 62):
        bd.rectangle((gx, 57, gx + 7, 58), fill=(255, 240, 255, 255))
        bd.rectangle((gx + 3, 55, gx + 4, 65), fill=(255, 240, 255, 255))
        bd.rectangle((gx + 1, 62, gx + 6, 63), fill=(255, 240, 255, 255))
    for gx in (98, 110):
        bd.rectangle((gx, 56, gx + 7, 57), fill=(18, 32, 54, 255))
        bd.rectangle((gx + 2, 58, gx + 5, 65), fill=(18, 32, 54, 255))
    bimg.save(bldg_p)

    sub_p = os.path.join(SHIBUYA_DIR, "subway_canopy.png")
    simg = Image.open(sub_p).convert("RGBA")
    sd = ImageDraw.Draw(simg)
    # Pixel "SHIBUYA" bar accents on green subway fascia sign
    for gx in range(28, 98, 8):
        sd.rectangle((gx, 41, gx + 4, 42), fill=(14, 48, 42, 255))
        sd.rectangle((gx + 1, 43, gx + 3, 44), fill=(14, 48, 42, 255))
    simg.save(sub_p)

    # Pack 4-frame Blender Limitless Dash Burst VFX into horizontal sheet (256x64)
    sheet = Image.new("RGBA", (256, 64), (0, 0, 0, 0))
    for i in range(4):
        src = os.path.join(RAW_DIR, f"dash_burst_{i}.png")
        img = Image.open(src).convert("RGBA").resize((64, 64), Image.Resampling.BOX)
        arr = np.array(img, dtype=np.float32)
        # Keep glowing soft pixels pixelated with clean stepped alpha
        a = arr[:, :, 3]
        a = np.where(a < 32, 0, np.round(a / 64.0) * 64.0)
        a = np.clip(a, 0, 255)
        rgb = np.round(arr[:, :, :3] / 16.0) * 16.0
        out = np.zeros((64, 64, 4), dtype=np.uint8)
        out[:, :, :3] = np.clip(rgb, 0, 255).astype(np.uint8)
        out[:, :, 3] = a.astype(np.uint8)
        sheet.paste(Image.fromarray(out, "RGBA"), (i * 64, 0))
    sheet.save(os.path.join(VFX_DIR, "dash_burst_sheet.png"))

    # Radial glow light texture (128x128) for PointLight2D / neon pools
    g = np.zeros((128, 128, 4), dtype=np.uint8)
    yy, xx = np.mgrid[0:128, 0:128]
    dist = np.sqrt((xx - 63.5) ** 2 + (yy - 63.5) ** 2) / 63.5
    falloff = np.clip(1.0 - dist, 0.0, 1.0) ** 2.1
    g[:, :, :3] = 255
    g[:, :, 3] = (falloff * 255).astype(np.uint8)
    Image.fromarray(g, "RGBA").save(os.path.join(VFX_DIR, "glow_soft.png"))

    # Crisp elliptical character drop-shadow (32x16)
    sh = Image.new("RGBA", (32, 16), (0, 0, 0, 0))
    d = ImageDraw.Draw(sh)
    d.ellipse((3, 3, 28, 13), fill=(8, 6, 18, 115))
    d.ellipse((6, 5, 25, 11), fill=(6, 4, 14, 155))
    sh.save(os.path.join(VFX_DIR, "shadow_oval.png"))


# ---------------------------------------------------------------------------
# 2. SHIBUYA SCRAMBLE NIGHT ARENA GROUND TEXTURE (960x640)
# ---------------------------------------------------------------------------
def build_shibuya_ground():
    W, H = 960, 640
    rng = np.random.default_rng(42)

    # Base dark night wet asphalt
    img = np.zeros((H, W, 3), dtype=np.int16)
    img[:, :] = [28, 30, 44]

    # Fine asphalt pixel grain
    noise = rng.integers(-4, 5, size=(H, W, 1))
    img = np.clip(img + noise, 0, 255)

    # Subtle 2px road texture micro-speckles
    speck = rng.random((H, W))
    img[speck > 0.985] += 8
    img[speck < 0.015] -= 6
    img = np.clip(img, 0, 255)

    pil = Image.fromarray(img.astype(np.uint8), "RGB")
    draw = ImageDraw.Draw(pil, "RGBA")

    # Road layout:
    # Arena center intersection: X in [210, 750], Y in [150, 490]
    # 4 corner sidewalks outside the cross roads:
    # Vertical avenue: X in [330, 630]
    # Horizontal avenue: Y in [200, 440]
    # Corner sidewalks:
    corners = [
        (0, 0, 324, 194),         # NW sidewalk
        (636, 0, W, 194),         # NE sidewalk
        (0, 446, 324, H),         # SW sidewalk
        (636, 446, W, H),         # SE sidewalk
    ]

    # Slight darker asphalt curb gutter near sidewalks
    for x0, y0, x1, y1 in corners:
        draw.rectangle((x0 - 8, y0 - 8, x1 + 8, y1 + 8), fill=(20, 22, 34, 255))

    # Draw Shibuya sidewalks with tiled concrete & 3D curb highlight + yellow tactile tenji strips
    tile_sz = 16
    for idx, (x0, y0, x1, y1) in enumerate(corners):
        # Base sidewalk concrete
        draw.rectangle((x0, y0, x1, y1), fill=(52, 55, 74, 255))
        # Paving tile grid
        for tx in range(x0, x1, tile_sz):
            for ty in range(y0, y1, tile_sz):
                shade = ((tx // tile_sz + ty // tile_sz) % 2) * 4
                c = (52 + shade, 55 + shade, 75 + shade, 255)
                draw.rectangle((tx, ty, min(tx + tile_sz - 1, x1), min(ty + tile_sz - 1, y1)), fill=c)
                draw.line((tx, ty, min(tx + tile_sz, x1), ty), fill=(38, 40, 56, 255))
                draw.line((tx, ty, tx, min(ty + tile_sz, y1)), fill=(38, 40, 56, 255))

        # Raised curb bevel (top bright highlight + front dark lip)
        curb_col = (84, 88, 114, 255)
        curb_dark = (26, 27, 40, 255)
        # Inner horizontal & vertical curb edges
        if idx in (0, 1):  # top corners -> bottom edge faces road
            draw.rectangle((x0, y1 - 8, x1, y1 - 3), fill=curb_col)
            draw.rectangle((x0, y1 - 3, x1, y1), fill=curb_dark)
            # Yellow Japanese tactile paving strip (tenji blocks)
            ty = y1 - 18
            draw.rectangle((x0 + 8, ty, x1 - 8, ty + 6), fill=(198, 158, 34, 255))
            for bx in range(x0 + 10, x1 - 10, 6):
                draw.rectangle((bx, ty + 1, bx + 3, ty + 4), fill=(228, 190, 56, 255))
        else:  # bottom corners -> top edge faces road
            draw.rectangle((x0, y0, x1, y0 + 5), fill=curb_col)
            draw.rectangle((x0, y0 + 5, x1, y0 + 8), fill=curb_dark)
            ty = y0 + 12
            draw.rectangle((x0 + 8, ty, x1 - 8, ty + 6), fill=(198, 158, 34, 255))
            for bx in range(x0 + 10, x1 - 10, 6):
                draw.rectangle((bx, ty + 1, bx + 3, ty + 4), fill=(228, 190, 56, 255))

        if idx in (0, 2):  # left corners -> right edge faces road
            draw.rectangle((x1 - 7, y0, x1 - 2, y1), fill=curb_col)
            draw.rectangle((x1 - 2, y0, x1, y1), fill=curb_dark)
            tx = x1 - 17
            draw.rectangle((tx, y0 + 8, tx + 6, y1 - 8), fill=(198, 158, 34, 255))
            for by in range(y0 + 10, y1 - 10, 6):
                draw.rectangle((tx + 1, by, tx + 4, by + 3), fill=(228, 190, 56, 255))
        else:  # right corners -> left edge faces road
            draw.rectangle((x0, y0, x0 + 5, y1), fill=curb_col)
            draw.rectangle((x0 + 5, y0, x0 + 7, y1), fill=curb_dark)
            tx = x0 + 11
            draw.rectangle((tx, y0 + 8, tx + 6, y1 - 8), fill=(198, 158, 34, 255))
            for by in range(y0 + 10, y1 - 10, 6):
                draw.rectangle((tx + 1, by, tx + 4, by + 3), fill=(228, 190, 56, 255))

    # Shibuya Scramble Crosswalks (crisp off-white painted stripes with slight weathered pixel wear)
    stripe_c = (212, 216, 230, 235)
    stripe_edge = (158, 164, 184, 200)

    def draw_weathered_rect(rect, color=stripe_c):
        x0, y0, x1, y1 = rect
        draw.rectangle((x0, y0, x1, y1), fill=color)
        draw.rectangle((x0, y1 - 2, x1, y1), fill=stripe_edge)

    # North & South horizontal crosswalks across the vertical avenue (X: 342..618)
    for y_cross in (154, 446):
        for sx in range(342, 616, 22):
            draw_weathered_rect((sx, y_cross, sx + 13, y_cross + 38))

    # West & East vertical crosswalks across the horizontal avenue (Y: 210..430)
    for x_cross in (274, 646):
        for sy in range(212, 426, 22):
            draw_weathered_rect((x_cross, sy, x_cross + 38, sy + 13))

    # Iconic Shibuya DIAGONAL Scramble Crosswalk stripes across center intersection!
    cx, cy = W // 2, H // 2
    for step in range(-6, 7):
        t = step * 24
        # Diagonal NW -> SE
        px = cx + t * 0.92
        py = cy + t * 0.56
        pts = [
            (px - 14, py + 11),
            (px - 6, py + 16),
            (px + 14, py - 11),
            (px + 6, py - 16),
        ]
        draw.polygon(pts, fill=(195, 200, 218, 175))

    # White stop lines & yellow center road dividers outside the intersection
    # West & East avenues center dashed yellow line
    for x in range(18, 256, 32):
        draw.rectangle((x, cy - 3, x + 18, cy + 2), fill=(214, 170, 42, 220))
    for x in range(704, W - 18, 32):
        draw.rectangle((x, cy - 3, x + 18, cy + 2), fill=(214, 170, 42, 220))
    # North & South avenues center dashed yellow line
    for y in range(16, 134, 28):
        draw.rectangle((cx - 3, y, cx + 2, y + 16), fill=(214, 170, 42, 220))
    for y in range(506, H - 16, 28):
        draw.rectangle((cx - 3, y, cx + 2, y + 16), fill=(214, 170, 42, 220))

    # Stop bars
    draw.rectangle((260, 204, 266, 436), fill=(204, 208, 224, 210))
    draw.rectangle((694, 204, 700, 436), fill=(204, 208, 224, 210))
    draw.rectangle((334, 142, 626, 148), fill=(204, 208, 224, 210))
    draw.rectangle((334, 492, 626, 498), fill=(204, 208, 224, 210))

    # Japanese Manhole covers & metal storm drains
    for mx, my in [(404, 268), (558, 376), (175, 290), (790, 350)]:
        draw.ellipse((mx - 11, my - 9, mx + 11, my + 9), fill=(42, 46, 62, 255), outline=(18, 20, 30, 255))
        draw.ellipse((mx - 7, my - 5, mx + 7, my + 5), outline=(66, 72, 94, 255))
        draw.line((mx - 6, my, mx + 6, my), fill=(28, 30, 44, 255))
        draw.line((mx, my - 4, mx, my + 4), fill=(28, 30, 44, 255))

    # Wet rain puddles with organic multi-blob silhouettes & neon pixel streaks
    puddles = [
        (376, 336, [(0, 0, 34, 14), (-20, 4, 20, 10), (22, -3, 18, 9)], (46, 175, 235)),
        (596, 282, [(0, 0, 38, 15), (-22, -3, 22, 10), (20, 5, 19, 9)], (235, 58, 158)),
        (484, 406, [(0, 0, 30, 11), (18, 2, 18, 8), (-16, -2, 15, 7)], (72, 212, 245)),
        (206, 364, [(0, 0, 32, 13), (-18, 3, 18, 9), (16, -4, 15, 7)], (232, 70, 150)),
        (752, 266, [(0, 0, 34, 13), (20, -2, 18, 9), (-18, 4, 16, 8)], (62, 196, 240)),
    ]
    for px, py, blobs, nc in puddles:
        for bx, by, rx, ry in blobs:
            draw.ellipse((px + bx - rx, py + by - ry, px + bx + rx, py + by + ry), fill=(17, 20, 34, 135))
        for bx, by, rx, ry in blobs:
            draw.ellipse((px + bx - rx + 4, py + by - ry + 3, px + bx + rx - 4, py + by + ry - 3),
                         fill=(nc[0], nc[1], nc[2], 46))
        # Broken horizontal wet-asphalt reflection streaks
        draw.rectangle((px - 18, py - 3, px + 14, py - 2), fill=(nc[0], nc[1], nc[2], 145))
        draw.rectangle((px - 8, py + 1, px + 22, py + 2), fill=(nc[0], nc[1], nc[2], 115))
        draw.rectangle((px - 12, py - 2, px + 4, py - 2), fill=(225, 245, 255, 130))

    # Subtle Japanese road lane arrows on approach avenues
    arrow_c = (190, 196, 215, 150)
    # West lane arrow pointing right
    draw.rectangle((140, 384, 178, 390), fill=arrow_c)
    draw.polygon([(176, 376), (196, 387), (176, 398)], fill=arrow_c)
    # East lane arrow pointing left
    draw.rectangle((782, 250, 820, 256), fill=arrow_c)
    draw.polygon([(784, 242), (764, 253), (784, 264)], fill=arrow_c)
    # North lane arrow pointing down
    draw.rectangle((412, 62, 418, 96), fill=arrow_c)
    draw.polygon([(404, 94), (415, 112), (426, 94)], fill=arrow_c)
    # South lane arrow pointing up
    draw.rectangle((542, 544, 548, 578), fill=arrow_c)
    draw.polygon([(534, 546), (545, 528), (556, 546)], fill=arrow_c)

    pil.save(os.path.join(SHIBUYA_DIR, "shibuya_ground.png"))


# ---------------------------------------------------------------------------
# 3. SATORU GOJO 64x64 8-DIRECTIONAL ANIME PIXEL-ART SPRITESHEETS
# ---------------------------------------------------------------------------
# Palette directly matched to user's reference Gojo pixel sheets:
P_OUTLINE     = (11, 9, 20, 255)
P_HAIR_HI     = (248, 250, 255, 255)
P_HAIR_MID    = (216, 222, 244, 255)
P_HAIR_SH     = (158, 166, 206, 255)
P_HAIR_DEEP   = (108, 116, 158, 255)
P_BLIND_DARK  = (14, 13, 24, 255)
P_BLIND_HI    = (46, 42, 68, 255)
P_SKIN_HI     = (255, 226, 202, 255)
P_SKIN_MID    = (238, 192, 162, 255)
P_SKIN_SH     = (196, 144, 118, 255)
P_UNI_HI      = (76, 68, 118, 255)
P_UNI_MID     = (44, 39, 76, 255)
P_UNI_DARK    = (27, 24, 49, 255)
P_UNI_DEEP    = (17, 15, 33, 255)
P_UNI_TRIM    = (104, 96, 154, 255)
P_SHOE_HI     = (64, 58, 92, 255)
P_SHOE_DARK   = (24, 21, 38, 255)
P_CYAN_HI     = (205, 252, 255, 255)
P_CYAN_MID    = (74, 216, 255, 255)
P_CYAN_DEEP   = (28, 128, 235, 255)


def add_pixel_outline(img, outline_col=P_OUTLINE):
    arr = np.array(img)
    mask = arr[:, :, 3] > 0
    padded = np.pad(mask, 1, mode='constant', constant_values=False)
    dilated = (
        padded[:-2, 1:-1] | padded[2:, 1:-1] |
        padded[1:-1, :-2] | padded[1:-1, 2:]
    )
    edge = dilated & (~mask)
    arr[edge] = outline_col
    return Image.fromarray(arr, "RGBA")


def draw_capsule(draw, x0, y0, x1, y1, r, fill):
    # Thick pixel line with rounded ends
    steps = max(int(math.hypot(x1 - x0, y1 - y0) * 1.6), 1)
    for i in range(steps + 1):
        t = i / steps
        x = x0 + (x1 - x0) * t
        y = y0 + (y1 - y0) * t
        draw.ellipse((round(x - r), round(y - r), round(x + r), round(y + r)), fill=fill)


def draw_gojo_frame(dir_idx, state, frame_idx):
    """Render one crisp 64x64 frame of Satoru Gojo.
    dir_idx: 0=S, 1=SE, 2=E, 3=NE, 4=N, 5=NW, 6=W, 7=SW
    state: 'idle' (4f), 'run' (6f), 'dash' (2f)
    """
    # Mirror W/NW/SW from E/NE/SE cleanly for symmetric 64-bit anime pixel polish
    mirror = dir_idx in (5, 6, 7)
    base_dir = {5: 3, 6: 2, 7: 1}.get(dir_idx, dir_idx)  # 0=S, 1=SE, 2=E, 3=NE, 4=N

    canvas = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
    d = ImageDraw.Draw(canvas)

    # Animation phase math
    bob = 0
    lean_x = 0
    lean_y = 0
    stride_l = 0.0
    stride_r = 0.0
    arm_l_swing = 0.0
    arm_r_swing = 0.0
    hair_bob = 0

    # Forward & right-side unit vectors in sprite space for base_dir (0=S, 1=SE, 2=E, 3=NE, 4=N)
    fwd_map = {
        0: (0.0, 1.0),
        1: (0.72, 0.68),
        2: (1.0, 0.0),
        3: (0.72, -0.68),
        4: (0.0, -1.0),
    }
    side_map = {
        0: (-1.0, 0.0),
        1: (-0.55, 0.55),
        2: (0.0, 1.0),
        3: (0.55, 0.55),
        4: (1.0, 0.0),
    }
    fx, fy = fwd_map[base_dir]
    sx_dir, sy_dir = side_map[base_dir]
    # Because NW/W/SW are horizontally mirrored at the end, swap hook1/hook2
    # and invert side sweep for kick so the final mirrored frames sweep in the
    # exact same world-space direction as S/SE/E/NE/N and AttackVFX.
    pose_state = state
    kick_side_sign = -1.0 if mirror else 1.0
    if mirror:
        if state == "hook1":
            pose_state = "hook2"
        elif state == "hook2":
            pose_state = "hook1"
    is_attack = state in ("hook1", "hook2", "straight", "kick")

    if state == "idle":
        bob = [0, 0, 1, 0][frame_idx % 4]
        hair_bob = [0, -1, 0, 0][frame_idx % 4]
    elif state == "run":
        phase = (frame_idx / 6.0) * 2.0 * math.pi
        s = math.sin(phase)
        bob = -2 if abs(s) > 0.65 else 0
        hair_bob = -1 if bob < 0 else 1
        lean_x = 2 if base_dir in (1, 2, 3) else 0
        stride_l = s * 6.5
        stride_r = -s * 6.5
        arm_l_swing = -s * 5.5
        arm_r_swing = s * 5.5
    elif state == "dash":
        bob = -2 + (frame_idx % 2)
        lean_x = 4 if base_dir in (1, 2, 3) else 0
        stride_l = 7.0 if frame_idx == 0 else 5.5
        stride_r = -6.5 if frame_idx == 0 else -5.0
        arm_l_swing = -7.0
        arm_r_swing = 6.0
        hair_bob = -1
    elif state in ("hook1", "hook2"):
        if frame_idx == 0:
            bob = 1
            lean_x = round(-fx * 2.0)
            lean_y = round(-fy * 1.5)
            stride_l = -3.0
            stride_r = 3.0
        elif frame_idx == 1:
            bob = -1
            lean_x = round(fx * 3.5)
            lean_y = round(fy * 2.5)
            stride_l = 4.5
            stride_r = -4.5
            hair_bob = -1
        else:
            bob = 0
            lean_x = round(fx * 2.0)
            lean_y = round(fy * 1.5)
            stride_l = 3.0
            stride_r = -3.0
    elif state == "straight":
        if frame_idx == 0:
            bob = 2
            lean_x = round(-fx * 2.5)
            lean_y = round(-fy * 2.0)
            stride_l = -4.0
            stride_r = 4.0
        elif frame_idx == 1:
            bob = -1
            lean_x = round(fx * 5.0)
            lean_y = round(fy * 3.0)
            stride_l = 6.0
            stride_r = -5.5
            hair_bob = -1
        else:
            bob = 0
            lean_x = round(fx * 2.0)
            lean_y = round(fy * 1.0)
            stride_l = 3.0
            stride_r = -2.5
    elif state == "kick":
        # Spinning Back Kick (Ushiro Geri / Đá hậu):
        # f0: pivot body away & chamber knee high
        # f1: explosive straight back-kick thrust, torso leaning hard away
        # f2: high-power extension hold with lingering cursed energy
        # f3: spin back to forward combat stance
        if frame_idx == 0:
            bob = 1
            lean_x = round(-fx * 3.0)
            lean_y = round(-fy * 2.0)
            stride_l = -2.0
            stride_r = 2.0
        elif frame_idx == 1:
            bob = -1
            lean_x = round(-fx * 5.0)
            lean_y = round(-fy * 3.5)
            stride_l = -3.5
            hair_bob = -2
        elif frame_idx == 2:
            bob = 0
            lean_x = round(-fx * 4.0)
            lean_y = round(-fy * 2.5)
            stride_l = -2.5
            hair_bob = -1
        else:
            bob = 1
            lean_x = round(fx * 1.5)
            lean_y = round(fy * 1.0)
            stride_l = 2.0
            stride_r = -2.0

    cx = 32
    foot_y = 58
    hip_y = 40 + bob + lean_y
    torso_top_y = 26 + bob + lean_y
    head_y = 18 + bob + lean_y
    hx = cx + lean_x

    # Direction facing booleans (during spinning back kick frames 0..2, Gojo turns
    # his body away from the target so his back faces the kick direction!)
    turned_back = state == "kick" and frame_idx in (0, 1, 2)
    if turned_back:
        is_front = base_dir == 4
        is_front_diag = base_dir == 3
        is_side = base_dir == 2
        is_back_diag = base_dir == 1
        is_back = base_dir == 0
    else:
        is_front = base_dir == 0
        is_front_diag = base_dir == 1
        is_side = base_dir == 2
        is_back_diag = base_dir == 3
        is_back = base_dir == 4

    # ------------------------------------------------------------------
    # Helper to draw a leg + shoe
    # ------------------------------------------------------------------
    def draw_leg(hip_x, hy, swing, is_far=False):
        col_main = P_UNI_DARK if is_far else P_UNI_MID
        col_hi = P_UNI_MID if is_far else P_UNI_HI
        col_shoe = P_SHOE_DARK if is_far else P_SHOE_HI
        if is_side or is_front_diag or is_back_diag:
            # Horizontal stride
            knee_x = hip_x + swing * 0.55 + (1 if swing > 0 else 0)
            knee_y = hy + 8 - abs(swing) * 0.25
            ankle_x = hip_x + swing * 0.95
            ankle_y = foot_y - 2 - max(0, swing * 0.35 if state == "run" else 0)
        else:
            # Front/back stride (vertical perspective lift)
            knee_x = hip_x
            knee_y = hy + 8 + swing * 0.22
            ankle_x = hip_x
            ankle_y = foot_y - 2 + swing * 0.38
        draw_capsule(d, hip_x, hy, knee_x, knee_y, 2.3, col_main)
        draw_capsule(d, knee_x, knee_y, ankle_x, ankle_y, 2.0, col_main)
        # Subtle anime highlight on thigh/shin
        draw_capsule(d, hip_x - 1, hy + 1, knee_x - 1, knee_y - 1, 0.8, col_hi)
        # Shoe
        sx0 = round(ankle_x - (2 if is_front or is_back else 2))
        sx1 = round(ankle_x + (2 if is_front or is_back else 4))
        sy0 = round(ankle_y - 1)
        sy1 = round(ankle_y + 2)
        d.rectangle((sx0, sy0, sx1, sy1), fill=P_SHOE_DARK)
        d.line((sx0 + 1, sy0, sx1 - 1, sy0), fill=col_shoe)

    # ------------------------------------------------------------------
    # Helper to draw an arm + hand
    # ------------------------------------------------------------------
    def draw_arm(sh_x, sh_y, swing, is_far=False, raised_sign=False, in_pocket=False):
        col_main = P_UNI_DARK if is_far else P_UNI_MID
        col_hi = P_UNI_MID if is_far else P_UNI_HI
        if raised_sign:
            # Iconic Gojo two-finger raised Jujutsu hand (like reference sheet!)
            el_x = sh_x - 4
            el_y = sh_y + 5
            wr_x = sh_x - 6
            wr_y = sh_y - 3 + (1 if frame_idx in (1, 2) else 0)
            draw_capsule(d, sh_x, sh_y, el_x, el_y, 2.0, col_main)
            draw_capsule(d, el_x, el_y, wr_x, wr_y, 1.8, col_main)
            draw_capsule(d, el_x - 1, el_y - 1, wr_x - 1, wr_y, 0.7, col_hi)
            # Hand & two raised fingers
            d.rectangle((wr_x - 2, wr_y - 2, wr_x + 1, wr_y + 1), fill=P_SKIN_MID)
            d.point((wr_x - 1, wr_y - 3), fill=P_SKIN_HI)
            d.point((wr_x, wr_y - 4), fill=P_SKIN_HI)
            d.point((wr_x, wr_y - 3), fill=P_SKIN_HI)
            d.point((wr_x - 1, wr_y - 4), fill=P_SKIN_HI)
            return
        if in_pocket:
            el_x = sh_x + 3
            el_y = sh_y + 6
            wr_x = sh_x + 1
            wr_y = sh_y + 11
            draw_capsule(d, sh_x, sh_y, el_x, el_y, 2.0, col_main)
            draw_capsule(d, el_x, el_y, wr_x, wr_y, 1.8, col_main)
            draw_capsule(d, sh_x + 1, sh_y + 1, el_x + 1, el_y, 0.7, col_hi)
            return

        if is_side or is_front_diag or is_back_diag:
            el_x = sh_x + swing * 0.55
            el_y = sh_y + 6 - abs(swing) * 0.15
            wr_x = sh_x + swing * 1.05 + (2 if state == "run" else 0)
            wr_y = sh_y + 11 - max(0, swing * 0.35)
        else:
            el_x = sh_x + (1 if sh_x > cx else -1)
            el_y = sh_y + 6 + swing * 0.25
            wr_x = sh_x + (2 if sh_x > cx else -2)
            wr_y = sh_y + 12 + swing * 0.42
        draw_capsule(d, sh_x, sh_y, el_x, el_y, 2.0, col_main)
        draw_capsule(d, el_x, el_y, wr_x, wr_y, 1.8, col_main)
        draw_capsule(d, sh_x, sh_y + 1, el_x, el_y, 0.7, col_hi)
        # Hand
        d.ellipse((round(wr_x - 1.5), round(wr_y - 1.5), round(wr_x + 1.5), round(wr_y + 1.5)), fill=P_SKIN_MID)
        d.point((round(wr_x), round(wr_y - 1)), fill=P_SKIN_HI)

    # ------------------------------------------------------------------
    # Helpers for explicit attack poses (punches & back kick)
    # ------------------------------------------------------------------
    def draw_custom_arm(sh_x, sh_y, el_x, el_y, wr_x, wr_y, is_far=False, fist_glow=False):
        col_main = P_UNI_DARK if is_far else P_UNI_MID
        col_hi = P_UNI_MID if is_far else P_UNI_HI
        draw_capsule(d, sh_x, sh_y, el_x, el_y, 2.1, col_main)
        draw_capsule(d, el_x, el_y, wr_x, wr_y, 1.9, col_main)
        draw_capsule(d, sh_x, sh_y + 1, el_x, el_y, 0.7, col_hi)
        r_fist = 2.1 if fist_glow else 1.7
        d.ellipse((round(wr_x - r_fist), round(wr_y - r_fist), round(wr_x + r_fist), round(wr_y + r_fist)), fill=P_SKIN_MID)
        d.point((round(wr_x), round(wr_y - 1)), fill=P_SKIN_HI)
        if fist_glow:
            d.ellipse((round(wr_x - 3), round(wr_y - 3), round(wr_x + 3), round(wr_y + 3)), outline=P_CYAN_HI)

    def draw_custom_leg(hip_x, hy, knee_x, knee_y, ankle_x, ankle_y, is_far=False, foot_glow=False):
        col_main = P_UNI_DARK if is_far else P_UNI_MID
        col_hi = P_UNI_MID if is_far else P_UNI_HI
        col_shoe = P_SHOE_DARK if is_far else P_SHOE_HI
        draw_capsule(d, hip_x, hy, knee_x, knee_y, 2.4, col_main)
        draw_capsule(d, knee_x, knee_y, ankle_x, ankle_y, 2.1, col_main)
        draw_capsule(d, hip_x - 1, hy + 1, knee_x - 1, knee_y - 1, 0.8, col_hi)
        d.ellipse((round(ankle_x - 2.5), round(ankle_y - 2.0), round(ankle_x + 2.5), round(ankle_y + 2.0)), fill=P_SHOE_DARK)
        d.point((round(ankle_x), round(ankle_y - 1)), fill=col_shoe)
        if foot_glow:
            d.ellipse((round(ankle_x - 4), round(ankle_y - 3), round(ankle_x + 4), round(ankle_y + 3)), outline=P_CYAN_HI)

    def get_attack_arm_pose(is_right_arm):
        # Returns (el_dx, el_dy, wr_dx, wr_dy, fist_glow) relative to shoulder
        arm_sign = 1.0 if is_right_arm else -1.0
        if pose_state == "hook1":
            if is_right_arm:
                if frame_idx == 0:
                    return (sx_dir * 6 - fx * 3, sy_dir * 6 - fy * 3 + 3, sx_dir * 10 - fx * 4, sy_dir * 10 - fy * 4 + 2, False)
                elif frame_idx == 1:
                    return (fx * 7 + sx_dir * 7, fy * 6 + sy_dir * 6 + 1, fx * 15 - sx_dir * 3, fy * 13 - sy_dir * 3 + 1, True)
                else:
                    return (fx * 6 + sx_dir * 2, fy * 5 + sy_dir * 2 + 2, fx * 10 - sx_dir * 7, fy * 9 - sy_dir * 7 + 2, False)
            else:
                return (-sx_dir * 3 + fx * 2, -sy_dir * 3 + fy * 2 + 5, -sx_dir * 2 + fx * 5, -sy_dir * 2 + fy * 4 + 6, False)
        elif pose_state == "hook2":
            if not is_right_arm:
                if frame_idx == 0:
                    return (-sx_dir * 6 - fx * 3, -sy_dir * 6 - fy * 3 + 3, -sx_dir * 10 - fx * 4, -sy_dir * 10 - fy * 4 + 2, False)
                elif frame_idx == 1:
                    return (fx * 7 - sx_dir * 7, fy * 6 - sy_dir * 6 + 1, fx * 15 + sx_dir * 3, fy * 13 + sy_dir * 3 + 1, True)
                else:
                    return (fx * 6 - sx_dir * 2, fy * 5 - sy_dir * 2 + 2, fx * 10 + sx_dir * 7, fy * 9 + sy_dir * 7 + 2, False)
            else:
                return (sx_dir * 3 + fx * 2, sy_dir * 3 + fy * 2 + 5, sx_dir * 2 + fx * 5, sy_dir * 2 + fy * 4 + 6, False)
        elif pose_state == "straight":
            if is_right_arm:
                if frame_idx == 0:
                    return (sx_dir * 3 - fx * 5, sy_dir * 3 - fy * 4 + 5, sx_dir * 2 - fx * 4, sy_dir * 2 - fy * 3 + 7, False)
                elif frame_idx == 1:
                    return (fx * 10, fy * 9 + 1, fx * 20, fy * 17 + 1, True)
                else:
                    return (fx * 6, fy * 5 + 3, fx * 11, fy * 9 + 4, False)
            else:
                if frame_idx == 0:
                    return (fx * 4 - sx_dir * 2, fy * 4 - sy_dir * 2 + 4, fx * 8 - sx_dir * 2, fy * 7 - sy_dir * 2 + 4, False)
                else:
                    return (-fx * 3 - sx_dir * 4, -fy * 3 - sy_dir * 3 + 5, -fx * 4 - sx_dir * 4, -fy * 4 - sy_dir * 3 + 7, False)
        elif state == "kick":
            # Guard fists tucked near chest/side away from the back-kick thrust
            if frame_idx in (0, 1, 2):
                return (arm_sign * sx_dir * 4 - fx * 4, arm_sign * sy_dir * 3 - fy * 3 + 2,
                        arm_sign * sx_dir * 6 - fx * 7, arm_sign * sy_dir * 5 - fy * 5 + 0, False)
            return (arm_sign * sx_dir * 5 + fx * 2, arm_sign * sy_dir * 4 + fy * 2 + 4,
                    arm_sign * sx_dir * 7 + fx * 4, arm_sign * sy_dir * 5 + fy * 3 + 5, False)
        return (0, 6, 0, 12, False)

    # ------------------------------------------------------------------
    # Draw Far Arm (behind torso in side/diag views)
    # ------------------------------------------------------------------
    if not is_attack:
        if is_side:
            draw_arm(hx + 2, torso_top_y + 2, arm_r_swing, is_far=True)
        elif is_front_diag:
            draw_arm(hx + 4, torso_top_y + 2, arm_r_swing, is_far=True, in_pocket=(state == "idle"))
        elif is_back_diag:
            draw_arm(hx + 4, torso_top_y + 2, arm_r_swing, is_far=True)
    else:
        if is_side or is_front_diag or is_back_diag:
            sh_x = hx + (2 if is_side else 4)
            sh_y = torso_top_y + 2
            el_dx, el_dy, wr_dx, wr_dy, glow = get_attack_arm_pose(is_right_arm=True)
            draw_custom_arm(sh_x, sh_y, sh_x + el_dx, sh_y + el_dy, sh_x + wr_dx, sh_y + wr_dy, is_far=True, fist_glow=glow)

    # ------------------------------------------------------------------
    # Draw Legs
    # ------------------------------------------------------------------
    if state == "kick" and frame_idx in (0, 1, 2):
        # Planted pivot standing leg
        draw_leg(hx - 2, hip_y, stride_l, is_far=True)
        # Spinning back-kick leg (Ushiro Geri)
        kh_x = hx + 2
        kh_y = hip_y
        if frame_idx == 0:
            # Pivot + tight high chambered knee (heel tucked ready to fire)
            draw_custom_leg(
                kh_x, kh_y,
                kh_x + fx * 3, kh_y + fy * 2 - 4,
                kh_x - fx * 3, kh_y - fy * 2 + 4,
                is_far=False, foot_glow=False,
            )
        elif frame_idx == 1:
            # Explosive straight back-kick thrust with Limitless cursed-energy heel burst
            heel_x = kh_x + fx * 23
            heel_y = kh_y + fy * 18 - 6
            draw_custom_leg(
                kh_x, kh_y,
                kh_x + fx * 12, kh_y + fy * 9 - 4,
                heel_x, heel_y,
                is_far=False, foot_glow=True,
            )
            # Crisp anime impact speed lines & cursed energy flare at heel
            d.ellipse((heel_x - 5, heel_y - 5, heel_x + 5, heel_y + 5), outline=P_CYAN_MID)
            d.line((heel_x - fx * 7, heel_y - fy * 5 - 3, heel_x + fx * 3, heel_y + fy * 2 - 3), fill=P_CYAN_HI)
            d.line((heel_x - fx * 7, heel_y - fy * 5 + 3, heel_x + fx * 3, heel_y + fy * 2 + 3), fill=P_CYAN_HI)
        else:
            # High-power extension hold / recoil with lingering energy
            heel_x = kh_x + fx * 19
            heel_y = kh_y + fy * 15 - 5
            draw_custom_leg(
                kh_x, kh_y,
                kh_x + fx * 10, kh_y + fy * 8 - 3,
                heel_x, heel_y,
                is_far=False, foot_glow=True,
            )
    elif is_front or is_back:
        draw_leg(cx - 3, hip_y, stride_l, is_far=False)
        draw_leg(cx + 3, hip_y, stride_r, is_far=False)
    elif is_side:
        draw_leg(hx + 1, hip_y, stride_r, is_far=True)
        draw_leg(hx - 1, hip_y, stride_l, is_far=False)
    else:  # SE / NE
        draw_leg(hx + 2, hip_y, stride_r, is_far=True)
        draw_leg(hx - 2, hip_y, stride_l, is_far=False)

    # ------------------------------------------------------------------
    # Draw Torso (Jujutsu Tech High-Collar Dark Navy Uniform)
    # ------------------------------------------------------------------
    tx = hx
    if is_side:
        tw = 5
    elif is_front_diag or is_back_diag:
        tw = 6
    else:
        tw = 7

    # Jacket body polygon (slightly tapered anime waist + flared jacket hem)
    body_pts = [
        (tx - tw, torso_top_y + 1),
        (tx + tw, torso_top_y + 1),
        (tx + tw - 1, hip_y - 2),
        (tx + tw + 1, hip_y + 4),
        (tx - tw - 1, hip_y + 4),
        (tx - tw + 1, hip_y - 2),
    ]
    d.polygon(body_pts, fill=P_UNI_MID)

    # Anime cel-shading folds on uniform
    d.polygon([
        (tx, torso_top_y + 2),
        (tx + tw, torso_top_y + 1),
        (tx + tw + 1, hip_y + 4),
        (tx + 1, hip_y + 4),
    ], fill=P_UNI_DARK)
    # Highlight left shoulder & chest plane
    d.polygon([
        (tx - tw + 1, torso_top_y + 2),
        (tx - 1, torso_top_y + 2),
        (tx - 2, hip_y - 2),
        (tx - tw + 1, hip_y - 1),
    ], fill=P_UNI_HI)

    # Jacket front button placket & split hem (front & front-diag)
    if is_front:
        d.line((tx, torso_top_y + 2, tx, hip_y + 3), fill=P_UNI_DEEP)
        d.line((tx - 1, torso_top_y + 3, tx - 1, hip_y + 1), fill=P_UNI_TRIM)
        d.point((tx, hip_y + 4), fill=(0, 0, 0, 0))  # center hem split
    elif is_front_diag:
        d.line((tx + 2, torso_top_y + 2, tx + 2, hip_y + 3), fill=P_UNI_DEEP)
        d.line((tx + 1, torso_top_y + 3, tx + 1, hip_y + 1), fill=P_UNI_TRIM)
    elif is_back or is_back_diag:
        # Back center seam & shoulder blades shading
        seam_x = tx if is_back else tx - 1
        d.line((seam_x, torso_top_y + 2, seam_x, hip_y + 3), fill=P_UNI_DEEP)
        d.line((tx - tw + 2, torso_top_y + 4, tx + tw - 2, torso_top_y + 4), fill=P_UNI_HI)

    # Signature tall Jujutsu High Collar
    collar_w = 4 if is_side else 5
    d.rectangle((tx - collar_w, torso_top_y - 4, tx + collar_w, torso_top_y + 2), fill=P_UNI_DARK)
    d.rectangle((tx - collar_w + 1, torso_top_y - 3, tx + collar_w - 2, torso_top_y + 1), fill=P_UNI_MID)
    d.line((tx - collar_w + 1, torso_top_y - 4, tx + collar_w - 1, torso_top_y - 4), fill=P_UNI_TRIM)

    # ------------------------------------------------------------------
    # Draw Near Arm (in front of torso)
    # ------------------------------------------------------------------
    if not is_attack:
        if is_front:
            if state == "idle":
                draw_arm(tx - 7, torso_top_y + 2, 0, is_far=False, raised_sign=True)
                draw_arm(tx + 7, torso_top_y + 2, 0, is_far=False, in_pocket=True)
            else:
                draw_arm(tx - 7, torso_top_y + 2, arm_l_swing, is_far=False)
                draw_arm(tx + 7, torso_top_y + 2, arm_r_swing, is_far=False)
        elif is_back:
            draw_arm(tx - 7, torso_top_y + 2, arm_l_swing, is_far=False)
            draw_arm(tx + 7, torso_top_y + 2, arm_r_swing, is_far=False)
        elif is_front_diag:
            if state == "idle":
                draw_arm(tx - 5, torso_top_y + 2, 0, is_far=False, raised_sign=True)
            else:
                draw_arm(tx - 5, torso_top_y + 2, arm_l_swing, is_far=False)
        elif is_side:
            draw_arm(tx - 2, torso_top_y + 2, arm_l_swing, is_far=False)
        elif is_back_diag:
            draw_arm(tx - 5, torso_top_y + 2, arm_l_swing, is_far=False)
    else:
        if is_front or is_back:
            # In front (S): tx - 7 is character's right arm, tx + 7 is character's left arm
            # In back (N): tx + 7 is character's right arm, tx - 7 is character's left arm
            r_sh_x = (tx - 7) if is_front else (tx + 7)
            l_sh_x = (tx + 7) if is_front else (tx - 7)
            sh_y = torso_top_y + 2
            el_dx, el_dy, wr_dx, wr_dy, glow = get_attack_arm_pose(is_right_arm=True)
            draw_custom_arm(r_sh_x, sh_y, r_sh_x + el_dx, sh_y + el_dy, r_sh_x + wr_dx, sh_y + wr_dy, is_far=False, fist_glow=glow)
            el_dx2, el_dy2, wr_dx2, wr_dy2, glow2 = get_attack_arm_pose(is_right_arm=False)
            draw_custom_arm(l_sh_x, sh_y, l_sh_x + el_dx2, sh_y + el_dy2, l_sh_x + wr_dx2, sh_y + wr_dy2, is_far=False, fist_glow=glow2)
        else:
            sh_x = (tx - 2) if is_side else (tx - 5)
            sh_y = torso_top_y + 2
            el_dx, el_dy, wr_dx, wr_dy, glow = get_attack_arm_pose(is_right_arm=False)
            draw_custom_arm(sh_x, sh_y, sh_x + el_dx, sh_y + el_dy, sh_x + wr_dx, sh_y + wr_dy, is_far=False, fist_glow=glow)

    # ------------------------------------------------------------------
    # Draw Head + Black Blindfold + Iconic White Spiky Gojo Hair
    # ------------------------------------------------------------------
    hy = head_y
    # Face / jaw base
    if is_front:
        d.ellipse((hx - 6, hy - 5, hx + 6, hy + 6), fill=P_SKIN_MID)
        d.polygon([(hx - 5, hy + 1), (hx + 5, hy + 1), (hx + 3, hy + 5), (hx, hy + 6), (hx - 3, hy + 5)], fill=P_SKIN_HI)
        # Chin shadow
        d.line((hx - 2, hy + 5, hx + 2, hy + 5), fill=P_SKIN_SH)
        # Black blindfold wrapping across eyes
        d.rectangle((hx - 6, hy - 3, hx + 6, hy + 2), fill=P_BLIND_DARK)
        d.line((hx - 5, hy - 2, hx + 4, hy - 2), fill=P_BLIND_HI)
        d.line((hx - 4, hy + 1, hx + 4, hy + 1), fill=P_UNI_DEEP)
    elif is_front_diag:
        d.ellipse((hx - 5, hy - 5, hx + 6, hy + 6), fill=P_SKIN_MID)
        d.polygon([(hx - 3, hy + 1), (hx + 5, hy + 1), (hx + 4, hy + 5), (hx + 1, hy + 6), (hx - 2, hy + 5)], fill=P_SKIN_HI)
        d.point((hx + 5, hy + 3), fill=P_SKIN_HI)  # subtle anime nose/cheek edge
        d.line((hx - 1, hy + 5, hx + 3, hy + 5), fill=P_SKIN_SH)
        # Blindfold angled 3/4
        d.rectangle((hx - 6, hy - 3, hx + 6, hy + 2), fill=P_BLIND_DARK)
        d.line((hx - 4, hy - 2, hx + 5, hy - 2), fill=P_BLIND_HI)
    elif is_side:
        # Clean anime side profile facing right (+X)
        d.ellipse((hx - 5, hy - 5, hx + 5, hy + 6), fill=P_SKIN_MID)
        d.polygon([(hx, hy), (hx + 6, hy + 2), (hx + 4, hy + 6), (hx - 1, hy + 6)], fill=P_SKIN_HI)
        d.line((hx, hy + 5, hx + 3, hy + 5), fill=P_SKIN_SH)
        # Blindfold band wrapping around head
        d.rectangle((hx - 5, hy - 3, hx + 6, hy + 2), fill=P_BLIND_DARK)
        d.line((hx - 3, hy - 2, hx + 5, hy - 2), fill=P_BLIND_HI)
    elif is_back_diag:
        # Small peek of ear/cheek on right, mostly hair + blindfold wrap
        d.ellipse((hx - 6, hy - 5, hx + 6, hy + 5), fill=P_HAIR_SH)
        d.rectangle((hx + 3, hy + 1, hx + 5, hy + 4), fill=P_SKIN_MID)
        d.rectangle((hx - 5, hy - 2, hx + 6, hy + 2), fill=P_BLIND_DARK)
    else:  # Back (N)
        d.ellipse((hx - 6, hy - 5, hx + 6, hy + 5), fill=P_HAIR_SH)
        # Slight neck/blindfold band peek under hair
        d.rectangle((hx - 5, hy, hx + 5, hy + 3), fill=P_BLIND_DARK)

    # Iconic Gojo Spiky White Hair Crown (layered spikes with white/silver/lavender cel shading)
    hby = hy + hair_bob
    # Back hair volume (for N / NE / side)
    if is_back or is_back_diag:
        d.ellipse((hx - 7, hby - 7, hx + 7, hby + 3), fill=P_HAIR_MID)
        # Lower nape hair tufts
        for sx in (-5, -2, 1, 4):
            d.polygon([(hx + sx - 1, hby + 1), (hx + sx + 2, hby + 1), (hx + sx, hby + 5)], fill=P_HAIR_SH)
        d.polygon([(hx - 3, hby + 2), (hx + 3, hby + 2), (hx, hby + 5)], fill=P_HAIR_DEEP)
    elif is_side:
        # Back of head hair sweep
        d.polygon([
            (hx - 7, hby - 5), (hx + 1, hby - 6),
            (hx - 2, hby + 4), (hx - 7, hby + 2), (hx - 9, hby - 2)
        ], fill=P_HAIR_SH)

    # Base hair dome above blindfold
    d.ellipse((hx - 7, hby - 8, hx + 7, hby - 1), fill=P_HAIR_MID)

    # Signature radial spiky anime hair tufts (7 sharp white spikes sweeping up & out!)
    if is_side:
        spikes = [
            [(hx - 8, hby - 2), (hx - 12, hby - 7), (hx - 5, hby - 6)],
            [(hx - 7, hby - 5), (hx - 10, hby - 12), (hx - 2, hby - 8)],
            [(hx - 4, hby - 7), (hx - 5, hby - 15), (hx + 1, hby - 9)],
            [(hx - 1, hby - 7), (hx + 2, hby - 15), (hx + 4, hby - 8)],
            [(hx + 2, hby - 6), (hx + 8, hby - 12), (hx + 6, hby - 5)],
            [(hx + 4, hby - 4), (hx + 9, hby - 6), (hx + 6, hby - 2)],
        ]
    else:
        spikes = [
            [(hx - 7, hby - 2), (hx - 11, hby - 7), (hx - 5, hby - 6)],
            [(hx - 6, hby - 5), (hx - 9, hby - 13), (hx - 3, hby - 8)],
            [(hx - 4, hby - 7), (hx - 4, hby - 15), (hx, hby - 9)],
            [(hx - 2, hby - 8), (hx + 1, hby - 16), (hx + 3, hby - 9)],
            [(hx + 1, hby - 7), (hx + 6, hby - 14), (hx + 5, hby - 7)],
            [(hx + 4, hby - 5), (hx + 10, hby - 10), (hx + 6, hby - 4)],
            [(hx + 5, hby - 3), (hx + 10, hby - 5), (hx + 6, hby - 1)],
        ]

    # Shadow layer of spikes
    for sp in spikes:
        shifted = [(x, y + 2) for x, y in sp]
        d.polygon(shifted, fill=P_HAIR_SH)
    # Mid layer of spikes
    for sp in spikes:
        shifted = [(x, y + 1) for x, y in sp]
        d.polygon(shifted, fill=P_HAIR_MID)
    # Bright crisp white top highlights on spikes
    for sp in spikes:
        d.polygon(sp, fill=P_HAIR_HI)

    # Small spiky bangs over blindfold edge (front & diag)
    if is_front or is_front_diag:
        for bx in (-4, -1, 2, 4):
            d.polygon([(hx + bx - 1, hby - 4), (hx + bx + 1, hby - 4), (hx + bx, hby - 1)], fill=P_HAIR_HI)

    # Add crisp 1px dark anime outline around Gojo!
    canvas = add_pixel_outline(canvas, P_OUTLINE)

    # Limitless Cyan Speed Energy Aura during Dash state!
    if state == "dash":
        d2 = ImageDraw.Draw(canvas)
        # Electric cyan rim sparkles & speed lines trailing behind
        for sy, slen in [(18, 12), (26, 16), (35, 14), (44, 10)]:
            sx = hx - 16 - (frame_idx * 2)
            d2.line((max(2, sx), sy, max(2, sx + slen), sy), fill=P_CYAN_MID)
            d2.line((max(2, sx + 4), sy, max(2, sx + slen), sy), fill=P_CYAN_HI)
        # Small cyan limitless sparks
        for px, py in [(hx - 10, 14), (hx + 10, 22), (hx - 12, 42), (hx + 9, 48)]:
            d2.point((px, py), fill=P_CYAN_HI)
            d2.point((px + 1, py), fill=P_CYAN_MID)

    if mirror:
        canvas = canvas.transpose(Image.Transpose.FLIP_LEFT_RIGHT)

    return canvas


def build_gojo_spritesheets():
    # 8 rows: 0=S, 1=SE, 2=E, 3=NE, 4=N, 5=NW, 6=W, 7=SW
    specs = [
        ("gojo_idle.png", "idle", 4),
        ("gojo_run.png", "run", 6),
        ("gojo_dash.png", "dash", 2),
        ("gojo_attack_hook1.png", "hook1", 3),
        ("gojo_attack_hook2.png", "hook2", 3),
        ("gojo_attack_straight.png", "straight", 3),
        ("gojo_attack_kick.png", "kick", 4),
    ]
    for fname, state, n_frames in specs:
        sheet = Image.new("RGBA", (n_frames * 64, 8 * 64), (0, 0, 0, 0))
        for dir_idx in range(8):
            for f in range(n_frames):
                frame = draw_gojo_frame(dir_idx, state, f)
                sheet.paste(frame, (f * 64, dir_idx * 64))
        sheet.save(os.path.join(GOJO_DIR, fname))

    # HUD Portrait (48x48 zoomed Gojo head on dark anime cyber backdrop)
    port = Image.new("RGBA", (48, 48), (18, 17, 34, 255))
    pd = ImageDraw.Draw(port)
    # Subtle Limitless cyan diagonal stripes in portrait bg
    for k in range(-20, 60, 10):
        pd.line((k, 0, k + 24, 48), fill=(26, 36, 66, 255), width=2)
    idle0 = draw_gojo_frame(0, "idle", 0)
    # Crop head+collar region (14..50, 2..38 -> 36x36) and paste crisp
    crop = idle0.crop((14, 1, 50, 37)).resize((44, 44), Image.Resampling.NEAREST)
    port.paste(crop, (2, 4), crop)
    # Frame border
    pd.rectangle((0, 0, 47, 47), outline=P_CYAN_MID)
    pd.rectangle((1, 1, 46, 46), outline=P_OUTLINE)
    port.save(os.path.join(GOJO_DIR, "gojo_portrait.png"))

    # Limitless Cyan Aim Reticle (24x24 pixel art cursor)
    ret = Image.new("RGBA", (24, 24), (0, 0, 0, 0))
    rd = ImageDraw.Draw(ret)
    # Outer corner brackets
    c_out = P_OUTLINE
    c_in = P_CYAN_MID
    c_hi = P_CYAN_HI
    # Draw crisp pixel crosshair
    for (x0, y0, x1, y1) in [
        (11, 2, 12, 7), (11, 16, 12, 21),
        (2, 11, 7, 12), (16, 11, 21, 12),
    ]:
        rd.rectangle((x0 - 1, y0 - 1, x1 + 1, y1 + 1), fill=c_out)
        rd.rectangle((x0, y0, x1, y1), fill=c_in)
    rd.ellipse((8, 8, 15, 15), outline=c_in)
    rd.rectangle((11, 11, 12, 12), fill=c_hi)
    ret.save(os.path.join(VFX_DIR, "aim_reticle.png"))


if __name__ == "__main__":
    build_blender_props()
    build_shibuya_ground()
    build_gojo_spritesheets()
    print("ALL PIXEL ART ASSETS BUILT SUCCESSFULLY!")
