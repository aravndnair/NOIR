#!/usr/bin/env python3
"""Generate NOIR's static pixel cursors directly in Xcursor format."""
from pathlib import Path
from struct import pack
import os

THEME = "NOIR-Amber"
IMAGE = 0xfffd0002
SIZES = (24, 32, 48, 64)
shapes = {}

def shape(names, hot, *paths):
    pixels = set()
    for path in paths:
        for (x,y),(u,v) in zip(path, path[1:]):
            n = max(abs(u-x), abs(v-y), 1)
            for i in range(n+1):
                pixels.add((round(x+(u-x)*i/n), round(y+(v-y)*i/n)))
    shapes[names] = (hot, pixels)

shape("left_ptr default arrow top_left_arrow left-arrow", (2,2),
      [(2,2),(2,18),(7,13),(11,21),(14,19),(10,12),(17,12),(2,2)],
      [(3,4),(3,15),(7,11),(12,19)], [(4,6),(4,13),(7,10),(13,10)],
      [(5,8),(5,11),(7,9),(11,9)], [(6,8),(9,8)], [(8,11),(13,11)],
      [(9,12),(13,19)])
shape("pointer hand hand1 hand2 pointing_hand", (9,2),
      [(8,13),(8,3),(9,2),(10,3),(10,11),(11,8),(13,8),(13,11),(14,9),
       (16,9),(16,12),(17,10),(19,11),(19,16),(16,21),(9,21),(3,14),
       (3,12),(5,12),(8,15)], [(9,4),(9,14)], [(8,18),(16,18),(15,20),(10,20)])
shape("text xterm vertical-text ibeam", (11,11), [(8,3),(10,3),(12,5),(14,3),(16,3)],
      [(11,4),(11,19)],[(12,4),(12,19)],[(8,20),(10,20),(12,18),(14,20),(16,20)])
shape("cross crosshair plus cell", (11,11), [(2,11),(8,11)],[(14,11),(20,11)],
      [(11,2),(11,8)],[(11,14),(11,20)],[(11,11),(11,11)])
shape("wait watch progress left_ptr_watch half-busy", (11,11),
      [(5,3),(17,3),(17,6),(5,16),(5,19),(17,19),(17,16),(5,6),(5,3)],
      [(7,6),(15,6)],[(8,17),(14,17)])
shape("not-allowed forbidden no-drop crossed_circle X_cursor", (11,11),
      [(7,3),(15,3),(19,7),(19,15),(15,19),(7,19),(3,15),(3,7),(7,3)],[(5,5),(17,17)])
h = [[(2,11),(20,11)],[(6,7),(2,11),(6,15)],[(16,7),(20,11),(16,15)]]
v = [[(y,x) for x,y in path] for path in h]
diag = [[(4,4),(18,18)],[(4,10),(4,4),(10,4)],[(12,18),(18,18),(18,12)]]
shape("ew-resize e-resize w-resize col-resize sb_h_double_arrow size_hor left_side right_side h_double_arrow", (11,11), *h)
shape("ns-resize n-resize s-resize row-resize sb_v_double_arrow size_ver top_side bottom_side v_double_arrow", (11,11), *v)
shape("move all-scroll fleur size_all grab grabbing openhand closedhand", (11,11), *h, *v)
shape("nwse-resize nw-resize se-resize size_fdiag top_left_corner bottom_right_corner", (11,11), *diag)
shape("nesw-resize ne-resize sw-resize size_bdiag top_right_corner bottom_left_corner", (11,11),
      *[[(22-x,y) for x,y in path] for path in diag])

lens = [[(6,3),(12,3),(15,6),(15,12),(12,15),(6,15),(3,12),(3,6),(6,3)],
        [(14,14),(20,20)], [(15,14),(21,20)], [(6,9),(12,9)]]
shape("zoom-in zoom_in", (9,9), *lens, [(9,6),(9,12)])
shape("zoom-out zoom_out", (9,9), *lens)
shape("help question_arrow whats_this", (2,2),
      [(2,2),(2,14),(6,10),(12,10),(2,2)], [(3,5),(3,11),(5,9),(9,9)],
      [(11,5),(13,3),(17,3),(20,6),(20,9),(16,13),(16,15)],
      [(15,18),(17,18),(17,20),(15,20),(15,18)])

def raster(points):
    def color(x,y):
        if (x,y) in points:
            if (x-1,y-1) not in points:
                return 0xffffb957 if y%3 else 0xffff962b
            return 0xffff881e if y%3 else 0xffdb660e
        for r,c in ((1,0xff180d05),(2,0x493c1b04)):
            if any((x+i,y+j) in points for i in range(-r,r+1) for j in range(-r,r+1)):
                return c
        return 0
    return [color(x,y) for y in range(24) for x in range(24)]

def encode(hot, points):
    grid = raster(points)
    header = b'Xcur'+pack('<III',16,0x10000,len(SIZES))
    data = b''
    for s in SIZES:
        header += pack('<III',IMAGE,s,16+12*len(SIZES)+len(data))
        x,y = (round((n+.5)*s/24-.5) for n in hot)
        data += pack('<9I',36,IMAGE,s,1,s,s,x,y,0)
        data += pack(f'<{s*s}I',*(grid[int((j+.5)*24/s)*24+int((i+.5)*24/s)]
                                    for j in range(s) for i in range(s)))
    return header+data

if __name__ == '__main__':
    root = Path(os.environ.get('XDG_DATA_HOME') or Path.home()/'.local/share')/'icons'/THEME
    folder = root/'cursors'
    folder.mkdir(parents=True, exist_ok=True)
    for names, spec in shapes.items():
        name,*aliases = names.split()
        (folder/name).write_bytes(encode(*spec))
        for alias in aliases:
            link = folder/alias
            if not link.exists() and not link.is_symlink():
                link.symlink_to(name)
    (root/'index.theme').write_text('[Icon Theme]\nName=NOIR-Amber\nInherits=default\n')
    # Older libXcursor builds search ~/.icons but skip XDG_DATA_HOME.
    legacy = Path.home()/'.icons'/THEME
    legacy.parent.mkdir(parents=True, exist_ok=True)
    if not legacy.exists() and not legacy.is_symlink():
        legacy.symlink_to(root, target_is_directory=True)
