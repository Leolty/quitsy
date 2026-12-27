from PIL import Image
from pathlib import Path
frames = [Image.open(p).convert('RGB') for p in sorted(Path('work/reel').glob('*.png'))]
palette = frames[0].quantize(256)
frames = [x.quantize(palette=palette,dither=Image.Dither.NONE) for x in frames]
frames[0].save('previews/Meet-Pip.gif',save_all=True,loop=0,duration=50,append_images=frames[1:])
