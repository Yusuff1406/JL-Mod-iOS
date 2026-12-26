#!/bin/bash
# shots.sh out.png file...: contact sheet
python3 - "$@" <<'P'
import sys
from PIL import Image
i=[Image.open(f).convert('RGB') for f in sys.argv[2:]]
o=Image.new('RGB',(sum(m.width+8 for m in i),max(m.height for m in i)),'white');x=0
for m in i: o.paste(m,(x,0)); x+=m.width+8
o.save(sys.argv[1])
P
