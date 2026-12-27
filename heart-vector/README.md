# 心形矢量化与画面中心坐标

用 Processing 4.5.8 处理两段竖屏视频。

## 1. 视频 1 心形矢量化

源视频第 0 帧里，横线笔记本上有一枚紫色手绘心形。`VectorizeHeart` 读取该帧，按紫色墨迹生成实心遮罩，描出外轮廓，再简化成矢量路径。

输出：

- `output/heart.svg`：放在 720×1280 画面坐标中的心形
- `output/heart_cropped.svg`：裁切后的心形
- `output/heart.json`：轮廓点、重心和包围盒
- `output/heart_mask.png`：实心遮罩
- `output/heart_preview.png`：原图描边对照，以及单独画出的矢量心形

坐标原点在画面左上角，x 向右，y 向下，单位是像素。

## 2. 视频 2 画面中心坐标

视频 2 共 374 帧，每帧都是 720×1280。画面中心因此始终是：

- 像素坐标：`(360, 640)`
- 归一化坐标：`(0.5, 0.5)`

`RecordFrameCenter` 逐帧读取画面并写入：

- `output/video2_frame_centers.json`
- `output/video2_frame_centers.csv`

同一文件里还记录了紫色心形仍在画面中时的重心。心形在第 0–102 帧可见，之后镜头离开纸面。

核对图：

- `output/video2_center_frame_0000.png`
- `output/video2_center_frame_0060.png`
- `output/video2_center_frame_0373.png`

红十字是画面中心，青十字是当时的心形重心。

## 3. 视频 2 坐标轨迹

`VisualizeTrajectory` 读取 `output/video2_frame_centers.csv`，把记录下来的位置画回视频 2：

- 红十字：画面中心，始终在 `(360, 640)`
- 青线：心形重心在第 0–102 帧里的移动轨迹
- 心形离开画面后，只保留画面中心。先前记下的画面坐标不再画到后面的镜头上

输出：

- `output/video2_trajectory_overview.png`：整段心形重心轨迹
- `output/video2_trajectory_frame_0000.png` 等核对帧

成片写在 `output/video2_trajectory.mp4`。索引放在文件开头，方便浏览器直接播放。

```bash
processing cli --sketch="$PWD/heart-vector/VisualizeTrajectory" --run
ffmpeg -y -framerate 30 -start_number 0 -i /tmp/v2traj/frame_%04d.png \
  -i video2.mp4 -map 0:v:0 -map 1:a:0 \
  -c:v libx264 -profile:v main -level 3.1 -pix_fmt yuv420p -bf 0 \
  -colorspace bt709 -color_primaries bt709 -color_trc bt709 \
  -c:a aac -b:a 128k -ac 2 -movflags +faststart \
  heart-vector/output/video2_trajectory.mp4
```

## 重新运行

需要本机已安装 Processing 4，以及 `ffmpeg`。

```bash
# 视频 1：导出第 0 帧
ffmpeg -y -i video1.mp4 -vf "select=eq(n\,0)" -frames:v 1 \
  heart-vector/VectorizeHeart/data/video1_frame0.png

# 视频 2：导出全部帧
mkdir -p /tmp/v2all
ffmpeg -y -i video2.mp4 -map 0:v:0 -f image2 -start_number 0 /tmp/v2all/frame_%04d.png

processing cli --sketch="$PWD/heart-vector/VectorizeHeart" --run
processing cli --sketch="$PWD/heart-vector/RecordFrameCenter" --run
```

`RecordFrameCenter` 默认读取 `/tmp/v2all`，也可以把帧目录作为参数传给草图。两个草图都把结果写到 `heart-vector/output`。
