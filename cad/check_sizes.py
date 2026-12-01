"""Checks every STL fits the printer (<= 175 x 175 footprint, <= 150 tall) and
gives a rough filament and print-time estimate per part.
Usage: python check_sizes.py <folder with .stl files>

The estimate assumes the slicer settings in the README (0.4 nozzle, 0.2 layers,
3 walls, 15% infill) on a typical bed-slinger. The parts are mostly thin walls,
so most of their volume is printed solid. Your slicer's number is the real one.
"""
import os
import struct
import sys

BED, HEIGHT = 175.0, 150.0
SOLID_SHARE = 0.8        # share of a thin-walled part's volume that ends up solid
PLA = 1.24               # g/cm3
FLOW = 7.0               # mm3/s average, including travel and slow outer walls


def mesh(path):
    with open(path, "rb") as f:
        data = f.read()
    tris = []
    if data[:5] == b"solid" and b"facet" in data[:400]:
        v = []
        for line in data.decode("ascii", "ignore").splitlines():
            line = line.strip()
            if line.startswith("vertex"):
                v.append(tuple(map(float, line.split()[1:4])))
                if len(v) == 3:
                    tris.append(v)
                    v = []
    else:
        n = struct.unpack_from("<I", data, 80)[0]
        for i in range(n):
            off = 84 + i * 50 + 12
            tris.append([struct.unpack_from("<3f", data, off + 12 * k) for k in range(3)])
    return tris


def stats(tris):
    pts = [p for t in tris for p in t]
    lo = [min(p[i] for p in pts) for i in range(3)]
    hi = [max(p[i] for p in pts) for i in range(3)]
    vol = 0.0
    for a, b, c in tris:   # signed tetrahedra
        vol += (a[0] * (b[1] * c[2] - b[2] * c[1]) - a[1] * (b[0] * c[2] - b[2] * c[0])
                + a[2] * (b[0] * c[1] - b[1] * c[0])) / 6.0
    return [hi[i] - lo[i] for i in range(3)], abs(vol)


def main(folder):
    bad = 0
    tot_g = tot_s = 0.0
    print(f"\n{'part':<22}{'X':>7}{'Y':>7}{'Z':>7}  fits?  {'grams':>6} {'time':>7}")
    for name in sorted(os.listdir(folder)):
        if not name.lower().endswith(".stl"):
            continue
        (x, y, z), vol = stats(mesh(os.path.join(folder, name)))
        ok = max(x, y) <= BED and min(x, y) <= BED and z <= HEIGHT
        bad += not ok
        printed = vol * SOLID_SHARE
        g = printed / 1000 * PLA
        s = printed / FLOW
        tot_g += g
        tot_s += s
        print(f"{name[:-4]:<22}{x:7.1f}{y:7.1f}{z:7.1f}  {'yes ' if ok else 'NO <'}  {g:6.0f} {s / 3600:6.1f}h")
    print(f"{'total (rough)':<45}{tot_g:6.0f} {tot_s / 3600:6.1f}h")
    print("\nAll parts fit." if not bad else f"\n{bad} part(s) too big for the printer!")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1] if len(sys.argv) > 1 else "stl"))
