# Spatial Video Tools

A local Gradio web UI that turns any photo into a 3D spatial MP4 — two modes:

- **DepthFlow (AI Parallax)** — uses AI depth estimation (DepthAnything V2) to create a true parallax effect from a single photo.
- **Single Photo (4-directional orbit)** — smoothly pans your photo in a 4-directional circle to simulate depth, no AI required.

> This project combines two open-source tools and wraps them in a unified browser UI for personal use on macOS (Apple Silicon). See [Credits & Licenses](#credits--licenses) below.

---

## Preview

![Web UI running locally](assets/screenshot.png)

**Demo output — spatial parallax effect:**

<video src="assets/demo.mov" controls width="100%"></video>

---

## Requirements

- macOS on Apple Silicon (M1/M2/M3/M4)
- Python 3.10+
- [ffmpeg](https://ffmpeg.org/) — `brew install ffmpeg`
- [uv](https://github.com/astral-sh/uv) (fast Python package manager) — `brew install uv`

---

## Setup

### 1. Clone this repo

```bash
git clone https://github.com/rabiyasalehjee/spatial-photo-to-video.git
cd spatial-photo-to-video
```

### 2. Create the Python virtual environment and install dependencies

```bash
uv venv .venv --python 3.13
uv pip install -e .
```

> The first time you run a DepthFlow generation it will download the DepthAnything V2 AI model (~400 MB). Subsequent runs use the cached model.

### 3. Make sure spatial-tool is executable

```bash
chmod +x spatial-tool
```

---

## Running the Web UI

```bash
./start_webui.sh
```

Then open your browser at: **http://127.0.0.1:7860**

Pick a tab, drop in your photo, adjust the sliders, and click Generate.

> **Why use `start_webui.sh` and not `python webui.py` directly?**
> On some Macs a system proxy (`HTTP_PROXY=127.0.0.1:xxxx`) intercepts localhost connections and causes Gradio to crash with a 502 error. The script clears those proxy variables before launching so everything works reliably.

### Stopping the server

Press `Ctrl+C` in the terminal.

---

## Slider Reference

| Slider | Applies to | Range | Description |
|---|---|---|---|
| Duration | All | 3–30 s | Length of the output video |
| Effect Strength | Single Photo | 2–15 % | How far the camera pans |
| Loop Cycles | All | 1–6 | How many times the motion repeats |
| Quality | DepthFlow | 0–100 | Video compression quality |

---

## Command-Line Usage (Optional)

If you prefer the terminal over the browser UI:

**Single photo (4-directional orbit):**
```bash
./spatial-tool \
  --singleImage /path/to/photo.jpg \
  --outputVideo ~/Desktop/output.mp4 \
  --video-duration 8 \
  --video-cycles 2 \
  --pan-fraction 0.06
```

**DepthFlow (AI parallax):**
```bash
source .venv/bin/activate
depthflow input --image /path/to/photo.jpg \
  da2 circle main \
  --output ~/Desktop/output.mp4 \
  --time 10
```

---

## Building spatial-tool from Source

A pre-built Apple Silicon binary is included as `spatial-tool`. If you want to build it yourself from the Swift source in `WritingSpatialPhotos/`:

```bash
cd WritingSpatialPhotos
swift build -c release
cp .build/arm64-apple-macosx/release/WritingSpatialPhotos ../spatial-tool
```

Requires Xcode Command Line Tools (`xcode-select --install`).

---

## Project Structure

```
spatial-photo-to-video/
├── webui.py                  # Gradio web UI (custom — wraps both tools)
├── start_webui.sh            # Launch script (clears proxy vars)
├── spatial-tool              # Pre-built Apple Silicon binary
├── pyproject.toml            # Python package definition (DepthFlow)
├── assets/
│   ├── screenshot.png        # Web UI screenshot
│   └── demo.mov              # Sample output video
├── depthflow/                # DepthFlow source (AI depth estimation)
│   ├── scene.py
│   ├── animation.py
│   ├── state.py
│   ├── estimators/           # Depth model backends (DA2, DepthPro, etc.)
│   └── resources/            # GLSL shaders and assets
├── examples/                 # DepthFlow CLI usage examples
├── WritingSpatialPhotos/     # Swift source for spatial-tool (Apple sample code)
│   ├── Package.swift
│   ├── WritingSpatialPhotos/
│   │   ├── WritingSpatialPhotos.swift
│   │   ├── SingleImageSpatialConverter.swift
│   │   ├── SpatialPhotoConverter.swift
│   │   └── StereoToVideoConverter.swift
│   ├── LICENSE.txt
│   └── ACKNOWLEDGEMENTS.txt
└── LICENSES.md               # Full license attributions
```

---

## Credits & Licenses

This project is a **personal integration** of two separate open-source projects. No original upstream code was modified beyond adding `webui.py` and `start_webui.sh`.

### DepthFlow
- **Repository:** https://github.com/BrokenSource/DepthFlow
- **Author:** Tremeschin / BrokenSource
- **License:** GNU Affero General Public License v3.0 (AGPL-3.0)
- **Used as:** Python package installed via pip. `webui.py` calls the `depthflow` CLI it installs into `.venv/bin/`.
- The AGPL-3.0 license text is available in the DepthFlow upstream repository and via `pip show depthflow`.

### WritingSpatialPhotos (Apple Sample Code)
- **Repository:** https://developer.apple.com/documentation/imageio/writing-spatial-photos
- **Author:** Apple Inc.
- **License:** MIT-style (see `WritingSpatialPhotos/LICENSE.txt`)
- **Used as:** Source for the `spatial-tool` Swift CLI binary included in this repo. The source is included unmodified in `WritingSpatialPhotos/` in compliance with the license's copyright notice requirement.

### This repo (webui.py + start_webui.sh)
- **Author:** rabiyasalehjee
- **License:** MIT
- These two files are original work that glue the above tools together. They contain no code copied from either upstream project.

See `LICENSES.md` for the full license texts.
