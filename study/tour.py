from PIL import Image
from pathlib import Path
frames = [Image.open(p).convert('RGB') for p in sorted(Path('work/tour').glob('*.png'))]
palette = Image.new('RGB',(580,680*3))
for i,n in enumerate([2,48,115]):
    palette.paste(frames[n],(0,680*i))
palette = palette.quantize(256)
frames = [x.quantize(palette=palette,dither=Image.Dither.NONE) for x in frames]
frames[0].save('previews/Tour.gif',save_all=True,loop=0,duration=[60 if i%2 else 50 for i in range(len(frames))],append_images=frames[1:])
