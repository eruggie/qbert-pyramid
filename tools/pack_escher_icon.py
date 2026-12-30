#!/usr/bin/env python3
"""Pack the PNGs emitted by generate_escher_icon.gd; standard library only."""
from pathlib import Path
import struct
root = Path(__file__).resolve().parents[1]
frames = [(n, (root / f'.local-state/escher-icon-{n}.png').read_bytes()) for n in [16,32,48,64,128,256]]
entries = []
offset = 6+16*len(frames)
for size, data in frames:
    entries.append(struct.pack('<BBBBHHII',size%256,size%256,0,0,1,32,len(data),offset))
    offset += len(data)
(root / 'assets/escher/icon.ico').write_bytes(struct.pack('<HHH',0,1,len(frames))+b''.join(entries)+b''.join(data for _,data in frames))
