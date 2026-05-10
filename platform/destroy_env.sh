#!/bin/bash

ENV_ID=$1

if [ -z "$ENV_ID" ]; then
  echo "Error: Environment ID required."
  echo "Usage: $0 <env_id>"
  exit 1
fi

echo "Initiating teardown for $ENV_ID..."

# 1. Kill the log shipping background process
# Using grep to extract the PID safely without relying on external tools like jq
if [ -f "envs/${ENV_ID}.json" ]; then
  LOG_PID=$(grep '"log_pid"' "envs/${ENV_ID}.json" | tr -dc '0-9')
  if [ -n "$LOG_PID" ]; then
    echo "Killing log process (PID: $LOG_PID)..."
    kill $LOG_PID 2>/dev/null || true
  fi
fi

# 2. Stop and remove the container
echo "Stopping and removing container..."
docker rm -f "$ENV_ID" > /dev/null 2>&1

# 3. Remove the Docker network
echo "Removing isolated network..."
docker network rm "${ENV_ID}_net" > /dev/null 2>&1

# 4. Remove Nginx config and reload
echo "Removing Nginx route..."
rm -f "nginx/conf.d/${ENV_ID}.conf"
docker exec sandbox-nginx nginx -s reload

# 5. Archive the logs
echo "Archiving logs..."
if [ -d "logs/$ENV_ID" ]; then
  mv "logs/$ENV_ID" "logs/archived/"
fi

# 6. Delete the state file
echo "Cleaning up state file..."
rm -f "envs/${ENV_ID}.json"

echo "------------------------------------------------"
echo "Environment $ENV_ID successfully destroyed!"
echo "------------------------------------------------"