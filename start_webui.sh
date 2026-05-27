#!/bin/bash
# Start the Spatial Video Tools web UI.
# Clears proxy env vars so Gradio's localhost self-check isn't intercepted.
cd "$(dirname "$0")"
HTTP_PROXY="" HTTPS_PROXY="" NO_PROXY="localhost,127.0.0.1" \
    .venv/bin/python webui.py
