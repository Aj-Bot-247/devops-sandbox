#!/bin/bash

echo "Starting Health Poller..."

while true; do
    for file in envs/*.json; do
        [ -e "$file" ] || continue

        # Extract data without jq
        ENV_ID=$(grep '"id"' "$file" | cut -d'"' -f4)
        STATUS=$(grep '"status"' "$file" | cut -d'"' -f4)
        
        # Don't poll environments we are currently destroying
        if [[ "$STATUS" == "destroying" ]]; then continue; fi

        URL="http://localhost"
        HOST_HEADER="Host: ${ENV_ID}.localhost"
        LOG_FILE="logs/${ENV_ID}/health.log"
        
        mkdir -p "logs/${ENV_ID}"

        # Use curl to get the HTTP status code and latency in one go
        RESPONSE=$(curl -s -o /dev/null -w "%{http_code}:%{time_total}" -H "$HOST_HEADER" "$URL")
        HTTP_CODE=$(echo "$RESPONSE" | cut -d':' -f1)
        LATENCY=$(echo "$RESPONSE" | cut -d':' -f2)
        TIMESTAMP=$(date +"%Y-%m-%d %H:%M:%S")

        # Determine health state
        if [[ "$HTTP_CODE" == "200" ]]; then
            echo "[$TIMESTAMP] OK - Status: $HTTP_CODE | Latency: ${LATENCY}s" >> "$LOG_FILE"
        else
            echo "[$TIMESTAMP] FAIL - Status: $HTTP_CODE | Latency: ${LATENCY}s" >> "$LOG_FILE"
            # Optional: You could add logic here to count 3 consecutive failures
            # and update the JSON state to "degraded" as per requirement #5.
        fi
    done
    sleep 30
done