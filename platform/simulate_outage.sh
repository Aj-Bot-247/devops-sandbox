#!/bin/bash

# Parse flags
while [[ "$#" -gt 0 ]]; do
    case $1 in
        --env) ENV_ID="$2"; shift ;;
        --mode) MODE="$2"; shift ;;
        *) echo "Unknown parameter passed: $1"; exit 1 ;;
    esac
    shift
done

if [ -z "$ENV_ID" ] || [ -z "$MODE" ]; then
    echo "Usage: $0 --env <env_id> --mode <crash|pause|network|recover>"
    exit 1
fi

# GUARD: Never touch the core infrastructure
if [[ "$ENV_ID" == "sandbox-nginx" ]] || [[ "$ENV_ID" == "platform-api" ]]; then
    echo "Error: Cannot simulate outage against core infrastructure."
    exit 1
fi

echo "Triggering '$MODE' simulation on $ENV_ID..."

case $MODE in
    crash)
        docker kill "$ENV_ID" > /dev/null
        echo "Container killed. (Will show as 'degraded' in health checks soon)"
        ;;
    pause)
        docker pause "$ENV_ID" > /dev/null
        echo "Container paused. It is running but unresponsive."
        ;;
    network)
        docker network disconnect sandbox_net "$ENV_ID" > /dev/null
        echo "Container isolated from Nginx proxy network."
        ;;
    recover)
        # Attempt to fix whatever was broken
        docker start "$ENV_ID" > /dev/null 2>&1
        docker unpause "$ENV_ID" > /dev/null 2>&1
        docker network connect sandbox_net "$ENV_ID" > /dev/null 2>&1
        echo "Recovery attempted. Container should be responsive."
        ;;
    *)
        echo "Unknown mode. Use: crash, pause, network, recover"
        exit 1
        ;;
esac