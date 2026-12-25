// Record the picture-center coordinate of every frame in video 2.
// Frame center is (width/2, height/2) in pixel coordinates, origin at the top-left.
// While the purple heart is still in view, its centroid is saved beside that center.

String FRAME_DIR = "/tmp/v2all";
String OUT_DIR;
int EXPECTED_W = 720;
int EXPECTED_H = 1280;
float FPS = 30.0;

void setup() {
  size(720, 1280, JAVA2D);
  pixelDensity(1);
  OUT_DIR = sketchPath("../output");
  java.io.File outFolder = new java.io.File(OUT_DIR);
  if (!outFolder.exists()) outFolder.mkdirs();
  if (args != null && args.length > 0) FRAME_DIR = args[0];

  String[] names = listFrameNames(FRAME_DIR);
  if (names == null || names.length == 0) {
    println("ERROR: no frames in " + FRAME_DIR);
    exit();
    return;
  }

  ArrayList<String> jsonFrames = new ArrayList<String>();
  ArrayList<String> csv = new ArrayList<String>();
  csv.add("frame,time_sec,width,height,center_x,center_y,center_nx,center_ny,heart_visible,heart_center_x,heart_center_y");

  float centerX = EXPECTED_W / 2.0;
  float centerY = EXPECTED_H / 2.0;
  int visibleCount = 0;
  boolean trackingHeart = true;
  float prevHeartX = 0;
  float prevHeartY = 0;

  for (int i = 0; i < names.length; i++) {
    PImage frame = loadImage(FRAME_DIR + "/" + names[i]);
    if (frame == null) {
      println("ERROR: cannot load " + names[i]);
      exit();
      return;
    }
    if (frame.width != EXPECTED_W || frame.height != EXPECTED_H) {
      println("ERROR: unexpected frame size " + frame.width + "x" + frame.height + " at " + names[i]);
      exit();
      return;
    }

    centerX = frame.width / 2.0;
    centerY = frame.height / 2.0;
    float[] heart = trackingHeart ? heartCentroid(frame) : null;
    boolean visible = heart != null;
    if (visible && visibleCount > 0) {
      float jump = dist(heart[0], heart[1], prevHeartX, prevHeartY);
      if (jump > 90) visible = false;
    }
    if (visible) {
      visibleCount++;
      prevHeartX = heart[0];
      prevHeartY = heart[1];
    } else {
      trackingHeart = false;
      heart = null;
    }

    float t = i / FPS;
    String heartX = visible ? nf(heart[0], 0, 3) : "";
    String heartY = visible ? nf(heart[1], 0, 3) : "";
    csv.add(i + "," + nf(t, 0, 4) + "," + frame.width + "," + frame.height + ","
      + nf(centerX, 0, 3) + "," + nf(centerY, 0, 3) + ","
      + nf(centerX / frame.width, 0, 6) + "," + nf(centerY / frame.height, 0, 6) + ","
      + visible + "," + heartX + "," + heartY);

    String heartJson = visible
      ? "{\"x\": " + nf(heart[0], 0, 3) + ", \"y\": " + nf(heart[1], 0, 3) + "}"
      : "null";
    String comma = (i + 1 < names.length) ? "," : "";
    jsonFrames.add("    {\"frame\": " + i
      + ", \"time_sec\": " + nf(t, 0, 4)
      + ", \"center_x\": " + nf(centerX, 0, 3)
      + ", \"center_y\": " + nf(centerY, 0, 3)
      + ", \"heart_visible\": " + visible
      + ", \"heart_center\": " + heartJson
      + "}" + comma);

    if (i == 0 || i == 60 || i == names.length - 1) {
      saveAnnotated(frame, i, centerX, centerY, heart);
    }

    if (i % 50 == 0) println("frame " + i + " center " + centerX + "," + centerY);
  }

  ArrayList<String> json = new ArrayList<String>();
  json.add("{");
  json.add("  \"source\": \"video 2\",");
  json.add("  \"engine\": \"Processing 4.5.8\",");
  json.add("  \"frame_count\": " + names.length + ",");
  json.add("  \"fps\": " + FPS + ",");
  json.add("  \"width\": " + EXPECTED_W + ",");
  json.add("  \"height\": " + EXPECTED_H + ",");
  json.add("  \"coordinate_system\": \"origin top-left, x right, y down, pixels\",");
  json.add("  \"picture_center\": {");
  json.add("    \"x\": " + nf(centerX, 0, 3) + ",");
  json.add("    \"y\": " + nf(centerY, 0, 3) + ",");
  json.add("    \"nx\": " + nf(centerX / EXPECTED_W, 0, 6) + ",");
  json.add("    \"ny\": " + nf(centerY / EXPECTED_H, 0, 6));
  json.add("  },");
  json.add("  \"note\": \"Every frame of this video is 720x1280, so the picture center stays at (360, 640). heart_center is the compact purple heart blob while it remains in view.\",");
  json.add("  \"heart_visible_frames\": " + visibleCount + ",");
  json.add("  \"frames\": [");
  json.addAll(jsonFrames);
  json.add("  ]");
  json.add("}");

  saveStrings(OUT_DIR + "/video2_frame_centers.json", json.toArray(new String[0]));
  saveStrings(OUT_DIR + "/video2_frame_centers.csv", csv.toArray(new String[0]));

  println("saved " + names.length + " frame centers; heart visible on " + visibleCount + " frames");
  exit();
}

void draw() {}

String[] listFrameNames(String dir) {
  java.io.File folder = new java.io.File(dir);
  String[] names = folder.list();
  if (names == null) return null;
  ArrayList<String> pngs = new ArrayList<String>();
  for (String name : names) {
    if (name.endsWith(".png")) pngs.add(name);
  }
  java.util.Collections.sort(pngs);
  return pngs.toArray(new String[0]);
}

float[] heartCentroid(PImage frame) {
  frame.loadPixels();
  int w = frame.width;
  int h = frame.height;
  boolean[] purple = new boolean[w * h];
  for (int i = 0; i < frame.pixels.length; i++) {
    int c = frame.pixels[i];
    int r = (c >> 16) & 0xFF;
    int g = (c >> 8) & 0xFF;
    int b = c & 0xFF;
    purple[i] = r > 70 && b > 70 && (r - g) > 25 && (b - g) > 15 && (r + b - 2 * g) > 50;
  }

  // Later frames also contain pink keys and other colored objects. Keep only a
  // compact purple blob, which is the drawn heart, including when it is partly
  // cut off at the bottom edge.
  boolean[] seen = new boolean[w * h];
  int[] stack = new int[w * h];
  int bestCount = 0;
  double bestX = 0;
  double bestY = 0;

  for (int start = 0; start < purple.length; start++) {
    if (!purple[start] || seen[start]) continue;
    int sp = 0;
    stack[sp++] = start;
    seen[start] = true;
    int count = 0;
    double sx = 0;
    double sy = 0;
    int minX = w, minY = h, maxX = -1, maxY = -1;
    while (sp > 0) {
      int p = stack[--sp];
      int x = p % w;
      int y = p / w;
      count++;
      sx += x + 0.5;
      sy += y + 0.5;
      if (x < minX) minX = x;
      if (y < minY) minY = y;
      if (x > maxX) maxX = x;
      if (y > maxY) maxY = y;
      for (int dy = -1; dy <= 1; dy++) {
        for (int dx = -1; dx <= 1; dx++) {
          if (dx == 0 && dy == 0) continue;
          int xx = x + dx;
          int yy = y + dy;
          if (xx < 0 || yy < 0 || xx >= w || yy >= h) continue;
          int q = yy * w + xx;
          if (purple[q] && !seen[q]) {
            seen[q] = true;
            stack[sp++] = q;
          }
        }
      }
    }
    int bw = maxX - minX + 1;
    int bh = maxY - minY + 1;
    boolean compact = count >= 800 && bw >= 28 && bh >= 28 && bw <= 220 && bh <= 220;
    if (compact && count > bestCount) {
      bestCount = count;
      bestX = sx / count;
      bestY = sy / count;
    }
  }

  if (bestCount == 0) return null;
  return new float[] { (float)bestX, (float)bestY };
}

void saveAnnotated(PImage frame, int index, float cx, float cy, float[] heart) {
  PGraphics pg = createGraphics(frame.width, frame.height, JAVA2D);
  pg.beginDraw();
  pg.image(frame, 0, 0);
  pg.stroke(255, 40, 40);
  pg.strokeWeight(3);
  pg.line(cx - 28, cy, cx + 28, cy);
  pg.line(cx, cy - 28, cx, cy + 28);
  pg.noFill();
  pg.ellipse(cx, cy, 18, 18);
  pg.fill(255);
  pg.noStroke();
  pg.textSize(22);
  pg.text("center " + nf(cx, 0, 1) + ", " + nf(cy, 0, 1), 16, 36);
  if (heart != null) {
    pg.stroke(40, 220, 255);
    pg.strokeWeight(3);
    pg.line(heart[0] - 18, heart[1], heart[0] + 18, heart[1]);
    pg.line(heart[0], heart[1] - 18, heart[0], heart[1] + 18);
  }
  pg.endDraw();
  pg.save(OUT_DIR + "/video2_center_frame_" + nf(index, 4) + ".png");
}
