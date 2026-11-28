#!/usr/bin/env python3
"""Generate crisp Apple-style 120x120 (@2x) and 180x180 (@3x) PNG icons for S7 iOS apps."""
import math
import pathlib
import struct
import zlib

ROOT = pathlib.Path(__file__).resolve().parent.parent / "apps"


def clamp(v, lo=0.0, hi=1.0):
    return lo if v < lo else (hi if v > hi else v)


def mix(a, b, t):
    return a + (b - a) * clamp(t)


def mix_rgb(c1, c2, t):
    t = clamp(t)
    return (c1[0] + (c2[0] - c1[0]) * t,
            c1[1] + (c2[1] - c1[1]) * t,
            c1[2] + (c2[2] - c1[2]) * t)


def blend(bg, fg, alpha):
    a = clamp(alpha)
    return (bg[0] * (1.0 - a) + fg[0] * a,
            bg[1] * (1.0 - a) + fg[1] * a,
            bg[2] * (1.0 - a) + fg[2] * a)


def sd_segment(px, py, ax, ay, bx, by):
    vx, vy = bx - ax, by - ay
    wx, wy = px - ax, py - ay
    vv = vx * vx + vy * vy
    h = clamp((wx * vx + wy * vy) / vv) if vv > 0 else 0.0
    dx, dy = wx - vx * h, wy - vy * h
    return math.hypot(dx, dy)


def sd_circle(px, py, cx, cy, r):
    return math.hypot(px - cx, py - cy) - r


def sd_round_box(px, py, cx, cy, bx, by, r):
    qx = abs(px - cx) - bx + r
    qy = abs(py - cy) - by + r
    return math.hypot(max(qx, 0.0), max(qy, 0.0)) + min(max(qx, qy), 0.0) - r


def sd_arc(px, py, cx, cy, radius, thick, a0_deg, a1_deg):
    # Signed distance to circular arc centered at (cx, cy), angle in degrees (-180..180 from +x)
    dx, dy = px - cx, py - cy
    ang = math.degrees(math.atan2(dy, dx))
    # Map into continuous span covering a0..a1 (wrapping through +x or -x cleanly)
    mid = 0.5 * (a0_deg + a1_deg)
    half = 0.5 * (a1_deg - a0_deg)
    diff = (ang - mid + 180.0) % 360.0 - 180.0
    if abs(diff) <= half:
        return abs(math.hypot(dx, dy) - radius) - thick
    r0 = math.radians(a0_deg)
    r1 = math.radians(a1_deg)
    d0 = math.hypot(dx - radius * math.cos(r0), dy - radius * math.sin(r0))
    d1 = math.hypot(dx - radius * math.cos(r1), dy - radius * math.sin(r1))
    return min(d0, d1) - thick


def cov(sd, aa):
    return clamp(0.5 - sd / aa)


def draw_store(x, y, aa):
    # Rich Apple App Store gradient
    t = clamp((y + 1.0) * 0.5)
    bg = mix_rgb((31, 202, 255), (0, 112, 255), t * 1.15)
    if t > 0.5:
        bg = mix_rgb(bg, (0, 62, 204), (t - 0.5) * 1.8)
    # Soft top highlight
    g = math.exp(-((x) ** 2 + (y + 0.55) ** 2) * 1.8)
    bg = blend(bg, (165, 240, 255), g * 0.25)

    # Outer soft shadow beneath A strokes
    d1 = sd_segment(x, y, 0.0, -0.46, -0.35, 0.44) - 0.082
    d2 = sd_segment(x, y, 0.0, -0.46, 0.35, 0.44) - 0.082
    d3 = sd_segment(x, y, -0.48, 0.16, 0.48, 0.16) - 0.078
    d_all = min(d1, d2, d3)

    d_sh = min(
        sd_segment(x, y - 0.035, 0.0, -0.46, -0.35, 0.44) - 0.086,
        sd_segment(x, y - 0.035, 0.0, -0.46, 0.35, 0.44) - 0.086,
        sd_segment(x, y - 0.035, -0.48, 0.16, 0.48, 0.16) - 0.082,
    )
    bg = blend(bg, (0, 32, 110), cov(d_sh, aa * 2.2) * 0.28)

    # Crisp white easel strokes
    col = blend(bg, (255, 255, 255), cov(d_all, aa))

    # Subtle gold star accent at top-right (representing ★ curated apps)
    sx, sy = x - 0.50, y + 0.48
    ang = math.atan2(sy, sx)
    rad = math.hypot(sx, sy)
    star_r = 0.082 + 0.038 * math.cos(5.0 * (ang + math.pi * 0.5))
    d_star = rad - star_r
    col = blend(col, (255, 214, 52), cov(d_star, aa))
    return col


def draw_control(x, y, aa):
    # Sleek Apple brushed titanium/graphite dial
    t = clamp((y + 1.0) * 0.5)
    bg = mix_rgb((64, 72, 86), (22, 26, 34), t)
    # Subtle radial studio spotlight
    r0 = math.hypot(x, y)
    bg = blend(bg, (96, 108, 128), math.exp(-r0 * r0 * 1.4) * 0.30)

    # Recessed outer bezel ring
    bezel = abs(r0 - 0.56) - 0.016
    bg = blend(bg, (130, 145, 168), cov(bezel, aa) * 0.45)

    # Background gauge track (135 deg bottom-left clockwise via top (-90) to 45 deg bottom-right -> -225 to +45)
    track = sd_arc(x, y, 0.0, 0.04, 0.44, 0.058, -225.0, 45.0)
    col = blend(bg, (16, 19, 25), cov(track, aa))

    # Colored thermal arc: cyan (-225..-90) -> emerald (-90..-20) -> warm orange (-20..45)
    ang_deg = math.degrees(math.atan2(y - 0.04, x))
    # Normalize relative to -225..+45: shift values > 90 left by 360
    a_norm = ang_deg - 360.0 if ang_deg > 90.0 else ang_deg
    arc_t = clamp((a_norm + 225.0) / 270.0)
    if arc_t < 0.55:
        arc_rgb = mix_rgb((40, 220, 255), (56, 224, 130), arc_t / 0.55)
    else:
        arc_rgb = mix_rgb((255, 196, 52), (255, 78, 58), (arc_t - 0.55) / 0.45)

    active_arc = sd_arc(x, y, 0.0, 0.04, 0.44, 0.042, -225.0, 45.0)
    col = blend(col, arc_rgb, cov(active_arc, aa))

    # Crisp white needle pointing towards 1:30 (-42 deg -> upper right)
    nx, ny = 0.34 * math.cos(math.radians(-42.0)), 0.04 + 0.34 * math.sin(math.radians(-42.0))
    needle = sd_segment(x, y, 0.0, 0.04, nx, ny) - 0.036
    needle_sh = sd_segment(x, y - 0.025, 0.0, 0.04, nx, ny) - 0.040
    col = blend(col, (0, 0, 0), cov(needle_sh, aa * 2.0) * 0.38)
    col = blend(col, (250, 252, 255), cov(needle, aa))

    # Center hub + metallic ring
    hub = sd_circle(x, y, 0.0, 0.04, 0.095)
    inner_dot = sd_circle(x, y, 0.0, 0.04, 0.042)
    col = blend(col, (235, 240, 248), cov(hub, aa))
    col = blend(col, (48, 195, 255), cov(inner_dot, aa))

    # Tiny iOS power/status pill below dial
    pill = sd_round_box(x, y, 0.0, 0.44, 0.14, 0.068, 0.068)
    pill_knob = sd_circle(x, y, 0.072, 0.44, 0.048)
    col = blend(col, (48, 209, 88), cov(pill, aa))
    col = blend(col, (255, 255, 255), cov(pill_knob, aa))
    return col


def draw_phone(x, y, aa):
    # Classic Apple emerald green gradient
    t = clamp((y + 1.0) * 0.5)
    bg = mix_rgb((96, 248, 118), (18, 188, 62), t)
    g = math.exp(-((x + 0.3) ** 2 + (y + 0.5) ** 2) * 1.5)
    bg = blend(bg, (180, 255, 190), g * 0.22)

    # Rotate coordinate space +45 deg around center so diagonal handset becomes symmetric vertical curve
    s = 0.70710678
    u = x * s - y * s
    v = x * s + y * s

    # Clean classic iOS telephone handset silhouette aligned in rotated frame (curve bows toward -u)
    spine = sd_arc(u, v, 0.34, 0.0, 0.58, 0.092, 136.0, 224.0)
    top_cap = sd_round_box(u, v, -0.05, -0.40, 0.13, 0.105, 0.055)
    bot_cap = sd_round_box(u, v, -0.05, 0.40, 0.13, 0.105, 0.055)
    handset = min(spine, top_cap, bot_cap)

    # Subtle drop shadow
    u_sh = x * s - (y - 0.03) * s
    v_sh = x * s + (y - 0.03) * s
    sh = min(
        sd_arc(u_sh, v_sh, 0.34, 0.0, 0.58, 0.096, 136.0, 224.0),
        sd_round_box(u_sh, v_sh, -0.05, -0.40, 0.135, 0.11, 0.055),
        sd_round_box(u_sh, v_sh, -0.05, 0.40, 0.135, 0.11, 0.055),
    )
    bg = blend(bg, (8, 92, 28), cov(sh, aa * 2.2) * 0.25)
    return blend(bg, (255, 255, 255), cov(handset, aa))


def draw_reddit(x, y, aa):
    # Vibrant Reddit coral-orange gradient
    t = clamp((y + 1.0) * 0.5)
    bg = mix_rgb((255, 114, 58), (226, 44, 18), t)
    bg = blend(bg, (255, 195, 130), math.exp(-((x) ** 2 + (y + 0.5) ** 2) * 1.6) * 0.22)

    # Clean white speech bubble / mascot head
    # Oval face (scaled ellipse approximation via round box + circles)
    head = sd_round_box(x, y, 0.0, 0.08, 0.48, 0.32, 0.31)
    ear_l = sd_circle(x, y, -0.44, -0.08, 0.115)
    ear_r = sd_circle(x, y, 0.44, -0.08, 0.115)
    stem1 = sd_segment(x, y, 0.0, -0.22, 0.09, -0.50) - 0.034
    stem2 = sd_segment(x, y, 0.09, -0.50, 0.29, -0.44) - 0.034
    bob = sd_circle(x, y, 0.32, -0.43, 0.082)
    shape = min(head, ear_l, ear_r, stem1, stem2, bob)

    # Subtle shadow under mascot
    head_sh = sd_round_box(x, y - 0.03, 0.0, 0.08, 0.49, 0.33, 0.31)
    col = blend(bg, (125, 18, 5), cov(head_sh, aa * 2.2) * 0.26)
    col = blend(col, (255, 255, 255), cov(shape, aa))

    # Eyes and friendly smile cutout in vivid orange-red
    eye_l = sd_circle(x, y, -0.17, 0.04, 0.068)
    eye_r = sd_circle(x, y, 0.17, 0.04, 0.068)
    smile = sd_arc(x, y, 0.0, 0.12, 0.19, 0.028, 30.0, 150.0)
    face_cut = min(eye_l, eye_r, smile)
    col = blend(col, (238, 64, 24), cov(face_cut, aa))
    return col


def encode_png(size, draw_fn):
    rows = bytearray()
    aa = 2.5 / size
    # 2x2 supersampling offsets inside each pixel
    sub = ((-0.25, -0.25), (0.25, -0.25), (-0.25, 0.25), (0.25, 0.25))
    inv_half = 2.0 / size
    for py in range(size):
        rows.append(0)
        for px in range(size):
            sr = sg = sb = 0.0
            for ox, oy in sub:
                nx = (px + 0.5 + ox) * inv_half - 1.0
                ny = (py + 0.5 + oy) * inv_half - 1.0
                r, g, b = draw_fn(nx, ny, aa)
                sr += r; sg += g; sb += b
            rows.append(int(clamp(sr * 0.25, 0.0, 255.0) + 0.5))
            rows.append(int(clamp(sg * 0.25, 0.0, 255.0) + 0.5))
            rows.append(int(clamp(sb * 0.25, 0.0, 255.0) + 0.5))

    def chunk(tag, data):
        return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", zlib.crc32(tag + data) & 0xffffffff)

    ihdr = struct.pack(">IIBBBBB", size, size, 8, 2, 0, 0, 0)
    idat = zlib.compress(bytes(rows), 9)
    return b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", ihdr) + chunk(b"IDAT", idat) + chunk(b"IEND", b"")


TARGETS = [
    ("hero-store", draw_store),
    ("hero-control", draw_control),
    ("hero-phone", draw_phone),
    ("hero-reddit", draw_reddit),
]


def main():
    for folder, fn in TARGETS:
        d = ROOT / folder
        for suffix, size in [("AppIcon60x60@2x.png", 120), ("AppIcon60x60@3x.png", 180)]:
            out = d / suffix
            png = encode_png(size, fn)
            out.write_bytes(png)
            print(f"[OK] {folder}/{suffix}: {size}x{size}, {len(png)} bytes")


if __name__ == "__main__":
    main()
