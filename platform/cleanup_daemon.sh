#!/bin/bash

# Ensure cleanup log exists
mkdir -p logs
touch logs/cleanup.log

echo "Starting Cleanup Daemon... Monitoring envs/ directory." | tee -a logs/cleanup.log

while true; do
    # Get current Unix timestamp
    NOW=$(date +%s)

    # Loop through all json files in the envs directory
    for file in envs/*.json; do
        # Skip if no files exist (glob returns literal string 'envs/*.json')
        [ -e "$file" ] || continue

        # Extract values using grep (avoids needing 'jq' installed on the VM)
        ENV_ID=$(grep '"id"' "$file" | cut -d'"' -f4)
        CREATED_AT=$(grep '"created_at"' "$file" | tr -dc '0-9')
        TTL=$(grep '"ttl"' "$file" | tr -dc '0-9')

        # Calculate expiration timestamp (TTL is in minutes, convert to seconds)
        EXPIRY=$((CREATED_AT + (TTL * 60)))

        if [ "$NOW" -gt "$EXPIRY" ]; then
            TIMESTAMP=$(date +"%Y-%m-%d %H:%M:%S")
            echo "[$TIMESTAMP] TTL expired for $ENV_ID. Triggering destroy..." | tee -a logs/cleanup.log
            
            # Execute the destroy script
            ./platform/destroy_env.sh "$ENV_ID" >> logs/cleanup.log 2>&1
            
            echo "[$TIMESTAMP] $ENV_ID destroyed automatically." | tee -a logs/cleanup.log
        fi
    done

    # Wait 60 seconds before checking again
    sleep 60
done