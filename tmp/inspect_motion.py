import sys
from pathlib import Path
sys.path.insert(0,str(Path(__file__).parent/'video-tools'))
import av
from PIL import Image,ImageDraw
out=Path(__file__).parent/'hatch-motion'
out.mkdir(exist_ok=True)
c=av.open(r'C:\Users\Accel\Videos\2026-11-14 14-35-40.mp4')
next_t=4.5
tiles=[]
for f in c.decode(video=0):
    t=float(f.time or 0)
    if t<next_t: continue
    if t>13.6: break
    im=f.to_image().crop((450,200,1450,850))
    im.save(out/f'{t:06.2f}.jpg')
    im.thumbnail((500,325))
    tile=Image.new('RGB',(500,350),'#181818')
    tile.paste(im,(0,25))
    ImageDraw.Draw(tile).text((6,5),f'{t:.3f}s',fill='white')
    tiles.append(tile)
    next_t+=0.1
for start in range(0,len(tiles),15):
    batch=tiles[start:start+15]
    sheet=Image.new('RGB',(1500,350*((len(batch)+2)//3)),'#181818')
    for i,tile in enumerate(batch):sheet.paste(tile,((i%3)*500,(i//3)*350))
    path=out/f'sheet{start//15}.jpg'
    sheet.save(path)
    print(path,flush=True)
