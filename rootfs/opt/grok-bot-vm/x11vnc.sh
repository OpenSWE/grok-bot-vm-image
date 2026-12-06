#!/usr/bin/env bash
# x11vnc on the desktop display. VNC_LISTEN is the address it binds (default
# localhost: reach it through noVNC); VNC_PASSWORD, if set, turns on VncAuth.
set -euo pipefail
display="${CUA_DISPLAY:-:1}"
# The desktop program starts Xvfb; wait for its socket instead of crash-looping.
until [ -S "/tmp/.X11-unix/X${display#:}" ]; do sleep 0.5; done

opts=(-display "$display" -rfbport 5900
      -shared -forever -noxdamage -norc -skip_lockkeys -sb 0 -quiet)
# -listen limits IPv4 only: LibVNCServer still binds IPv6 on every interface,
# and x11vnc's -no6 / -noipv6 do not stop it. Its own -listenv6 does.
case "${VNC_LISTEN:-localhost}" in
  localhost) opts+=(-localhost) ;;                          # loopback, IPv4 and IPv6
  0.0.0.0)   opts+=(-listen 0.0.0.0) ;;                     # every interface, both families
  *)         opts+=(-listen "$VNC_LISTEN" -listenv6 ::1) ;; # that IPv4 address; IPv6 loopback only
esac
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
