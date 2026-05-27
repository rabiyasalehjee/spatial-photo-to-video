import subprocess
import tempfile
import os
from pathlib import Path
from PIL import Image
import gradio as gr

DEPTHFLOW   = Path(__file__).parent / ".venv" / "bin" / "depthflow"
SPATIAL_TOOL = Path(__file__).parent / "spatial-tool"


# ── DepthFlow tab ─────────────────────────────────────────────────────────────

def generate_depthflow(image, animation, duration, quality):
    if image is None:
        return None, "Please upload an image."

    with Image.open(image) as img:
        width, height = img.size

    with tempfile.NamedTemporaryFile(suffix=".mp4", delete=False) as out:
        output_path = out.name

    cmd = [
        str(DEPTHFLOW),
        "input", "--image", image,
        "da2",
        animation,
        "main",
        "--width", str(width),
        "--height", str(height),
        "--output", output_path,
        "--time", str(duration),
        "--quality", str(quality),
    ]

    try:
        result = subprocess.run(cmd, capture_output=True, text=True, timeout=300)
        if result.returncode != 0:
            return None, f"Error:\n{result.stderr[-2000:]}"
        if not os.path.exists(output_path) or os.path.getsize(output_path) == 0:
            return None, f"No output produced.\n{result.stderr[-2000:]}"
        return output_path, "Done!"
    except subprocess.TimeoutExpired:
        return None, "Timed out after 5 minutes."
    except Exception as e:
        return None, str(e)


# ── Spatial Photo: single image ───────────────────────────────────────────────

def generate_single(image, duration, strength, cycles):
    if image is None:
        return None, "Please upload a photo."

    with tempfile.NamedTemporaryFile(suffix=".mp4", delete=False) as f:
        output = f.name

    cmd = [
        str(SPATIAL_TOOL),
        "--singleImage", image,
        "--outputVideo", output,
        "--video-duration", str(int(duration)),
        "--video-cycles",   str(int(cycles)),
        "--pan-fraction",   str(round(strength / 100, 3)),
    ]

    try:
        result = subprocess.run(cmd, capture_output=True, text=True, timeout=300)
        if result.returncode != 0:
            return None, f"Error:\n{result.stderr[-2000:]}"
        if not os.path.exists(output) or os.path.getsize(output) == 0:
            return None, "No output produced."
        return output, "Done!"
    except subprocess.TimeoutExpired:
        return None, "Timed out after 5 minutes."
    except Exception as e:
        return None, str(e)


# ── Spatial Photo: stereo pair ────────────────────────────────────────────────

def generate_stereo(left, right, duration, cycles):
    if left is None or right is None:
        return None, "Please upload both left and right eye images."

    with tempfile.NamedTemporaryFile(suffix=".mp4", delete=False) as f:
        output = f.name

    cmd = [
        str(SPATIAL_TOOL),
        "--leftImage",  left,
        "--rightImage", right,
        "--outputVideo", output,
        "--video-duration", str(int(duration)),
        "--video-cycles",   str(int(cycles)),
    ]

    try:
        result = subprocess.run(cmd, capture_output=True, text=True, timeout=300)
        if result.returncode != 0:
            return None, f"Error:\n{result.stderr[-2000:]}"
        if not os.path.exists(output) or os.path.getsize(output) == 0:
            return None, "No output produced."
        return output, "Done!"
    except subprocess.TimeoutExpired:
        return None, "Timed out after 5 minutes."
    except Exception as e:
        return None, str(e)


# ── UI ────────────────────────────────────────────────────────────────────────

with gr.Blocks(title="Spatial Video Tools") as app:

    gr.Markdown("# Spatial Video Tools\nTurn any photo into a 3D spatial MP4.")

    with gr.Tabs():

        # Tab 1 — DepthFlow (AI depth estimation)
        with gr.Tab("DepthFlow  (AI Parallax)"):
            gr.Markdown("Uses AI depth estimation to create a true parallax effect from any single photo.")
            with gr.Row():
                with gr.Column():
                    df_img  = gr.Image(type="filepath", label="Input Image")
                    df_anim = gr.Radio(["circle", "horizontal", "vertical"],
                                       value="circle", label="Animation Type")
                    df_dur  = gr.Slider(3, 30, value=10, step=1,  label="Duration (seconds)")
                    df_qual = gr.Slider(0, 100, value=70, step=5, label="Quality (0–100)")
                    df_btn  = gr.Button("Generate DepthFlow MP4", variant="primary")
                with gr.Column():
                    df_vid  = gr.Video(label="Output MP4")
                    df_stat = gr.Textbox(label="Status", interactive=False)
            df_btn.click(fn=generate_depthflow,
                         inputs=[df_img, df_anim, df_dur, df_qual],
                         outputs=[df_vid, df_stat])

        # Tab 2 — Single photo, 4-directional orbit
        with gr.Tab("Single Photo  (4-directional orbit)"):
            gr.Markdown("Pans your photo in a smooth 4-directional circle to create a spatial depth illusion.")
            with gr.Row():
                with gr.Column():
                    sp_img  = gr.Image(type="filepath", label="Drop your photo here")
                    sp_dur  = gr.Slider(3, 30, value=8, step=1, label="Duration (seconds)")
                    sp_str  = gr.Slider(2, 15, value=6, step=1, label="Effect Strength (%)")
                    sp_cyc  = gr.Slider(1,  6, value=2, step=1, label="Loop Cycles")
                    sp_btn  = gr.Button("Generate Spatial MP4", variant="primary")
                with gr.Column():
                    sp_vid  = gr.Video(label="Output — right-click to save")
                    sp_stat = gr.Textbox(label="Status", interactive=False)
            sp_btn.click(fn=generate_single,
                         inputs=[sp_img, sp_dur, sp_str, sp_cyc],
                         outputs=[sp_vid, sp_stat])


    gr.Markdown("---\n_Runs locally on your Mac. Photos stay on your machine — nothing is uploaded online._")

if __name__ == "__main__":
    app.launch(server_name="0.0.0.0", server_port=7860, share=False)
