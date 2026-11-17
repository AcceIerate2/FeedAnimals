import sys
from pathlib import Path
sys.path.insert(0, str(Path(__file__).parent / 'video-tools'))
import av
from PIL import Image, ImageDraw

source = r'C:\Users\Accel\Videos\2026-11-14 14-35-40.mp4'
out = Path(__file__).parent / 'hatch-reference'
out.mkdir(exist_ok=True)
c = av.open(source)
s = c.streams.video[0]
duration = float(s.duration*s.time_base)
print('Duration:', duration, 'Audio:', [(a.codec_context.name, a.codec_context.sample_rate) for a in c.streams.audio], flush=True)
next_t=0
tiles=[]
for f in c.decode(video=0):
    t=float(f.time or 0)
    if t < next_t: continue
    im=f.to_image()
    im.save(out / f'{t:06.2f}.jpg')
    im.thumbnail((400,225))
    tile=Image.new('RGB',(400,248),'#181818')
    tile.paste(im,(0,23))
    ImageDraw.Draw(tile).text((6,4),f'{t:.2f}s',fill='white')
    tiles.append(tile)
    next_t += max(0.5,duration/80)
for start in range(0,len(tiles),20):
    batch=tiles[start:start+20]
    sheet=Image.new('RGB',(1600,248*((len(batch)+3)//4)),'#181818')
    for i,tile in enumerate(batch): sheet.paste(tile,((i%4)*400,(i//4)*248))
    path=out / f'sheet{start//20}.jpg'
    sheet.save(path)
    print(path,flush=True)
