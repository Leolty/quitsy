// Makes an animated WebP from pictures. img2webp takes small differences for
// no difference, which leaves smudges behind whatever moves. This one compares
// every block with the picture it was last stored from, so nothing stays behind.
// What holds still is stored once more in high quality. While hardly anything
// moves all of it is, 17 times a second at most.
//
//   reel <folder with 0000.png… and times.txt> <quality while moving> <out.webp>
#import <Foundation/Foundation.h>
#import <ImageIO/ImageIO.h>
#include <webp/encode.h>
#include <webp/mux.h>

enum { side = 8, batch = 48, tolerance = 7, clear = 36, fine = 86, rest = 60 };
typedef struct { uint8_t *px; int x, y, w, h; BOOL calm; WebPMemoryWriter out; } Shot;

int main(int argc, char **argv) { @autoreleasepool {
  if (argc != 4) { fprintf(stderr, "reel <folder> <quality> <out.webp>\n"); return 1; }
  NSString *folder = @(argv[1]);
  NSArray<NSString *> *times = [[[NSString stringWithContentsOfFile:[folder stringByAppendingPathComponent:@"times.txt"] encoding:NSUTF8StringEncoding error:nil] stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet] componentsSeparatedByString:@"\n"];
  int count = (int)times.count; if (!count) { fprintf(stderr, "No times.txt in %s\n", argv[1]); return 1; }
  __block int W = 0, H = 0; __block BOOL failed = NO;
  uint8_t *(^load)(int) = ^uint8_t *(int n) { @autoreleasepool {
    NSURL *url = [NSURL fileURLWithPath:[folder stringByAppendingPathComponent:[NSString stringWithFormat:@"%04d.png", n]]];
    CGImageSourceRef s = CGImageSourceCreateWithURL((CFURLRef)url, NULL); CGImageRef i = s ? CGImageSourceCreateImageAtIndex(s, 0, NULL) : NULL;
    if (!i) { failed = YES; if (s) CFRelease(s); return NULL; }
    if (!W) { W = (int)CGImageGetWidth(i); H = (int)CGImageGetHeight(i); }
    if (CGImageGetWidth(i) != W || CGImageGetHeight(i) != H) { fprintf(stderr, "%04d.png has another size\n", n); failed = YES; CGImageRelease(i); CFRelease(s); return NULL; }
    uint8_t *px = calloc((size_t)W * H, 4); CGColorSpaceRef c = CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
    CGContextRef g = CGBitmapContextCreate(px, W, H, 8, W * 4, c, (CGBitmapInfo)kCGImageAlphaPremultipliedLast); CGContextDrawImage(g, CGRectMake(0, 0, W, H), i);
    CGContextRelease(g); CGColorSpaceRelease(c); CGImageRelease(i); CFRelease(s); return px;
  } };
  free(load(0)); if (failed) { fprintf(stderr, "No pictures\n"); return 1; }
  uint8_t *last = calloc((size_t)W * H, 4); WebPMux *mux = WebPMuxNew(); int pending = 0, ago = 0, columns = (W + side - 1) / side; uint8_t *rough = calloc((size_t)columns * ((H + side - 1) / side), 1);
  WebPMuxAnimParams params = { 0, 0 }; WebPMuxSetAnimationParams(mux, &params); WebPMuxSetCanvasSize(mux, W, H);
  WebPData held = { 0 }; WebPMuxFrameInfo info = { .id = WEBP_CHUNK_ANMF, .dispose_method = WEBP_MUX_DISPOSE_NONE };
  for (int from = 0; from < count; from += batch) {
    int n = MIN(batch, count - from); Shot *shots = calloc(n, sizeof *shots); dispatch_queue_t q = dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0);
    dispatch_apply(n, q, ^(size_t i) { shots[i].px = load(from + (int)i); });
    if (failed) { fprintf(stderr, "A picture is missing\n"); return 1; }
    // Keep what has changed since it was last stored, and make the rest clear.
    // Right around it the clear part keeps its colours, or others would bleed in.
    int across = (W + side - 1) / side, down = (H + side - 1) / side; uint8_t *kept = malloc((size_t)across * down);
    for (int i = 0; i < n; i++) {
      Shot *s = shots + i; int x0 = W, y0 = H, x1 = 0, y1 = 0;
      size_t moved = 0; for (size_t k = 1; k < (size_t)W * H * 4; k += 4) moved += abs(s->px[k] - last[k]) > clear;
      s->calm = moved * 700 < (size_t)W * H || from + i == 0;
      if (s->calm && ago < rest && from + i && from + i < count - 1) { ago += times[from + i].intValue; continue; }
      ago = times[from + i].intValue;
      for (int by = 0; by < H; by += side) for (int bx = 0; bx < W; bx += side) {
        int ex = MIN(W, bx + side), ey = MIN(H, by + side); uint8_t *was = rough + by / side * columns + bx / side; BOOL changed = from + i == 0 || (s->calm && *was);
        for (int y = by; y < ey && !changed; y++) for (int k = (y * W + bx) * 4; k < (y * W + ex) * 4; k++) if (abs(s->px[k] - last[k]) > tolerance) { changed = YES; break; }
        if (changed) *was = !s->calm;
        kept[by / side * across + bx / side] = changed; if (changed) for (int y = by; y < ey; y++) { size_t at = ((size_t)y * W + bx) * 4; memcpy(last + at, s->px + at, (ex - bx) * 4); }
        if (changed) { x0 = MIN(x0, bx); y0 = MIN(y0, by); x1 = MAX(x1, ex); y1 = MAX(y1, ey); }
      }
      for (int by = 0; by < down; by++) for (int bx = 0; bx < across; bx++) {
        if (kept[by * across + bx]) continue;
        BOOL near = NO; for (int v = MAX(0, by - 1); v <= MIN(down - 1, by + 1); v++) for (int u = MAX(0, bx - 1); u <= MIN(across - 1, bx + 1); u++) near |= kept[v * across + u];
        for (int y = by * side; y < MIN(H, (by + 1) * side); y++) for (int x = bx * side; x < MIN(W, (bx + 1) * side); x++) { uint8_t *p = s->px + ((size_t)y * W + x) * 4; if (!near) p[0] = p[1] = p[2] = 110; p[3] = 0; }
      }
      if (x1) { s->x = x0; s->y = y0; s->w = x1 - x0; s->h = y1 - y0; }
    }
    dispatch_apply(n, q, ^(size_t i) {
      Shot *s = shots + i; if (!s->w) return;
      // WebP wants colours that aren't multiplied by how solid they are.
      for (int y = s->y; y < s->y + s->h; y++) for (int x = s->x; x < s->x + s->w; x++) { uint8_t *p = s->px + ((size_t)y * W + x) * 4; if (p[3] && p[3] < 255) for (int k = 0; k < 3; k++) p[k] = MIN(255, p[k] * 255 / p[3]); }
      WebPConfig c; WebPConfigInit(&c); c.quality = s->calm ? fine : atof(argv[2]); c.method = 4; c.use_sharp_yuv = 1; c.exact = 1;
      WebPPicture p; WebPPictureInit(&p); p.use_argb = 1; p.width = s->w; p.height = s->h; WebPPictureImportRGBA(&p, s->px + ((size_t)s->y * W + s->x) * 4, W * 4);
      WebPMemoryWriterInit(&s->out); p.writer = WebPMemoryWrite; p.custom_ptr = &s->out; if (!WebPEncode(&c, &p)) failed = YES; WebPPictureFree(&p);
    });
    if (failed) { fprintf(stderr, "Could not store a picture\n"); return 1; }
    // Nothing new: the one before stays a little longer.
    for (int i = 0; i < n; i++) {
      Shot *s = shots + i; int ms = times[from + i].intValue;
      if (!s->w) pending += ms; else {
        if (held.size) { info.duration = pending; info.bitstream = held; WebPMuxPushFrame(mux, &info, 1); WebPDataClear(&held); }
        info.x_offset = s->x; info.y_offset = s->y; info.blend_method = from + i ? WEBP_MUX_BLEND : WEBP_MUX_NO_BLEND; pending = ms;
        WebPData d = { s->out.mem, s->out.size }; WebPDataCopy(&d, &held); WebPMemoryWriterClear(&s->out);
      }
      free(s->px);
    }
    free(shots); free(kept);
  }
  info.duration = pending; info.bitstream = held; WebPMuxPushFrame(mux, &info, 1);
  WebPData all = { 0 }; if (WebPMuxAssemble(mux, &all) != WEBP_MUX_OK) { fprintf(stderr, "Could not put it together\n"); return 1; }
  [[NSData dataWithBytes:all.bytes length:all.size] writeToFile:@(argv[3]) atomically:YES];
  printf("%s: %d pictures, %d x %d, %.1f MB\n", argv[3], count, W, H, all.size / 1e6); return 0;
} }
