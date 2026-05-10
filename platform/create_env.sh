#!/bin/bash

# Enforce inputs
NAME=$1
TTL=${2:-30} # Default to 30 if no second argument is provided

if [ -z "$NAME" ]; then
  echo "Error: Environment name required."
  echo "Usage: $0 <name> [ttl_in_minutes]"
  exit 1
fi

# Generate unique ID and timestamp
ENV_ID="${NAME}-$(date +%s)"
CREATED_AT=$(date +%s)

echo "Creating environment: $ENV_ID (TTL: ${TTL}m)..."

# 1. Create a dedicated Docker network
docker network create "${ENV_ID}_net" > /dev/null

# 2. Start the dummy app container (using a simple Nginx server as the app)
docker run -d \
  --name "$ENV_ID" \
  --label "sandbox.env=$ENV_ID" \
  --network "${ENV_ID}_net" \
  nginx:alpine > /dev/null

# Attach the container to the main sandbox network so the proxy can reach it
docker network connect sandbox_net "$ENV_ID"

# 3. Log Shipping (Approach A)
mkdir -p "logs/$ENV_ID"
docker logs -f "$ENV_ID" > "logs/$ENV_ID/app.log" 2>&1 &
LOG_PID=$! # Capture the Process ID of the log tailing command

# 4. Generate Nginx Dynamic Route
cat <<EOF > "nginx/conf.d/${ENV_ID}.conf"
server {
    listen 80;
    server_name ${ENV_ID}.localhost;
    location / {
        proxy_pass http://${ENV_ID}:80;
    }
}
EOF

# Reload the main Nginx proxy to apply the new config
docker exec sandbox-nginx nginx -s reload

# 5. Write State File Atomically (write to tmp, then move)
cat <<EOF > "envs/tmp_${ENV_ID}.json"
{
  "id": "$ENV_ID",
  "name": "$NAME",
  "created_at": $CREATED_AT,
  "ttl": $TTL,
  "status": "running",
  "log_pid": $LOG_PID
}
EOF
mv "envs/tmp_${ENV_ID}.json" "envs/${ENV_ID}.json"

echo "------------------------------------------------"
echo "Environment created successfully!"
echo "URL: http://${ENV_ID}.localhost"
echo "TTL: $TTL minutes"
echo "------------------------------------------------"