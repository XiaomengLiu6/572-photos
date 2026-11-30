# Magic Painting Window

A MATLAB-based video processing project that tracks a moving physical ring and applies a spring-like green color transformation to the scene inside its opening while preserving the original scene outside the ring. The mask follows changes in the ring's position, size, and orientation throughout the video.

## Project Overview

The input is a 13.51-second outdoor video recorded with a stationary camera. The ring moves horizontally and vertically and changes its apparent shape slightly as its angle changes. The project initially uses circular Hough transform detection, then improves boundary alignment and tracking stability through robust ellipse fitting.

| Video property | Value |
| --- | --- |
| Input format | MOV |
| Resolution (width × height) | 1080 × 1920 |
| Frame rate | Approximately 29.97 FPS |
| Duration | 13.51 seconds |
| Number of frames | 405 |
| Output format | MP4 |

## Video Demonstration

The final processed video will be available on YouTube rather than stored in this GitHub repository.

**YouTube link:** [Watch the final Magic Painting Window video]([INSERT_YOUTUBE_LINK_HERE](https://youtube.com/shorts/VlEaj79VLgw?feature=share))

The final video can also be reproduced locally by running the MATLAB script as described below.

## Files

| File | Description |
| --- | --- |
| `final.m` | Main MATLAB script, including the tracking and video processing algorithms and local helper functions. |
| `IMG_28081.mov` | Original input video. |
| `ellipseTracking.mat` | Saved ellipse tracking parameters used to reproduce the final result. |
| `README.md` | Project documentation and instructions for reproducing the final video. |

The input video and tracking data are hosted in the [Final Project folder](https://github.com/XiaomengLiu6/572-photos/tree/main/Final%20Project) of the GitHub repository. The script automatically downloads these files if they are not already present in the MATLAB current folder.

The processed video (`MagicPainting_Spring.mp4`) is not included in the repository. It is generated locally when the MATLAB script is executed.

## Requirements

- MATLAB with Image Processing Toolbox.
- A MATLAB version supporting local functions in scripts, `drawellipse`, and implicit array expansion (R2018b or later is recommended).
- Support for reading the input MOV video and writing MPEG-4 video on the operating system.
- Internet access to GitHub for downloading the input video and saved tracking data.
- A writable MATLAB current folder.

## How to Run

1. Download the main MATLAB script (`final.m`).
2. Place the script in a writable folder and set that folder as the MATLAB Current Folder.
3. Open the script in MATLAB and ensure that `useSavedTracking = true;` is set in Step 7.
4. Click **Run**, or execute the script from the Command Window:

   ```matlab
   final
   ```

5. The script downloads the original video if needed, displays the initial circle detection and sample-frame filtering experiments, and downloads and loads the saved ellipse tracking data.
6. The processed video is generated as `MagicPainting_Spring.mp4` in the MATLAB Current Folder. The script opens the result using `implay`.

To replay the output later:

```matlab
implay('MagicPainting_Spring_V2.mp4');
```

### Tracking Modes

The program supports two execution modes controlled by `useSavedTracking` in Step 7.

| Setting | Description |
| --- | --- |
| `useSavedTracking = true;` | Default mode. Downloads the saved tracking data if necessary and generates the final video without manual ellipse selection. |
| `useSavedTracking = false;` | Runs the original ellipse tracking algorithm, corrects missing detections, smooths the trajectory, and saves new tracking results locally. |

In the second mode, draw an ellipse along the **inner boundary** of the ring when prompted, adjust its position and shape, and double-click to confirm. Additional manual corrections may be requested when automatic tracking fails. This mode overwrites the local `ellipseTracking.mat` file, but does not modify the file on GitHub.

## Methodology

### 1. Video Input and Frame Extraction

The program uses `VideoReader` to read the original video and extract individual RGB frames. Sample frames at 0 and 3 seconds are displayed to demonstrate the initial image processing approach.

### 2. Initial Circle Detection

The sample frames are converted to grayscale and smoothed using a Gaussian filter. MATLAB's `imfindcircles` function detects circular candidates using a radius range of 175–215 pixels, bright object polarity, and a sensitivity of 0.95. The strongest candidate is used to generate a binary circular mask and demonstrate the initial color filtering approach.

This initial approach can produce inaccurate boundaries and sudden jumps when the ring appears elliptical or when background features interfere with circle detection.

### 3. Robust Ellipse Tracking

The final tracking algorithm represents the inner opening using five parameters:

```text
[cx, cy, a, b, theta]
```

Here, `cx` and `cy` are the ellipse center coordinates, `a` and `b` are its semiaxis lengths, and `theta` is its rotation angle in radians.

The tracking procedure consists of:

- Manual initialization of the inner ellipse in the first frame.
- Motion prediction using previous valid detections.
- Local boundary searches along 72 radial directions.
- Robust ellipse fitting using `fminsearch` and an outlier-resistant loss function.
- Validation of the fitted ellipse using parameter constraints, boundary residuals, and angular coverage.
- Manual correction when consecutive automatic detections fail.
- Linear interpolation of missing tracking parameters and light centered temporal smoothing.

The tracking file stores three matrices: `track` (accepted tracking results), `correctedTrack` (after interpolation), and `smoothTrack` (after smoothing). The final video is rendered using `smoothTrack`.

### 4. Feathered Elliptical Mask

For each video frame, the ellipse parameters are used to calculate the normalized distance of each pixel from the ellipse center in rotated coordinates. Pixels inside the ellipse receive the spring color transformation, while pixels outside remain unchanged before video encoding. A three-pixel feathering width provides a gradual transition along the inner boundary.

### 5. Spring Color Transformation

The final filter combines selective color adjustment in HSV (hue, saturation, value) space with global RGB channel enhancement. The goal is to give the outdoor scene a spring-like appearance inside the ring without making the vegetation look artificially green.

The original RGB frame is converted to double precision and then to HSV. Pixels with hue values between 0.02 and 0.40 and saturation greater than 0.08 are selected as vegetation-like colors. Their hues are shifted toward green using a weighted combination of the original hue and a target hue of 0.28. Saturation and brightness are adjusted across the frame before conversion back to RGB. A moderate RGB adjustment then enhances green throughout the window, not just in the selected yellow and brown regions.

| Parameter | Final value |
| --- | --- |
| Selected hue range | 0.02–0.40 |
| Minimum saturation threshold | 0.08 (exclusive) |
| Target hue | 0.28 |
| Hue shifting strength | 65% |
| Saturation multiplier | 1.25 |
| Brightness (HSV value) multiplier | 1.08 |
| Red multiplier | 0.97 |
| Green multiplier | 1.12 |
| Blue multiplier | 0.95 |

The intensity of the spring color transformation was deliberately restrained. Stronger green enhancement was tested and produced a more obvious seasonal contrast, but the result appeared less natural. The final parameters balance a distinguishable spring-like appearance with preservation of the original scene's textures, shadows, lighting, and color variation.

The transformed values are clipped to the range [0, 1]. The transformed image and original image are combined using the feathered elliptical mask:

```text
Output = Original × (1 − Mask) + SpringFrame × Mask
```

The resulting image is converted back to an 8-bit RGB frame. Although the color transformation is calculated for the entire frame, alpha blending restricts the visible effect to the inside of the ellipse. The sample-frame demonstration in Step 6 may use a different color adjustment from the final video filter in Step 7C.

### 6. Video Reconstruction

The processed frames are written using `VideoWriter` with the MPEG-4 profile, the original video frame rate, and a quality setting of 100. The output retains the original frame dimensions and is generated without magnification.

## Results and Development Process

The initial circular detection method returned at least one candidate in all 405 frames, but this did not guarantee correct localization. Visual inspection revealed occasional boundary misalignment and sudden jumps of the filtered region, particularly near the top of the video.

Temporal smoothing and magnification were explored during development. Magnification was removed because it did not provide the desired visual effect. The final method replaces independent circular detection during rendering with saved parameters from robust ellipse tracking, improving the visual alignment and stability of the magic window.

The original warm RGB filter was subsequently replaced by a spring-green effect. Selective HSV adjustment alone produced a subtle change, while stronger combined HSV and RGB enhancement appeared overly green. A moderated combination was chosen as the final effect to make the seasonal contrast visible without sacrificing a natural appearance. The saved ellipse tracking parameters were reused for these color experiments.

## Limitations

- The saved tracking data is specific to `IMG_28081.mov` and should not be used with a different video or a modified frame sequence.
- Generating new tracking data requires manual initialization and may require additional corrections.
- The initial sample-frame experiments still execute before the saved tracking mode; a failed sample-frame detection can stop the script.
- The script relies on compatible video codecs and access to the GitHub-hosted files when they are not available locally.
- The spring effect is a color transformation rather than a reconstruction of actual vegetation growth; hue-based selection can also affect non-vegetation pixels with similar colors.
- The original audio track is not preserved by the video reconstruction process.
- The final improvement was assessed visually; a quantitative ellipse localization accuracy measurement is not reported.
