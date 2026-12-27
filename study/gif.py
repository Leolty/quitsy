from PIL import Image
from pathlib import Path
frames = [Image.open(p).convert('RGB') for p in sorted(Path('work/frames').glob('*.png'))]
palette = frames[0].quantize(256)
frames = [x.quantize(palette=palette,dither=Image.Dither.NONE) for x in frames]
frames[0].save('previews/Poke.gif',save_all=True,loop=0,duration=[50 if i%6==0 else 40 for i in range(len(frames))],append_images=frames[1:])
