from flask import Flask, request, jsonify
import subprocess
import os
import json
import time
import platform

app = Flask(__name__)

# --- OS-AWARE BASH HELPER ---
# This prevents Windows from using WSL, but keeps the API compatible with the final Linux VM
def get_bash_cmd():
    if platform.system() == 'Windows':
        # Default installation path for Git Bash on Windows
        return r"C:\Program Files\Git\bin\bash.exe"
    return "bash"

BASH_EXE = get_bash_cmd()
# ----------------------------

# 1. Create Env
@app.route('/envs', methods=['POST'])
def create_env():
    data = request.json or {}
    name = data.get('name', 'app')
    ttl = data.get('ttl', 30)
    
    # Using the OS-aware BASH_EXE
    result = subprocess.run([BASH_EXE, './platform/create_env.sh', name, str(ttl)], capture_output=True, text=True)
    
    if result.returncode != 0:
        return jsonify({"error": "Script failed", "details": result.stderr}), 500
        
    return jsonify({"message": "Environment creation triggered", "output": result.stdout}), 201

# 2. List Envs + TTL Remaining
@app.route('/envs', methods=['GET'])
def list_envs():
    envs = []
    now = int(time.time())
    
    if not os.path.exists('envs'):
        return jsonify([]), 200
        
    for filename in os.listdir('envs'):
        if filename.endswith('.json'):
            with open(os.path.join('envs', filename), 'r') as f:
                try:
                    data = json.load(f)
                    expiry = data['created_at'] + (data['ttl'] * 60)
                    data['ttl_remaining_sec'] = max(0, expiry - now)
                    envs.append(data)
                except Exception:
                    pass
    return jsonify(envs), 200

# 3. Destroy Env
@app.route('/envs/<env_id>', methods=['DELETE'])
def delete_env(env_id):
    result = subprocess.run([BASH_EXE, './platform/destroy_env.sh', env_id], capture_output=True, text=True)
    return jsonify({"message": f"Destroy command sent for {env_id}", "output": result.stdout}), 200

# 4. Get Logs
@app.route('/envs/<env_id>/logs', methods=['GET'])
def get_logs(env_id):
    log_path = f"logs/{env_id}/app.log"
    if not os.path.exists(log_path):
        return jsonify({"error": "Logs not found"}), 404
        
    with open(log_path, 'r') as f:
        lines = f.readlines()[-100:] 
    return jsonify({"logs": [line.strip() for line in lines]}), 200

# 5. Get Health
@app.route('/envs/<env_id>/health', methods=['GET'])
def get_health(env_id):
    log_path = f"logs/{env_id}/health.log"
    if not os.path.exists(log_path):
        return jsonify({"error": "Health logs not found"}), 404
        
    with open(log_path, 'r') as f:
        lines = f.readlines()[-10:]
    return jsonify({"health": [line.strip() for line in lines]}), 200

# 6. Trigger Outage
@app.route('/envs/<env_id>/outage', methods=['POST'])
def trigger_outage(env_id):
    data = request.json or {}
    mode = data.get('mode')
    if not mode:
        return jsonify({"error": "Mode required (crash, pause, network, recover)"}), 400
        
    result = subprocess.run([BASH_EXE, './platform/simulate_outage.sh', '--env', env_id, '--mode', mode], capture_output=True, text=True)
    return jsonify({"output": result.stdout}), 200

if __name__ == '__main__':
    app.run(host='0.0.0.0', port=5000)