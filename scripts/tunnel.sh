#!/usr/bin/env bash

set -euo pipefail

VM_USER="azureuser"
VM_IP="20.219.28.99"
SSH_KEY="$HOME/.ssh/id_rsa"

PID_FILE="/tmp/lightwatch-tunnel.pid"
LOG_FILE="/tmp/lightwatch-tunnel.log"

start_tunnel() {
    if [[ -f "$PID_FILE" ]]; then
        PID=$(cat "$PID_FILE")
        if kill -0 "$PID" 2>/dev/null; then
            echo "SSH tunnel is already running (PID: $PID)."
            exit 0
        fi
        rm -f "$PID_FILE"
    fi

    ssh -N \
        -i "$SSH_KEY" \
        -o BatchMode=yes \
        -o ExitOnForwardFailure=yes \
        -o ServerAliveInterval=60 \
        -o ServerAliveCountMax=3 \
        -L 127.0.0.1:18080:127.0.0.1:80 \
        -L 127.0.0.1:13000:127.0.0.1:3000 \
        -L 127.0.0.1:19090:127.0.0.1:9090 \
        "$VM_USER@$VM_IP" \
        > "$LOG_FILE" 2>&1 &

    PID=$!
    echo "$PID" > "$PID_FILE"

    sleep 2

    if kill -0 "$PID" 2>/dev/null; then
        echo "SSH tunnel started successfully."
        echo "LightWatch: http://127.0.0.1:18080"
        echo "Grafana:    http://127.0.0.1:13000"
        echo "Prometheus: http://127.0.0.1:19090"
        echo "Tunnel PID: $PID"
    else
        rm -f "$PID_FILE"
        echo "SSH tunnel failed. Check $LOG_FILE"
        cat "$LOG_FILE"
        exit 1
    fi
}

stop_tunnel() {
    if [[ -f "$PID_FILE" ]]; then
        PID=$(cat "$PID_FILE")
        kill "$PID" 2>/dev/null || true
        rm -f "$PID_FILE"
        echo "SSH tunnel stopped."
    else
        echo "No active tunnel was found."
    fi
}

case "${1:-}" in
    start) start_tunnel ;;
    stop) stop_tunnel ;;
    status)
        if [[ -f "$PID_FILE" ]] && kill -0 "$(cat "$PID_FILE")" 2>/dev/null; then
            echo "SSH tunnel is running (PID: $(cat "$PID_FILE"))."
        else
            echo "SSH tunnel is not running."
        fi
        ;;
    *)
        echo "Usage: $0 {start|stop|status}"
        exit 1
        ;;
esac
