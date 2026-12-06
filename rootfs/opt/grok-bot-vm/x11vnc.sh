#!/usr/bin/env bash
# x11vnc on the desktop display. VNC_LISTEN is the address it binds (default
# localhost: reach it through noVNC); VNC_PASSWORD, if set, turns on VncAuth.
set -euo pipefail
display="${CUA_DISPLAY:-:1}"
# The desktop program starts Xvfb; wait for its socket instead of crash-looping.
until [ -S "/tmp/.X11-unix/X${display#:}" ]; do sleep 0.5; done

opts=(-display "$display" -rfbport 5900 -listen "${VNC_LISTEN:-localhost}"
      -shared -forever -noxdamage -norc -skip_lockkeys -sb 0 -quiet)
if [ -n "${VNC_PASSWORD:-}" ]; then
  mkdir -p "$HOME/.vnc"
  x11vnc -storepasswd "$VNC_PASSWORD" "$HOME/.vnc/x11vnc.passwd" >/dev/null
  chmod 600 "$HOME/.vnc/x11vnc.passwd"
  opts+=(-rfbauth "$HOME/.vnc/x11vnc.passwd")
else
  opts+=(-nopw)
fi
unset VNC_PASSWORD
exec x11vnc "${opts[@]}"
