// Vectorize the purple heart drawn in video 1.
// Processing reads the source frame, builds a filled mask, traces the outer
// contour, simplifies it, and writes SVG + JSON + a preview.

String SOURCE = "video1_frame0.png";
String OUT_DIR;

PImage src;
int imgW, imgH;
boolean[] ink;
boolean[] filled;
ArrayList<PVector> rawContour;
ArrayList<PVector> vectorContour;

void setup() {
  size(1440, 1280, JAVA2D);
  pixelDensity(1);
  OUT_DIR = sketchPath("../output");
  java.io.File outFolder = new java.io.File(OUT_DIR);
  if (!outFolder.exists()) outFolder.mkdirs();

  src = loadImage(SOURCE);
  if (src == null) {
    println("ERROR: cannot load " + SOURCE);
    exit();
    return;
  }
  src.loadPixels();
  imgW = src.width;
  imgH = src.height;

  ink = purpleMask(src);
  boolean[] closed = closeMask(ink, imgW, imgH, 4);
  filled = largestComponent(closed, imgW, imgH);
  fillHoles(filled, imgW, imgH);

  rawContour = traceContour(filled, imgW, imgH);
  if (rawContour.size() < 8) {
    println("ERROR: contour too small, points=" + rawContour.size());
    exit();
    return;
  }

  vectorContour = rdp(rawContour, 1.6);
  vectorContour = chaikin(vectorContour, 2);
  vectorContour = rdp(vectorContour, 0.8);

  float[] centroid = maskCentroid(filled, imgW, imgH);
  float[] box = maskBounds(filled, imgW, imgH);

  saveMaskPreview();
  saveOutputs(centroid, box);
  drawPreview(centroid);

  println("heart vector points: raw=" + rawContour.size() + " simplified=" + vectorContour.size());
  println("centroid: " + centroid[0] + ", " + centroid[1]);
  println("bounds: " + box[0] + "," + box[1] + " -> " + box[2] + "," + box[3]);
  noLoop();
}

void draw() {
  // Preview stays on screen for one frame, then the sketch exits.
  save(OUT_DIR + "/heart_preview.png");
  println("saved preview");
  exit();
}

boolean[] purpleMask(PImage img) {
  boolean[] mask = new boolean[imgW * imgH];
  for (int i = 0; i < img.pixels.length; i++) {
    int c = img.pixels[i];
    int r = (c >> 16) & 0xFF;
    int g = (c >> 8) & 0xFF;
    int b = c & 0xFF;
    // Purple ink: red and blue both sit clearly above green.
    // Pink keycaps fail the blue test; beige paper fails the channel gap.
    boolean purple = r > 70 && b > 70 && (r - g) > 25 && (b - g) > 15 && (r + b - 2 * g) > 50;
    mask[i] = purple;
  }
  return mask;
}

boolean[] closeMask(boolean[] srcMask, int w, int h, int radius) {
  boolean[] dilated = dilate(srcMask, w, h, radius);
  return erode(dilated, w, h, radius);
}

boolean[] dilate(boolean[] srcMask, int w, int h, int radius) {
  boolean[] out = new boolean[w * h];
  int r2 = radius * radius;
  for (int y = 0; y < h; y++) {
    for (int x = 0; x < w; x++) {
      if (!srcMask[y * w + x]) continue;
      for (int dy = -radius; dy <= radius; dy++) {
        int yy = y + dy;
        if (yy < 0 || yy >= h) continue;
        for (int dx = -radius; dx <= radius; dx++) {
          if (dx * dx + dy * dy > r2) continue;
          int xx = x + dx;
          if (xx < 0 || xx >= w) continue;
          out[yy * w + xx] = true;
        }
      }
    }
  }
  return out;
}

boolean[] erode(boolean[] srcMask, int w, int h, int radius) {
  boolean[] out = new boolean[w * h];
  int r2 = radius * radius;
  for (int y = 0; y < h; y++) {
    for (int x = 0; x < w; x++) {
      boolean keep = true;
      for (int dy = -radius; dy <= radius && keep; dy++) {
        int yy = y + dy;
        for (int dx = -radius; dx <= radius; dx++) {
          if (dx * dx + dy * dy > r2) continue;
          int xx = x + dx;
          if (xx < 0 || yy < 0 || xx >= w || yy >= h || !srcMask[yy * w + xx]) {
            keep = false;
            break;
          }
        }
      }
      out[y * w + x] = keep;
    }
  }
  return out;
}

boolean[] largestComponent(boolean[] srcMask, int w, int h) {
  int[] labels = new int[w * h];
  int bestLabel = 0;
  int bestCount = 0;
  int label = 0;
  int[] stack = new int[w * h];

  for (int i = 0; i < srcMask.length; i++) {
    if (!srcMask[i] || labels[i] != 0) continue;
    label++;
    int count = 0;
    int sp = 0;
    stack[sp++] = i;
    labels[i] = label;
    while (sp > 0) {
      int p = stack[--sp];
      count++;
      int x = p % w;
      int y = p / w;
      for (int dy = -1; dy <= 1; dy++) {
        for (int dx = -1; dx <= 1; dx++) {
          if (dx == 0 && dy == 0) continue;
          int xx = x + dx;
          int yy = y + dy;
          if (xx < 0 || yy < 0 || xx >= w || yy >= h) continue;
          int q = yy * w + xx;
          if (srcMask[q] && labels[q] == 0) {
            labels[q] = label;
            stack[sp++] = q;
          }
        }
      }
    }
    if (count > bestCount) {
      bestCount = count;
      bestLabel = label;
    }
  }

  boolean[] out = new boolean[w * h];
  for (int i = 0; i < labels.length; i++) {
    out[i] = labels[i] == bestLabel;
  }
  println("largest ink component pixels: " + bestCount);
  return out;
}

void fillHoles(boolean[] mask, int w, int h) {
  // Flood the background from the border. Any unreached background pixel is a hole.
  boolean[] exterior = new boolean[w * h];
  int[] stack = new int[w * h];
  int sp = 0;
  for (int x = 0; x < w; x++) {
    sp = pushIfBackground(mask, exterior, stack, sp, x, 0, w);
    sp = pushIfBackground(mask, exterior, stack, sp, x, h - 1, w);
  }
  for (int y = 0; y < h; y++) {
    sp = pushIfBackground(mask, exterior, stack, sp, 0, y, w);
    sp = pushIfBackground(mask, exterior, stack, sp, w - 1, y, w);
  }
  while (sp > 0) {
    int p = stack[--sp];
    int x = p % w;
    int y = p / w;
    if (x > 0) sp = pushIfBackground(mask, exterior, stack, sp, x - 1, y, w);
    if (x + 1 < w) sp = pushIfBackground(mask, exterior, stack, sp, x + 1, y, w);
    if (y > 0) sp = pushIfBackground(mask, exterior, stack, sp, x, y - 1, w);
    if (y + 1 < h) sp = pushIfBackground(mask, exterior, stack, sp, x, y + 1, w);
  }
  int holes = 0;
  for (int i = 0; i < mask.length; i++) {
    if (!mask[i] && !exterior[i]) {
      mask[i] = true;
      holes++;
    }
  }
  println("filled hole pixels: " + holes);
}

int pushIfBackground(boolean[] mask, boolean[] exterior, int[] stack, int sp, int x, int y, int w) {
  int i = y * w + x;
  if (!mask[i] && !exterior[i]) {
    exterior[i] = true;
    stack[sp++] = i;
  }
  return sp;
}

ArrayList<PVector> traceContour(boolean[] mask, int w, int h) {
  ArrayList<PVector> pts = new ArrayList<PVector>();
  int startX = -1;
  int startY = -1;
  for (int y = 0; y < h && startY < 0; y++) {
    for (int x = 0; x < w; x++) {
      if (mask[y * w + x]) {
        startX = x;
        startY = y;
        break;
      }
    }
  }
  if (startX < 0) return pts;

  // Clockwise from east. The raster start pixel is entered from the west.
  int[] dx = { 1, 1, 0, -1, -1, -1, 0, 1 };
  int[] dy = { 0, 1, 1, 1, 0, -1, -1, -1 };
  int x = startX;
  int y = startY;
  int cameFrom = 4;
  int firstX = -1;
  int firstY = -1;
  int guard = 0;
  int maxGuard = w * h;

  while (guard < maxGuard) {
    pts.add(new PVector(x + 0.5, y + 0.5));
    int startDir = (cameFrom + 1) % 8;
    boolean found = false;
    int moved = -1;
    for (int k = 0; k < 8; k++) {
      int nd = (startDir + k) % 8;
      int nx = x + dx[nd];
      int ny = y + dy[nd];
      if (nx < 0 || ny < 0 || nx >= w || ny >= h) continue;
      if (mask[ny * w + nx]) {
        x = nx;
        y = ny;
        cameFrom = (nd + 4) % 8;
        moved = nd;
        found = true;
        break;
      }
    }
    if (!found) break;
    if (firstX < 0) {
      firstX = x;
      firstY = y;
    }
    // Jacob's criterion: stop only when the walk re-enters the start pixel
    // and the next boundary step would repeat the first move.
    if (x == startX && y == startY && pts.size() > 2) {
      int peekDir = (cameFrom + 1) % 8;
      int nextX = -1;
      int nextY = -1;
      for (int k = 0; k < 8; k++) {
        int nd = (peekDir + k) % 8;
        int nx = x + dx[nd];
        int ny = y + dy[nd];
        if (nx < 0 || ny < 0 || nx >= w || ny >= h) continue;
        if (mask[ny * w + nx]) {
          nextX = nx;
          nextY = ny;
          break;
        }
      }
      if (nextX == firstX && nextY == firstY) break;
    }
    guard++;
  }
  println("contour steps: " + pts.size() + " first move " + firstX + "," + firstY);
  return pts;
}

ArrayList<PVector> rdp(ArrayList<PVector> pts, float epsilon) {
  if (pts.size() < 3) return pts;
  boolean[] keep = new boolean[pts.size()];
  keep[0] = true;
  keep[pts.size() - 1] = true;
  rdpSection(pts, 0, pts.size() - 1, epsilon, keep);
  ArrayList<PVector> out = new ArrayList<PVector>();
  for (int i = 0; i < pts.size(); i++) {
    if (keep[i]) out.add(pts.get(i));
  }
  // Drop a duplicated closing point if the contour wrapped.
  if (out.size() > 2) {
    PVector a = out.get(0);
    PVector b = out.get(out.size() - 1);
    if (dist(a.x, a.y, b.x, b.y) < 0.75) out.remove(out.size() - 1);
  }
  return out;
}

void rdpSection(ArrayList<PVector> pts, int start, int end, float epsilon, boolean[] keep) {
  if (end <= start + 1) return;
  PVector a = pts.get(start);
  PVector b = pts.get(end);
  float maxDist = -1;
  int index = -1;
  for (int i = start + 1; i < end; i++) {
    float d = pointLineDistance(pts.get(i), a, b);
    if (d > maxDist) {
      maxDist = d;
      index = i;
    }
  }
  if (maxDist > epsilon && index > 0) {
    keep[index] = true;
    rdpSection(pts, start, index, epsilon, keep);
    rdpSection(pts, index, end, epsilon, keep);
  }
}

float pointLineDistance(PVector p, PVector a, PVector b) {
  float vx = b.x - a.x;
  float vy = b.y - a.y;
  float len = sqrt(vx * vx + vy * vy);
  if (len < 1e-6) return dist(p.x, p.y, a.x, a.y);
  return abs(vy * p.x - vx * p.y + b.x * a.y - b.y * a.x) / len;
}

ArrayList<PVector> chaikin(ArrayList<PVector> pts, int iterations) {
  ArrayList<PVector> cur = pts;
  for (int n = 0; n < iterations; n++) {
    ArrayList<PVector> next = new ArrayList<PVector>();
    int m = cur.size();
    for (int i = 0; i < m; i++) {
      PVector p = cur.get(i);
      PVector q = cur.get((i + 1) % m);
      next.add(new PVector(0.75 * p.x + 0.25 * q.x, 0.75 * p.y + 0.25 * q.y));
      next.add(new PVector(0.25 * p.x + 0.75 * q.x, 0.25 * p.y + 0.75 * q.y));
    }
    cur = next;
  }
  return cur;
}

float[] maskCentroid(boolean[] mask, int w, int h) {
  double sx = 0;
  double sy = 0;
  int n = 0;
  for (int y = 0; y < h; y++) {
    for (int x = 0; x < w; x++) {
      if (!mask[y * w + x]) continue;
      sx += x + 0.5;
      sy += y + 0.5;
      n++;
    }
  }
  if (n == 0) return new float[] { 0, 0 };
  return new float[] { (float)(sx / n), (float)(sy / n) };
}

float[] maskBounds(boolean[] mask, int w, int h) {
  int minX = w, minY = h, maxX = -1, maxY = -1;
  for (int y = 0; y < h; y++) {
    for (int x = 0; x < w; x++) {
      if (!mask[y * w + x]) continue;
      if (x < minX) minX = x;
      if (y < minY) minY = y;
      if (x > maxX) maxX = x;
      if (y > maxY) maxY = y;
    }
  }
  return new float[] { minX, minY, maxX, maxY };
}

void saveMaskPreview() {
  PImage maskImg = createImage(imgW, imgH, RGB);
  maskImg.loadPixels();
  for (int i = 0; i < filled.length; i++) {
    maskImg.pixels[i] = filled[i] ? color(112, 48, 140) : color(255);
  }
  maskImg.updatePixels();
  maskImg.save(OUT_DIR + "/heart_mask.png");
}

void saveOutputs(float[] centroid, float[] box) {
  String[] svg = new String[12 + vectorContour.size()];
  int s = 0;
  svg[s++] = "<?xml version=\"1.0\" encoding=\"UTF-8\"?>";
  svg[s++] = "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"" + imgW + "\" height=\"" + imgH + "\" viewBox=\"0 0 " + imgW + " " + imgH + "\">";
  svg[s++] = "  <title>Vectorized heart from video 1</title>";
  svg[s++] = "  <path fill=\"#7a3d9a\" fill-rule=\"evenodd\" d=\"" + svgPath(vectorContour) + "\"/>";
  svg[s++] = "</svg>";
  String[] svgTrim = new String[s];
  arrayCopy(svg, svgTrim, s);
  saveStrings(OUT_DIR + "/heart.svg", svgTrim);

  // Cropped SVG in heart-local coordinates, origin at the contour bounds.
  float pad = 8;
  float localW = (box[2] - box[0]) + pad * 2;
  float localH = (box[3] - box[1]) + pad * 2;
  ArrayList<PVector> local = new ArrayList<PVector>();
  for (PVector p : vectorContour) {
    local.add(new PVector(p.x - box[0] + pad, p.y - box[1] + pad));
  }
  String[] localSvg = new String[5];
  localSvg[0] = "<?xml version=\"1.0\" encoding=\"UTF-8\"?>";
  localSvg[1] = "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"" + nf(localW, 0, 2) + "\" height=\"" + nf(localH, 0, 2) + "\" viewBox=\"0 0 " + nf(localW, 0, 2) + " " + nf(localH, 0, 2) + "\">";
  localSvg[2] = "  <title>Vectorized heart, cropped</title>";
  localSvg[3] = "  <path fill=\"#7a3d9a\" d=\"" + svgPath(local) + "\"/>";
  localSvg[4] = "</svg>";
  saveStrings(OUT_DIR + "/heart_cropped.svg", localSvg);

  ArrayList<String> json = new ArrayList<String>();
  json.add("{");
  json.add("  \"source\": \"video 1 frame 0\",");
  json.add("  \"engine\": \"Processing 4.5.8\",");
  json.add("  \"image_width\": " + imgW + ",");
  json.add("  \"image_height\": " + imgH + ",");
  json.add("  \"coordinate_system\": \"origin top-left, x right, y down, pixels\",");
  json.add("  \"centroid\": {\"x\": " + nf(centroid[0], 0, 3) + ", \"y\": " + nf(centroid[1], 0, 3) + "},");
  json.add("  \"bounds\": {\"min_x\": " + box[0] + ", \"min_y\": " + box[1] + ", \"max_x\": " + box[2] + ", \"max_y\": " + box[3] + "},");
  json.add("  \"raw_contour_points\": " + rawContour.size() + ",");
  json.add("  \"vector_points\": " + vectorContour.size() + ",");
  json.add("  \"path\": [");
  for (int i = 0; i < vectorContour.size(); i++) {
    PVector p = vectorContour.get(i);
    String comma = (i + 1 < vectorContour.size()) ? "," : "";
    json.add("    {\"x\": " + nf(p.x, 0, 3) + ", \"y\": " + nf(p.y, 0, 3) + "}" + comma);
  }
  json.add("  ]");
  json.add("}");
  saveStrings(OUT_DIR + "/heart.json", json.toArray(new String[0]));
}

String svgPath(ArrayList<PVector> pts) {
  StringBuilder sb = new StringBuilder();
  for (int i = 0; i < pts.size(); i++) {
    PVector p = pts.get(i);
    if (i == 0) sb.append("M ");
    else sb.append(" L ");
    sb.append(nf(p.x, 0, 2)).append(" ").append(nf(p.y, 0, 2));
  }
  sb.append(" Z");
  return sb.toString();
}

void drawPreview(float[] centroid) {
  background(255);
  image(src, 0, 0);

  // Right panel: vector heart on a clean ground, plus the source outline.
  pushMatrix();
  translate(imgW, 0);
  backgroundPanel();
  noFill();
  stroke(40);
  strokeWeight(1);
  // faint source frame reference is omitted; draw the vector at source coordinates
  fill(122, 61, 154);
  stroke(70, 24, 96);
  strokeWeight(2);
  beginShape();
  for (PVector p : vectorContour) vertex(p.x, p.y);
  endShape(CLOSE);

  noFill();
  stroke(20, 140, 90);
  strokeWeight(1.5);
  beginShape();
  for (int i = 0; i < rawContour.size(); i += 2) {
    PVector p = rawContour.get(i);
    vertex(p.x, p.y);
  }
  endShape(CLOSE);

  stroke(220, 40, 40);
  strokeWeight(2);
  line(centroid[0] - 10, centroid[1], centroid[0] + 10, centroid[1]);
  line(centroid[0], centroid[1] - 10, centroid[0], centroid[1] + 10);
  popMatrix();

  // Overlay the vector on the original photo.
  noFill();
  stroke(0, 220, 255);
  strokeWeight(2);
  beginShape();
  for (PVector p : vectorContour) vertex(p.x, p.y);
  endShape(CLOSE);
}

void backgroundPanel() {
  noStroke();
  fill(248, 244, 236);
  rect(0, 0, imgW, imgH);
}
