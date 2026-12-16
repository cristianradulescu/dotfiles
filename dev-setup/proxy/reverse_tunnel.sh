#!/usr/bin/env bash

while true; do
  # Optional HTTP proxy: with tinyproxy on this laptop (127.0.0.1:8888, see PROXY.md),
  # use this line instead to also expose it on the host laptop's 127.0.0.1:8080.
  # ssh -4 -v -R 1080 -R 8080:127.0.0.1:8888 -N -o ServerAliveInterval=60 -o ServerAliveCountMax=3 -o ExitOnForwardFailure=yes my-work-machine
  ssh -4 -v -R 1080 -N -o ServerAliveInterval=60 -o ServerAliveCountMax=3 -o ExitOnForwardFailure=yes my-work-machine
  echo "SSH connection lost. Reconnecting in 5 seconds..."
  sleep 5
done
