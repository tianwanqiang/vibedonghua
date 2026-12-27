// Draw the positions recorded from video 2 back onto the same frames.
// Red mark: picture center, fixed at (360, 640).
// Cyan trail: heart centroid while the drawing stays in view.

String FRAME_DIR = "/tmp/v2all";
String CSV_PATH;
String OUT_DIR;
String FRAME_OUT = "/tmp/v2traj";
int EXPECTED_W = 720;
int EXPECTED_H = 1280;

String[] frameNames;
float[] centerX;
float[] centerY;
boolean[] heartVisible;
float[] heartX;
float[] heartY;
int frameIndex = 0;
PFont labelFont;
PImage overviewBase;

void setup() {
  size(720, 1280, JAVA2D);
  pixelDensity(1);
  OUT_DIR = sketchPath("../output");
  CSV_PATH = OUT_DIR + "/video2_frame_centers.csv";
  if (args != null && args.length > 0) FRAME_DIR = args[0];
  if (args != null && args.length > 1) FRAME_OUT = args[1];

  java.io.File outFolder = new java.io.File(FRAME_OUT);
  if (!outFolder.exists()) outFolder.mkdirs();

  labelFont = createFont("/usr/share/fonts/truetype/wqy/wqy-microhei.ttc", 28, true);
  textFont(labelFont);

  frameNames = listFrameNames(FRAME_DIR);
  if (frameNames == null || frameNames.length == 0) {
    println("ERROR: no frames in " + FRAME_DIR);
    exit();
    return;
  }
  if (!loadRecords(CSV_PATH, frameNames.length)) {
    exit();
    return;
  }
  println("visualizing " + frameNames.length + " frames");
}

void draw() {
  if (frameIndex >= frameNames.length) {
    saveOverview();
    println("trajectory frames written to " + FRAME_OUT);
    exit();
    return;
  }

  PImage frame = loadImage(FRAME_DIR + "/" + frameNames[frameIndex]);
  if (frame == null || frame.width != EXPECTED_W || frame.height != EXPECTED_H) {
    println("ERROR: bad frame " + frameNames[frameIndex]);
    exit();
    return;
  }

  image(frame, 0, 0);
  // Heart coordinates are picture positions of that frame. After the camera
  // leaves the notebook, those earlier pixels no longer land on the drawing.
  if (heartVisible[frameIndex]) {
    drawTrail(frameIndex);
    drawHeartMark(heartX[frameIndex], heartY[frameIndex]);
  }
  drawPictureCenter(centerX[frameIndex], centerY[frameIndex]);
  drawHud(frameIndex);

  save(FRAME_OUT + "/frame_" + nf(frameIndex, 4) + ".png");
  if (frameIndex == 0 || frameIndex == 40 || frameIndex == 70 || frameIndex == 90 || frameIndex == 100 || frameIndex == frameNames.length - 1) {
    save(OUT_DIR + "/video2_trajectory_frame_" + nf(frameIndex, 4) + ".png");
  }
  if (frameIndex % 50 == 0) println("drew frame " + frameIndex);
  frameIndex++;
}

boolean loadRecords(String path, int expected) {
  String[] lines = loadStrings(path);
  if (lines == null || lines.length < 2) {
    println("ERROR: cannot read " + path);
    return false;
  }
  int n = lines.length - 1;
  if (n != expected) {
    println("ERROR: csv rows " + n + " != frames " + expected);
    return false;
  }
  centerX = new float[n];
  centerY = new float[n];
  heartVisible = new boolean[n];
  heartX = new float[n];
  heartY = new float[n];
  for (int i = 0; i < n; i++) {
    String[] cols = split(lines[i + 1], ',');
    if (cols.length < 11) {
      println("ERROR: bad csv row " + (i + 1));
      return false;
    }
    centerX[i] = float(cols[4]);
    centerY[i] = float(cols[5]);
    heartVisible[i] = cols[8].equals("true");
    if (heartVisible[i]) {
      heartX[i] = float(cols[9]);
      heartY[i] = float(cols[10]);
    }
  }
  return true;
}

void drawTrail(int upTo) {
  noFill();
  stroke(0, 220, 255);
  strokeWeight(4);
  strokeJoin(ROUND);
  strokeCap(ROUND);
  beginShape();
  for (int i = 0; i <= upTo; i++) {
    if (!heartVisible[i]) break;
    vertex(heartX[i], heartY[i]);
  }
  endShape();

  noStroke();
  fill(0, 220, 255);
  for (int i = 0; i <= upTo; i += 10) {
    if (!heartVisible[i]) break;
    ellipse(heartX[i], heartY[i], 8, 8);
  }
}

void drawPictureCenter(float x, float y) {
  stroke(255, 48, 48);
  strokeWeight(3);
  line(x - 26, y, x + 26, y);
  line(x, y - 26, x, y + 26);
  noFill();
  ellipse(x, y, 16, 16);
}

void drawHeartMark(float x, float y) {
  stroke(255);
  strokeWeight(2);
  fill(0, 220, 255);
  ellipse(x, y, 16, 16);
}

void drawHud(int index) {
  noStroke();
  fill(0, 160);
  rect(12, 12, 460, 118, 8);
  fill(255);
  textAlign(LEFT, TOP);
  text("视频2  第 " + index + " 帧", 24, 22);
  text("画面中心  " + nf(centerX[index], 0, 1) + ", " + nf(centerY[index], 0, 1), 24, 54);
  if (heartVisible[index]) {
    fill(120, 240, 255);
    text("心形重心  " + nf(heartX[index], 0, 1) + ", " + nf(heartY[index], 0, 1), 24, 86);
  } else {
    fill(200);
    text("心形已离开画面", 24, 86);
  }
}

void saveOverview() {
  background(18, 18, 22);
  // Plot recorded picture coordinates in the same 720x1280 frame.
  stroke(60);
  strokeWeight(1);
  for (int x = 0; x <= EXPECTED_W; x += 80) line(x, 0, x, EXPECTED_H);
  for (int y = 0; y <= EXPECTED_H; y += 80) line(0, y, EXPECTED_W, y);

  drawPictureCenter(centerX[0], centerY[0]);
  drawTrail(heartVisible.length - 1);
  if (heartVisible[0]) drawHeartMark(heartX[0], heartY[0]);

  int last = -1;
  for (int i = 0; i < heartVisible.length; i++) {
    if (heartVisible[i]) last = i;
  }
  if (last >= 0) {
    noStroke();
    fill(255, 210, 70);
    ellipse(heartX[last], heartY[last], 16, 16);
  }

  noStroke();
  fill(0, 180);
  rect(12, 12, 520, 150, 8);
  fill(255);
  text("视频2 记录坐标轨迹", 24, 22);
  fill(255, 90, 90);
  text("红十字：画面中心，始终在 360, 640", 24, 54);
  fill(120, 240, 255);
  text("青线：心形重心，第 0 到 " + last + " 帧", 24, 86);
  fill(255, 210, 70);
  text("黄点：心形离开前的最后位置", 24, 118);
  save(OUT_DIR + "/video2_trajectory_overview.png");
}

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
