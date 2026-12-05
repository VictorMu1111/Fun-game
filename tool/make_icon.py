"""Generate the app icon (pure Python, no external dependencies).

Draws a blue gradient background with a white 5x5 nonogram grid (blue heart)
and a small yellow minesweeper flag badge. Output: assets/icon/app_icon.png
"""
import struct
import zlib

W = 1024
SS = 2

CARD = (130, 130, 894, 894, 150)
GRID = (220, 220, 804, 804)
CELL = (GRID[2] - GRID[0]) / 5.0
BADGE = (826, 826, 96)

HEART = {
    (0, 1), (0, 3),
    (1, 0), (1, 1), (1, 2), (1, 3), (1, 4),
    (2, 0), (2, 1), (2, 2), (2, 3), (2, 4),
    (3, 1), (3, 2), (3, 3),
    (4, 2),
}


def in_round_rect(x, y, x0, y0, x1, y1, r):
    if x < x0 or x > x1 or y < y0 or y > y1:
        return False
    cx = min(max(x, x0 + r), x1 - r)
    cy = min(max(y, y0 + r), y1 - r)
    return (x - cx) ** 2 + (y - cy) ** 2 <= r * r


def sample(x, y):
    t = y / W
    r = 79 + (38 - 79) * t
    g = 123 + (74 - 123) * t
    b = 214 + (158 - 214) * t

    if in_round_rect(x, y, CARD[0], CARD[1], CARD[2], CARD[3], CARD[4]):
        r, g, b = 255, 255, 255
        if GRID[0] <= x < GRID[2] and GRID[1] <= y < GRID[3]:
            col = int((x - GRID[0]) // CELL)
            row = int((y - GRID[1]) // CELL)
            pad = 7
            cx0 = GRID[0] + col * CELL + pad
            cy0 = GRID[1] + row * CELL + pad
            cx1 = GRID[0] + (col + 1) * CELL - pad
            cy1 = GRID[1] + (row + 1) * CELL - pad
            if in_round_rect(x, y, cx0, cy0, cx1, cy1, 20):
                if (row, col) in HEART:
                    r, g, b = 63, 111, 181
                else:
                    r, g, b = 233, 240, 252

    dx = x - BADGE[0]
    dy = y - BADGE[1]
    if dx * dx + dy * dy <= BADGE[2] ** 2:
        if dx * dx + dy * dy >= (BADGE[2] - 10) ** 2:
            r, g, b = 255, 255, 255
        else:
            r, g, b = 242, 181, 68
            pole_x = BADGE[0] - 22
            if abs(x - pole_x) <= 8 and BADGE[1] - 55 <= y <= BADGE[1] + 45:
                r, g, b = 255, 255, 255
            fx = x - pole_x
            fy = y - (BADGE[1] - 55)
            if 0 <= fx <= 62 and 0 <= fy <= 42 and fx <= 62 - fy * 1.4:
                r, g, b = 255, 255, 255
    return r, g, b


def chunk(tag, data):
    crc = zlib.crc32(tag + data) & 0xFFFFFFFF
    return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", crc)


rows = []
inv = 1.0 / (SS * SS)
for py in range(W):
    row = bytearray()
    for px in range(W):
        ar = ag = ab = 0.0
        for sy in range(SS):
            for sx in range(SS):
                rr, gg, bb = sample(px + (sx + 0.5) / SS, py + (sy + 0.5) / SS)
                ar += rr
                ag += gg
                ab += bb
        row += bytes((int(ar * inv), int(ag * inv), int(ab * inv), 255))
    rows.append(bytes(row))

raw = b"".join(b"\x00" + row for row in rows)
png = (
    b"\x89PNG\r\n\x1a\n"
    + chunk(b"IHDR", struct.pack(">IIBBBBB", W, W, 8, 6, 0, 0, 0))
    + chunk(b"IDAT", zlib.compress(raw, 9))
    + chunk(b"IEND", b"")
)
with open("assets/icon/app_icon.png", "wb") as fh:
    fh.write(png)
print("icon written:", len(png), "bytes")
