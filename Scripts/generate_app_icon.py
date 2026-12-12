#!/usr/bin/env python3
"""Generate the Trallet app icon masters from one shared vector geometry.

This script is the editable master design for the Trallet app icon
("Pinpoint Wallet": a travel wallet whose flap clasp is a location pin).
It renders the three 1024x1024 PNG masters required by the iOS 18 single-size
AppIcon asset catalog (Any / Dark / Tinted), writes the matching Contents.json,
and can emit a comparison/preview sheet plus an editable SVG of the default
icon. Standard library only; no third-party packages, no network access.

Usage (from the repository root):

    python3 Scripts/generate_app_icon.py
    python3 Scripts/generate_app_icon.py --sheet /tmp/trallet-appicon-preview.png
    python3 Scripts/generate_app_icon.py --clean --validate
    python3 Scripts/generate_app_icon.py --svg /tmp/trallet-appicon.svg

Each run also writes the launch symbols (SplashLogo.png light and
SplashLogo-Dark.png dark) into SplashScreenIcon.imageset from the same
geometry; the in-app SplashViewController shows them with the live wordmark.

Flags:
    --out DIR            app icon set directory to write into
                         (default: Trallet/Supporting Files/Assets.xcassets/AppIcon.appiconset)
    --sheet FILE         write a light/dark/tinted comparison sheet (PNG)
    --svg FILE           write an editable SVG of the default (light) master
    --tinted-transparent render the tinted master on a transparent background
                         (fallback if the system expects glyph-on-transparent)
    --clean              remove obsolete legacy numeric icon PNGs that
                         Contents.json no longer references
    --validate           run static asset validation; exits non-zero on failure

The operating system applies the icon mask, Liquid Glass and Home Screen
backgrounds; none of those effects are baked into the artwork.
"""

from __future__ import annotations

import argparse
import json
import math
import re
import struct
import sys
import zlib
from pathlib import Path

CANVAS = 1024

# ---------------------------------------------------------------------------
# Master design: one geometry shared by every appearance.
# Coordinates are pixels on the 1024x1024 canvas.
# ---------------------------------------------------------------------------
MASTER_GEOMETRY = {
    # Wallet body: rounded rectangle, horizontally and optically centred.
    "wallet": {"cx": 512.0, "cy": 515.0, "hw": 310.0, "hh": 235.0, "radius": 92.0},
    # Flap band: top portion of the wallet with a straight seam at its bottom.
    "flap": {"seam": 470.0},
    # Location-pin clasp: head circle centred on the seam plus tapered tail.
    "pin": {
        "cx": 512.0,
        "cy": 470.0,
        "radius": 122.0,
        "tail_half": 96.0,
        "base_y": 455.0,
        "tip_y": 690.0,
    },
}

# Icon-only palette. The app-wide color assets are not touched by this script.
# Light/dark terracotta values are sRGB encodings of the Display P3 accent
# (P3 #D6724C -> sRGB #E46A41, P3 #DD8B60 -> sRGB #EA8F55); see DESIGN.md.
# The tinted variant follows the platform convention: dark background with a
# light glyph, because iOS maps luminance onto the user's tint color (a light
# background would render as a washed-out pale square, unlike system icons).
MASTER_PALETTE = {
    "light": {
        "kind": "rgb",
        "background": (0xEC, 0xEB, 0xDB),   # BackgroundColor (sRGB brand canvas)
        "wallet": (0xE4, 0x6A, 0x41),       # AccentColor-derived terracotta
        "flap": (0xB4, 0x4E, 0x2A),         # deeper terracotta for flap depth
        "pin": (0xFF, 0xFF, 0xFF),          # white symbol: stays legible when the
                                            # system frosts/desaturates for Clear style
    },
    "dark": {
        "kind": "rgba",                     # transparent canvas: system dark background shows
        "background": None,
        "wallet": (0xEA, 0x8F, 0x55),
        "flap": (0xA9, 0x54, 0x33),
        "pin": (0x1E, 0x25, 0x21),          # BackgroundColor dark as the pin fill
    },
    "tinted": {
        "kind": "rgb",
        "background": (28, 28, 28),         # dark tinted background (platform convention)
        "wallet": (238, 238, 238),          # bright glyph, luminance-separated
        "flap": (178, 178, 178),
        "pin": (42, 42, 42),                # dark pin reads against the bright wallet
    },
}

APPEARANCE_FILES = {
    "light": "AppIcon-Light.png",
    "dark": "AppIcon-Dark.png",
    "tinted": "AppIcon-Tinted.png",
}

# Launch screen logo: the same master symbol without its background square,
# tight-cropped, for the SplashScreenIcon image set (light + dark).
SPLASH_IMAGESET = "SplashScreenIcon.imageset"
SPLASH_PADDING = 28
SPLASH_LEGACY_RE = re.compile(r"^Splash.*\.png$")
# Launch artwork: the Swift composer (Scripts/render_splash_assets.swift) draws
# the wordmark and writes Splash@1x..3x.png / SplashDark@1x..3x.png.
SPLASH_FILES = {"light": "SplashLogo.png", "dark": "SplashLogo-Dark.png"}

DEFAULT_OUTPUT = (
    Path(__file__).resolve().parent.parent
    / "Trallet/Supporting Files/Assets.xcassets/AppIcon.appiconset"
)

LEGACY_ICON_RE = re.compile(r"^[0-9]+\.png$")

TINT_SIMULATIONS = [
    ("orange", (255, 149, 0)),
    ("blue", (10, 132, 255)),
    ("green", (48, 209, 88)),
    ("purple", (191, 90, 242)),
    ("gray", (142, 142, 147)),
]

# Probe points used by --validate to prove compositing order and palette.
PROBES = {
    "background": (20, 20),
    "wallet": (270, 700),
    "flap": (250, 380),
    "pin_head": (512, 430),
    "pin_tail": (512, 640),
}


# ---------------------------------------------------------------------------
# Geometry
# ---------------------------------------------------------------------------
def _sd_round_rect(px, py, cx, cy, hw, hh, radius):
    """Signed distance to a rounded rectangle (negative inside)."""
    qx = abs(px - cx) - (hw - radius)
    qy = abs(py - cy) - (hh - radius)
    ax = qx if qx > 0.0 else 0.0
    ay = qy if qy > 0.0 else 0.0
    return math.hypot(ax, ay) + min(max(qx, qy), 0.0) - radius


def _sd_circle(px, py, cx, cy, radius):
    return math.hypot(px - cx, py - cy) - radius


def _pin_triangle():
    pin = MASTER_GEOMETRY["pin"]
    cx, half = pin["cx"], pin["tail_half"]
    base, tip = pin["base_y"], pin["tip_y"]
    return [(cx - half, base), (cx + half, base), (cx, tip)]


def _triangle_edges(points):
    """Outward unit normals for a triangle's three edges."""
    cx = sum(point[0] for point in points) / 3.0
    cy = sum(point[1] for point in points) / 3.0
    edges = []
    for index, (x1, y1) in enumerate(points):
        x2, y2 = points[(index + 1) % len(points)]
        dx, dy = x2 - x1, y2 - y1
        length = math.hypot(dx, dy)
        nx, ny = -dy / length, dx / length
        if nx * (cx - x1) + ny * (cy - y1) > 0.0:
            nx, ny = -nx, -ny
        edges.append((x1, y1, nx, ny))
    return edges


def _sd_triangle(px, py, edges):
    """Signed distance to a convex triangle (positive outside)."""
    return max(nx * (px - x1) + ny * (py - y1) for x1, y1, nx, ny in edges)


def _coverage(distance):
    """Antialiased pixel coverage from a signed distance in pixels."""
    if distance >= 0.5:
        return 0.0
    if distance <= -0.5:
        return 1.0
    return 0.5 - distance


# ---------------------------------------------------------------------------
# Rendering
# ---------------------------------------------------------------------------
def _render_layer_rgb(buf, bbox, sd_fn, color):
    x0, y0, x1, y1 = bbox
    for y in range(y0, y1):
        py = y + 0.5
        row = y * CANVAS * 3
        for x in range(x0, x1):
            coverage = _coverage(sd_fn(x + 0.5, py))
            if coverage <= 0.0:
                continue
            offset = row + x * 3
            inverse = 1.0 - coverage
            buf[offset] = int(color[0] * coverage + buf[offset] * inverse + 0.5)
            buf[offset + 1] = int(color[1] * coverage + buf[offset + 1] * inverse + 0.5)
            buf[offset + 2] = int(color[2] * coverage + buf[offset + 2] * inverse + 0.5)


def _render_layer_rgba(buf, bbox, sd_fn, color):
    x0, y0, x1, y1 = bbox
    for y in range(y0, y1):
        py = y + 0.5
        row = y * CANVAS * 4
        for x in range(x0, x1):
            coverage = _coverage(sd_fn(x + 0.5, py))
            if coverage <= 0.0:
                continue
            offset = row + x * 4
            dst_alpha = buf[offset + 3] / 255.0
            out_alpha = coverage + dst_alpha * (1.0 - coverage)
            if out_alpha <= 0.0:
                continue
            kept = dst_alpha * (1.0 - coverage)
            for channel in range(3):
                value = (color[channel] * coverage + buf[offset + channel] * kept) / out_alpha
                buf[offset + channel] = int(value + 0.5)
            buf[offset + 3] = int(out_alpha * 255.0 + 0.5)


def _layer_specs():
    """Shared geometry: wallet, flap and pin as (bbox, signed-distance) pairs."""
    wallet = MASTER_GEOMETRY["wallet"]
    flap = MASTER_GEOMETRY["flap"]
    pin = MASTER_GEOMETRY["pin"]

    wallet_sd = lambda px, py: _sd_round_rect(
        px, py, wallet["cx"], wallet["cy"], wallet["hw"], wallet["hh"], wallet["radius"]
    )
    flap_sd = lambda px, py: max(wallet_sd(px, py), py - flap["seam"])
    pin_edges = _triangle_edges(_pin_triangle())
    circle_sd = lambda px, py: _sd_circle(px, py, pin["cx"], pin["cy"], pin["radius"])
    pin_sd = lambda px, py: min(circle_sd(px, py), _sd_triangle(px, py, pin_edges))

    margin = 2
    wallet_bbox = (
        int(wallet["cx"] - wallet["hw"]) - margin,
        int(wallet["cy"] - wallet["hh"]) - margin,
        int(wallet["cx"] + wallet["hw"]) + margin + 1,
        int(wallet["cy"] + wallet["hh"]) + margin + 1,
    )
    return wallet, [
        (wallet_bbox, wallet_sd),
        ((wallet_bbox[0], wallet_bbox[1], wallet_bbox[2], int(flap["seam"]) + margin + 1), flap_sd),
        (
            (
                int(pin["cx"] - pin["radius"]) - margin,
                int(pin["cy"] - pin["radius"]) - margin,
                int(pin["cx"] + pin["radius"]) + margin + 1,
                int(pin["tip_y"]) + margin + 1,
            ),
            pin_sd,
        ),
    ]


def _render_layers(buf, channels, specs, colors):
    for (bbox, sd_fn), color in zip(specs, colors):
        if channels == 3:
            _render_layer_rgb(buf, bbox, sd_fn, color)
        else:
            _render_layer_rgba(buf, bbox, sd_fn, color)


def render_appearance(name, tinted_transparent=False):
    palette = dict(MASTER_PALETTE[name])
    if name == "tinted" and tinted_transparent:
        palette.update(kind="rgba", background=None)

    channels = 3 if palette["kind"] == "rgb" else 4
    buf = bytearray(CANVAS * CANVAS * channels)
    if palette["background"] is not None:
        buf[:] = bytes(palette["background"]) * (CANVAS * CANVAS)

    _, specs = _layer_specs()
    colors = [palette["wallet"], palette["flap"], palette["pin"]]
    _render_layers(buf, channels, specs, colors)
    return channels, buf


def _symbol_bounds():
    wallet = MASTER_GEOMETRY["wallet"]
    x0 = int(wallet["cx"] - wallet["hw"]) - SPLASH_PADDING
    y0 = int(wallet["cy"] - wallet["hh"]) - SPLASH_PADDING
    x1 = int(wallet["cx"] + wallet["hw"]) + SPLASH_PADDING + 1
    y1 = int(wallet["cy"] + wallet["hh"]) + SPLASH_PADDING + 1
    return x0, y0, x1, y1


def crop_rgba(buf, x0, y0, x1, y1):
    rows = []
    for y in range(y0, y1):
        start = (y * CANVAS + x0) * 4
        rows.append(buf[start:start + (x1 - x0) * 4])
    return b"".join(rows)


def render_symbol(name):
    """Transparent, tight-cropped master symbol for the launch screen assets."""
    if name not in ("light", "dark"):
        raise ValueError("splash artwork supports light and dark only")
    palette = MASTER_PALETTE[name]
    buf = bytearray(CANVAS * CANVAS * 4)
    _, specs = _layer_specs()
    colors = [palette["wallet"], palette["flap"], palette["pin"]]
    _render_layers(buf, 4, specs, colors)
    x0, y0, x1, y1 = _symbol_bounds()
    return x1 - x0, y1 - y0, crop_rgba(buf, x0, y0, x1, y1)


def write_splash_imageset(out_dir):
    """Write the transparent launch symbols (light/dark) and their Contents.json."""
    imageset = out_dir.parent / SPLASH_IMAGESET
    imageset.mkdir(parents=True, exist_ok=True)
    for name, filename in SPLASH_FILES.items():
        width, height, buf = render_symbol(name)
        (imageset / filename).write_bytes(encode_png(width, height, 4, buf))
    contents = {
        "images": [
            {"filename": SPLASH_FILES["light"], "idiom": "universal"},
            {
                "appearances": [{"appearance": "luminosity", "value": "dark"}],
                "filename": SPLASH_FILES["dark"],
                "idiom": "universal",
            },
        ],
        "info": {"author": "xcode", "version": 1},
    }
    (imageset / "Contents.json").write_text(json.dumps(contents, indent=2) + "\n", encoding="utf-8")
    return imageset


# ---------------------------------------------------------------------------
# PNG encode / decode (8-bit, non-interlaced, RGB/RGBA/gray+alpha)
# ---------------------------------------------------------------------------
def _chunk(tag, payload):
    return (
        struct.pack(">I", len(payload))
        + tag
        + payload
        + struct.pack(">I", zlib.crc32(tag + payload) & 0xFFFFFFFF)
    )


def encode_png(width, height, channels, buf):
    color_type = 2 if channels == 3 else 6
    stride = width * channels
    raw = bytearray()
    for y in range(height):
        raw.append(0)
        raw += buf[y * stride:(y + 1) * stride]
    ihdr = struct.pack(">IIBBBBB", width, height, 8, color_type, 0, 0, 0)
    return (
        b"\x89PNG\r\n\x1a\n"
        + _chunk(b"IHDR", ihdr)
        + _chunk(b"sRGB", b"\x00")
        + _chunk(b"gAMA", struct.pack(">I", 45455))
        + _chunk(b"IDAT", zlib.compress(bytes(raw), 9))
        + _chunk(b"IEND", b"")
    )


def decode_png(data):
    if data[:8] != b"\x89PNG\r\n\x1a\n":
        raise ValueError("not a PNG file")
    position = 8
    idat = bytearray()
    header = None
    while position < len(data):
        (length,) = struct.unpack(">I", data[position:position + 4])
        tag = data[position + 4:position + 8]
        payload = data[position + 8:position + 8 + length]
        position += 12 + length
        if tag == b"IHDR":
            header = struct.unpack(">IIBBBBB", payload)
        elif tag == b"IDAT":
            idat += payload
        elif tag == b"IEND":
            break
    if header is None:
        raise ValueError("missing IHDR")
    width, height, depth, color_type, _, _, interlace = header
    if depth != 8 or interlace != 0 or color_type not in (2, 4, 6):
        raise ValueError("unsupported PNG format")
    channels = {2: 3, 4: 2, 6: 4}[color_type]
    stride = width * channels
    raw = zlib.decompress(bytes(idat))
    out = bytearray(width * height * channels)
    previous = bytearray(stride)
    offset = 0
    for y in range(height):
        filter_type = raw[offset]
        offset += 1
        line = bytearray(raw[offset:offset + stride])
        offset += stride
        if filter_type == 1:
            for i in range(channels, stride):
                line[i] = (line[i] + line[i - channels]) & 0xFF
        elif filter_type == 2:
            for i in range(stride):
                line[i] = (line[i] + previous[i]) & 0xFF
        elif filter_type == 3:
            for i in range(stride):
                left = line[i - channels] if i >= channels else 0
                line[i] = (line[i] + ((left + previous[i]) >> 1)) & 0xFF
        elif filter_type == 4:
            for i in range(stride):
                left = line[i - channels] if i >= channels else 0
                up = previous[i]
                up_left = previous[i - channels] if i >= channels else 0
                estimate = left + up - up_left
                pa, pb, pc = abs(estimate - left), abs(estimate - up), abs(estimate - up_left)
                predictor = left if (pa <= pb and pa <= pc) else (up if pb <= pc else up_left)
                line[i] = (line[i] + predictor) & 0xFF
        elif filter_type != 0:
            raise ValueError("unsupported PNG filter type %d" % filter_type)
        out[y * stride:(y + 1) * stride] = line
        previous = line
    return width, height, color_type, out


# ---------------------------------------------------------------------------
# Preview sheet composition
# ---------------------------------------------------------------------------
def resize_box(src, width, height, channels, size):
    """Box-filter downsample to a size x size image."""
    out = bytearray(size * size * channels)
    for oy in range(size):
        y0 = oy * height // size
        y1 = max(y0 + 1, (oy + 1) * height // size)
        for ox in range(size):
            x0 = ox * width // size
            x1 = max(x0 + 1, (ox + 1) * width // size)
            count = (y1 - y0) * (x1 - x0)
            acc = [0] * channels
            for y in range(y0, y1):
                base = (y * width + x0) * channels
                for x in range(x1 - x0):
                    point = base + x * channels
                    for channel in range(channels):
                        acc[channel] += src[point + channel]
            target = (oy * size + ox) * channels
            for channel in range(channels):
                out[target + channel] = (acc[channel] + count // 2) // count
    return out


def to_rgba(buf, channels):
    if channels == 4:
        return bytearray(buf)
    count = len(buf) // 3
    out = bytearray(count * 4)
    for index in range(count):
        out[index * 4:index * 4 + 3] = buf[index * 3:index * 3 + 3]
        out[index * 4 + 3] = 255
    return out


def _apply_tint(src, size, tint):
    """Simulate system tinting: grayscale luminance scaled toward the tint hue."""
    out = bytearray(size * size * 3)
    for index in range(size * size):
        src_offset = index * 3
        luminance = src[src_offset] / 255.0
        factor = 0.25 + 0.75 * luminance
        out[index * 3] = int(tint[0] * factor + 0.5)
        out[index * 3 + 1] = int(tint[1] * factor + 0.5)
        out[index * 3 + 2] = int(tint[2] * factor + 0.5)
    return out


def fill_rect(dst, dst_width, x, y, width, height, color):
    row = bytes(color) * width
    for yy in range(y, y + height):
        offset = (yy * dst_width + x) * 3
        dst[offset:offset + width * 3] = row


def blit_rgba(dst, dst_width, x, y, src, size, masked=False):
    radius = size * 0.2237  # approximately the iOS icon mask corner radius
    half = size / 2.0
    for sy in range(size):
        for sx in range(size):
            src_offset = (sy * size + sx) * 4
            alpha = src[src_offset + 3]
            if masked:
                coverage = _coverage(
                    _sd_round_rect(sx + 0.5, sy + 0.5, half, half, half, half, radius)
                )
                alpha = int(alpha * coverage + 0.5)
            if alpha == 0:
                continue
            dst_offset = ((y + sy) * dst_width + (x + sx)) * 3
            if alpha == 255:
                dst[dst_offset:dst_offset + 3] = src[src_offset:src_offset + 3]
            else:
                strength = alpha / 255.0
                inverse = 1.0 - strength
                for channel in range(3):
                    dst[dst_offset + channel] = int(
                        src[src_offset + channel] * strength
                        + dst[dst_offset + channel] * inverse + 0.5
                    )


# ---------------------------------------------------------------------------
# SVG export of the default master
# ---------------------------------------------------------------------------
def write_svg(path):
    wallet = MASTER_GEOMETRY["wallet"]
    flap = MASTER_GEOMETRY["flap"]
    pin = MASTER_GEOMETRY["pin"]
    palette = MASTER_PALETTE["light"]

    def hex_color(rgb):
        return "#%02X%02X%02X" % rgb

    x0 = wallet["cx"] - wallet["hw"]
    x1 = wallet["cx"] + wallet["hw"]
    y0 = wallet["cy"] - wallet["hh"]
    y1 = wallet["cy"] + wallet["hh"]
    radius = wallet["radius"]
    seam = flap["seam"]
    triangle = _pin_triangle()
    points = " ".join("%.0f,%.0f" % (x, y) for x, y in triangle)
    svg = (
        '<svg xmlns="http://www.w3.org/2000/svg" width="1024" height="1024" '
        'viewBox="0 0 1024 1024">\n'
        '  <rect width="1024" height="1024" fill="%s"/>\n'
        '  <rect x="%.0f" y="%.0f" width="%.0f" height="%.0f" rx="%.0f" fill="%s"/>\n'
        '  <path d="M%.0f %.0f V%.0f A%.0f %.0f 0 0 1 %.0f %.0f H%.0f '
        'A%.0f %.0f 0 0 1 %.0f %.0f V%.0f Z" fill="%s"/>\n'
        '  <circle cx="%.0f" cy="%.0f" r="%.0f" fill="%s"/>\n'
        '  <polygon points="%s" fill="%s"/>\n'
        "</svg>\n"
    ) % (
        hex_color(palette["background"]),
        x0, y0, x1 - x0, y1 - y0, radius, hex_color(palette["wallet"]),
        x0, seam, y0 + radius, radius, radius, x0 + radius, y0,
        x1 - radius, radius, radius, x1, y0 + radius, seam,
        hex_color(palette["flap"]),
        pin["cx"], pin["cy"], pin["radius"], hex_color(palette["pin"]),
        points, hex_color(palette["pin"]),
    )
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(svg, encoding="utf-8")


# ---------------------------------------------------------------------------
# Asset catalog integration
# ---------------------------------------------------------------------------
def write_contents(out_dir):
    images = [
        {
            "filename": APPEARANCE_FILES["light"],
            "idiom": "universal",
            "platform": "ios",
            "size": "1024x1024",
        },
        {
            "appearances": [{"appearance": "luminosity", "value": "dark"}],
            "filename": APPEARANCE_FILES["dark"],
            "idiom": "universal",
            "platform": "ios",
            "size": "1024x1024",
        },
        {
            "appearances": [{"appearance": "luminosity", "value": "tinted"}],
            "filename": APPEARANCE_FILES["tinted"],
            "idiom": "universal",
            "platform": "ios",
            "size": "1024x1024",
        },
    ]
    payload = {"images": images, "info": {"author": "xcode", "version": 1}}
    (out_dir / "Contents.json").write_text(
        json.dumps(payload, indent=2) + "\n", encoding="utf-8"
    )


def clean_legacy(out_dir):
    contents_path = out_dir / "Contents.json"
    contents = json.loads(contents_path.read_text(encoding="utf-8"))
    referenced = {image.get("filename") for image in contents.get("images", [])}
    removed = []
    for path in sorted(out_dir.iterdir()):
        if LEGACY_ICON_RE.match(path.name) and path.name not in referenced:
            path.unlink()
            removed.append(path.name)

    splash_dir = out_dir.parent / SPLASH_IMAGESET
    splash_contents = splash_dir / "Contents.json"
    if splash_contents.exists():
        splash = json.loads(splash_contents.read_text(encoding="utf-8"))
        splash_referenced = {image.get("filename") for image in splash.get("images", [])}
        for path in sorted(splash_dir.iterdir()):
            if SPLASH_LEGACY_RE.match(path.name) and path.name not in splash_referenced:
                path.unlink()
                removed.append("%s/%s" % (SPLASH_IMAGESET, path.name))
    return removed


# ---------------------------------------------------------------------------
# Validation
# ---------------------------------------------------------------------------
def _pixel(pixels, channels, x, y):
    offset = (y * CANVAS + x) * channels
    return tuple(pixels[offset:offset + channels])


def validate(out_dir, tinted_transparent=False):
    problems = []
    expected_kinds = {
        "light": "rgb",
        "dark": "rgba",
        "tinted": "rgba" if tinted_transparent else "rgb",
    }
    rendered = {}

    for name, filename in APPEARANCE_FILES.items():
        path = out_dir / filename
        if not path.exists():
            problems.append("missing master: %s" % filename)
            continue
        data = path.read_bytes()
        if not data:
            problems.append("empty file: %s" % filename)
            continue
        try:
            width, height, color_type, pixels = decode_png(data)
        except ValueError as exc:
            problems.append("%s does not decode: %s" % (filename, exc))
            continue
        channels = 3 if color_type == 2 else 4
        rendered[name] = (channels, pixels)
        if (width, height) != (CANVAS, CANVAS):
            problems.append("%s is %dx%d, expected %dx%d" % (filename, width, height, CANVAS, CANVAS))
        if b"sRGB" not in data:
            problems.append("%s lacks an sRGB profile chunk" % filename)
        expected_color_type = 2 if expected_kinds[name] == "rgb" else 6
        if color_type != expected_color_type:
            problems.append(
                "%s color type %d, expected %d" % (filename, color_type, expected_color_type)
            )

    palette_for = {}
    for name in APPEARANCE_FILES:
        palette = dict(MASTER_PALETTE[name])
        if name == "tinted" and tinted_transparent:
            palette.update(kind="rgba", background=None)
        palette_for[name] = palette

    if "light" in rendered:
        channels, pixels = rendered["light"]
        expectations = {
            "background": palette_for["light"]["background"],
            "wallet": palette_for["light"]["wallet"],
            "flap": palette_for["light"]["flap"],
            "pin_head": palette_for["light"]["pin"],
            "pin_tail": palette_for["light"]["pin"],
        }
        for probe, expected in expectations.items():
            x, y = PROBES[probe]
            actual = _pixel(pixels, 3, x, y)
            if actual != expected:
                problems.append("light %s probe %s, expected %s" % (probe, actual, expected))

    if "dark" in rendered:
        channels, pixels = rendered["dark"]
        corner = _pixel(pixels, 4, *PROBES["background"])
        if corner[3] != 0:
            problems.append("dark icon corner is not transparent (alpha %d)" % corner[3])
        expectations = {
            "wallet": (palette_for["dark"]["wallet"], 255),
            "flap": (palette_for["dark"]["flap"], 255),
            "pin_head": (palette_for["dark"]["pin"], 255),
            "pin_tail": (palette_for["dark"]["pin"], 255),
        }
        for probe, (expected, alpha) in expectations.items():
            x, y = PROBES[probe]
            actual = _pixel(pixels, 4, x, y)
            if actual != expected + (alpha,):
                problems.append("dark %s probe %s, expected %s" % (probe, actual, expected + (alpha,)))

    if "tinted" in rendered:
        channels, pixels = rendered["tinted"]
        channels_count = channels
        grayscale = True
        for offset in range(0, len(pixels), channels_count):
            if channels_count == 4 and pixels[offset + 3] == 0:
                continue
            if not (pixels[offset] == pixels[offset + 1] == pixels[offset + 2]):
                grayscale = False
                break
        if not grayscale:
            problems.append("tinted icon contains non-grayscale pixels")
        if channels_count == 3:
            expectations = {
                "background": palette_for["tinted"]["background"],
                "wallet": palette_for["tinted"]["wallet"],
                "flap": palette_for["tinted"]["flap"],
                "pin_head": palette_for["tinted"]["pin"],
            }
            for probe, expected in expectations.items():
                x, y = PROBES[probe]
                actual = _pixel(pixels, 3, x, y)
                if actual != expected:
                    problems.append("tinted %s probe %s, expected %s" % (probe, actual, expected))

    contents_path = out_dir / "Contents.json"
    expected_names = set(APPEARANCE_FILES.values())
    if not contents_path.exists():
        problems.append("missing Contents.json")
    else:
        try:
            contents = json.loads(contents_path.read_text(encoding="utf-8"))
        except json.JSONDecodeError as exc:
            problems.append("Contents.json is not valid JSON: %s" % exc)
            contents = None
        if contents is not None:
            images = contents.get("images", [])
            if len(images) != 3:
                problems.append("Contents.json has %d image entries, expected 3" % len(images))
            by_appearance = {}
            for image in images:
                appearances = image.get("appearances") or []
                if not appearances:
                    key = "light"
                elif appearances[0].get("value") == "dark":
                    key = "dark"
                elif appearances[0].get("value") == "tinted":
                    key = "tinted"
                else:
                    key = "unknown"
                by_appearance[key] = image
                if image.get("idiom") != "universal" or image.get("platform") != "ios":
                    problems.append("entry %s is not universal/ios" % image.get("filename"))
                if image.get("size") != "1024x1024":
                    problems.append("entry %s is not 1024x1024" % image.get("filename"))
            for key, filename in APPEARANCE_FILES.items():
                image = by_appearance.get(key)
                if image is None:
                    problems.append("Contents.json lacks the %s appearance" % key)
                elif image.get("filename") != filename:
                    problems.append(
                        "Contents.json %s entry references %s, expected %s"
                        % (key, image.get("filename"), filename)
                    )
                if not (out_dir / filename).exists():
                    problems.append("Contents.json references missing file %s" % filename)
            referenced = {image.get("filename") for image in images}
            if referenced != expected_names:
                problems.append("Contents.json references unexpected files: %s" % sorted(referenced - expected_names))
            info = contents.get("info", {})
            if info.get("author") != "xcode" or info.get("version") != 1:
                problems.append("Contents.json info block is not the Xcode default")

    allowed = expected_names | {"Contents.json"}
    for path in sorted(out_dir.iterdir()):
        if path.name not in allowed:
            problems.append("unexpected file in appiconset: %r" % path.name)
        if not re.fullmatch(r"[\x20-\x7E]+", path.name):
            problems.append("non-ASCII or control characters in filename: %r" % path.name)

    problems.extend(_validate_splash(out_dir))
    return problems


def _validate_splash(out_dir):
    problems = []
    imageset = out_dir.parent / SPLASH_IMAGESET
    x0, y0, x1, y1 = _symbol_bounds()
    expected_size = (x1 - x0, y1 - y0)
    loaded = {}
    for name, filename in SPLASH_FILES.items():
        path = imageset / filename
        if not path.exists():
            problems.append("missing splash asset: %s" % filename)
            continue
        data = path.read_bytes()
        try:
            width, height, color_type, pixels = decode_png(data)
        except ValueError as exc:
            problems.append("%s does not decode: %s" % (filename, exc))
            continue
        loaded[name] = data
        if color_type != 6:
            problems.append("%s is not RGBA (color type %d)" % (filename, color_type))
        if (width, height) != expected_size:
            problems.append(
                "%s is %dx%d, expected %dx%d" % (filename, width, height, expected_size[0], expected_size[1])
            )
        if len(pixels) >= 4 and pixels[3] != 0:
            problems.append("%s background is not transparent (alpha %d)" % (filename, pixels[3]))
        palette = MASTER_PALETTE[name]
        probes = {
            "wallet": (palette["wallet"], (270, 700)),
            "flap": (palette["flap"], (250, 380)),
            "pin": (palette["pin"], (512, 430)),
        }
        for label, (expected, (mx, my)) in probes.items():
            offset = ((my - y0) * width + (mx - x0)) * 4
            actual = tuple(pixels[offset:offset + 4])
            if actual != expected + (255,):
                problems.append(
                    "splash %s %s probe %s, expected %s" % (name, label, actual, expected + (255,))
                )
    if len(loaded) == 2 and loaded["light"] == loaded["dark"]:
        problems.append("splash light and dark artwork are identical")
    contents_path = imageset / "Contents.json"
    if not contents_path.exists():
        problems.append("missing splash Contents.json")
    else:
        try:
            contents = json.loads(contents_path.read_text(encoding="utf-8"))
        except json.JSONDecodeError as exc:
            problems.append("splash Contents.json is not valid JSON: %s" % exc)
            contents = None
        if contents is not None:
            images = contents.get("images", [])
            filenames = {image.get("filename") for image in images}
            if len(images) != 2 or filenames != set(SPLASH_FILES.values()):
                problems.append("splash Contents.json must reference exactly the two logo files")
            dark_entries = [image for image in images if image.get("appearances")]
            if len(dark_entries) != 1 or dark_entries[0].get("appearances") != [
                {"appearance": "luminosity", "value": "dark"}
            ]:
                problems.append("splash Contents.json dark appearance entry is malformed")
            if any(image.get("idiom") != "universal" for image in images):
                problems.append("splash Contents.json entries must be universal")
    allowed_splash = set(SPLASH_FILES.values()) | {"Contents.json"}
    for path in sorted(imageset.iterdir()):
        if path.name not in allowed_splash:
            problems.append("unexpected file in splash imageset: %r" % path.name)
    return problems


# ---------------------------------------------------------------------------
# Entry point
# ---------------------------------------------------------------------------
def main(argv=None):
    parser = argparse.ArgumentParser(description="Generate the Trallet app icon masters.")
    parser.add_argument("--out", default=str(DEFAULT_OUTPUT), help="app icon set directory")
    parser.add_argument("--sheet", help="write a comparison/preview PNG sheet")
    parser.add_argument("--svg", help="write an editable SVG of the default master")
    parser.add_argument("--tinted-transparent", action="store_true",
                        help="render the tinted master on a transparent background")
    parser.add_argument("--clean", action="store_true",
                        help="remove obsolete legacy icon and splash PNGs no longer referenced")
    parser.add_argument("--validate", action="store_true", help="run static asset validation")
    args = parser.parse_args(argv)

    out_dir = Path(args.out)
    if not out_dir.is_dir():
        print("output directory does not exist: %s" % out_dir, file=sys.stderr)
        return 2

    original_path = out_dir / "1024.png"
    original = None
    if original_path.exists():
        try:
            width, height, color_type, pixels = decode_png(original_path.read_bytes())
            channels = 3 if color_type == 2 else 4
            original = to_rgba(resize_box(pixels, width, height, channels, 280), channels)
        except ValueError as exc:
            print("could not read the previous icon for the preview: %s" % exc, file=sys.stderr)

    masters = {}
    for name in APPEARANCE_FILES:
        channels, buf = render_appearance(name, tinted_transparent=args.tinted_transparent)
        masters[name] = (channels, buf)
        png = encode_png(CANVAS, CANVAS, channels, buf)
        path = out_dir / APPEARANCE_FILES[name]
        path.write_bytes(png)
        print("wrote %s (%d bytes, %s)" % (path.name, len(png), "RGB" if channels == 3 else "RGBA"))

    write_contents(out_dir)
    print("wrote Contents.json (single size, Any/Dark/Tinted)")

    imageset = write_splash_imageset(out_dir)
    for filename in SPLASH_FILES.values():
        print("wrote %s/%s" % (SPLASH_IMAGESET, filename))

    if args.sheet:
        if original is None:
            print("note: previous 1024.png not present; preview sheet omits the original icon")
        sheet_masters = dict(masters)
        sheet_path = Path(args.sheet)
        build_sheet_with_original(sheet_masters, original, sheet_path)
        print("wrote preview sheet %s" % sheet_path)

    if args.svg:
        svg_path = Path(args.svg)
        write_svg(svg_path)
        print("wrote SVG %s" % svg_path)

    if args.clean:
        removed = clean_legacy(out_dir)
        for name in removed:
            print("removed obsolete %s" % name)
        print("removed %d obsolete legacy icon files" % len(removed))

    if args.validate:
        problems = validate(out_dir, tinted_transparent=args.tinted_transparent)
        if problems:
            print("VALIDATION FAILED:", file=sys.stderr)
            for problem in problems:
                print("  - %s" % problem, file=sys.stderr)
            return 1
        print("validation OK: 3 masters, 1024x1024, appearance rules and Contents.json consistent")
    return 0


def build_sheet_with_original(masters, original, path):
    """Compose the comparison sheet; original is an optional RGBA thumbnail."""
    sheet_width, sheet_height = 1520, 1200
    sheet = bytearray(bytes((238, 238, 235)) * (sheet_width * sheet_height))
    dark_background = (28, 28, 30)
    columns = [(40, original, None), (410, None, "light"), (780, None, "dark"), (1150, None, "tinted")]
    cell = 280
    for column, rgba, appearance in columns:
        if rgba is None and appearance is None:
            continue  # previous icon unavailable: leave the "original" cell empty
        for masked, y in ((False, 40), (True, 400)):
            if appearance in ("dark", "tinted"):
                fill_rect(sheet, sheet_width, column, y, cell, cell, dark_background)
            if rgba is not None:
                blit_rgba(sheet, sheet_width, column, y, rgba, cell, masked=masked)
            else:
                channels, buf = masters[appearance]
                small = resize_box(buf, CANVAS, CANVAS, channels, cell)
                blit_rgba(sheet, sheet_width, column, y, to_rgba(small, channels), cell, masked=masked)
    baseline = 888
    small_specs = [
        (40, "light", 128), (200, "light", 60), (290, "light", 40), (360, "light", 29),
        (480, "dark", 128), (640, "dark", 60),
        (780, "tinted", 128), (940, "tinted", 60),
    ]
    for x, appearance, size in small_specs:
        channels, buf = masters[appearance]
        small = resize_box(buf, CANVAS, CANVAS, channels, size)
        if appearance in ("dark", "tinted"):
            fill_rect(sheet, sheet_width, x, baseline - size, size, size, dark_background)
        blit_rgba(sheet, sheet_width, x, baseline - size, to_rgba(small, channels), size)
    tinted_channels, tinted_buf = masters["tinted"]
    tinted_small = resize_box(tinted_buf, CANVAS, CANVAS, tinted_channels, 200)
    for index, (_, tint) in enumerate(TINT_SIMULATIONS):
        x = 40 + index * 245
        fill_rect(sheet, sheet_width, x, 960, 200, 200, dark_background)
        tinted = _apply_tint(tinted_small, 200, tint)
        blit_rgba(sheet, sheet_width, x, 960, to_rgba(tinted, 3), 200, masked=True)
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(encode_png(sheet_width, sheet_height, 3, sheet))


if __name__ == "__main__":
    sys.exit(main())
