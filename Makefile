.PHONY: up down create destroy logs health simulate clean

# Detect OS for python vs python3 and bash
ifeq ($(OS),Windows_NT)
    PYTHON_CMD = python
    BASH_CMD = "C:\Program Files\Git\bin\bash.exe"
else
    PYTHON_CMD = python3
    BASH_CMD = bash
endif

# Ensure required directories exist
init:
	mkdir -p envs logs/archived nginx/conf.d

# Start Nginx, API, Cleanup Daemon, and Health Poller
up: init
	@echo "Starting infrastructure..."
	docker-compose up -d
	@nohup $(BASH_CMD) ./platform/cleanup_daemon.sh > logs/cleanup.log 2>&1 & echo $$! > logs/daemon.pid
	@nohup $(BASH_CMD) ./monitor/health_poller.sh > logs/health_poller.log 2>&1 & echo $$! > logs/poller.pid
	@nohup $(PYTHON_CMD) ./platform/api.py > logs/api.log 2>&1 & echo $$! > logs/api.pid
	@echo "All services started! API running on port 5000."

# Stop everything and clean up background processes
down:
	@echo "Stopping infrastructure..."
	-@if [ -f logs/daemon.pid ]; then kill `cat logs/daemon.pid` 2>/dev/null || true; rm logs/daemon.pid; fi
	-@if [ -f logs/poller.pid ]; then kill `cat logs/poller.pid` 2>/dev/null || true; rm logs/poller.pid; fi
	-@if [ -f logs/api.pid ]; then kill `cat logs/api.pid` 2>/dev/null || true; rm logs/api.pid; fi
	docker-compose down
	@echo "All services stopped."

# Interactive environment creation
create:
	@read -p "Enter environment name: " name; \
	read -p "Enter TTL in minutes (default 30): " ttl; \
	ttl=$${ttl:-30}; \
	$(BASH_CMD) ./platform/create_env.sh $$name $$ttl

# Destroy a specific environment (Usage: make destroy ENV=myenv-123)
destroy:
	@if [ -z "$(ENV)" ]; then echo "Error: Must specify ENV. Example: make destroy ENV=app-123"; exit 1; fi
	$(BASH_CMD) ./platform/destroy_env.sh $(ENV)

# Tail logs for a specific environment
logs:
	@if [ -z "$(ENV)" ]; then echo "Error: Must specify ENV. Example: make logs ENV=app-123"; exit 1; fi
	tail -f logs/$(ENV)/app.log

# Show health status across all active environments
health:
	@echo "--- Environment Health ---"
	@for d in logs/*/ ; do \
		if [ -d "$$d" ] && [ "$$d" != "logs/archived/" ]; then \
			env_id=$$(basename $$d); \
			echo "Status for $$env_id:"; \
			tail -n 2 "$$d/health.log" 2>/dev/null || echo "No health data yet."; \
			echo "----------------------"; \
		fi; \
	done

# Trigger an outage (Usage: make simulate ENV=app-123 MODE=crash)
simulate:
	@if [ -z "$(ENV)" ] || [ -z "$(MODE)" ]; then echo "Error: Must specify ENV and MODE. Example: make simulate ENV=app-123 MODE=crash"; exit 1; fi
	$(BASH_CMD) ./platform/simulate_outage.sh --env $(ENV) --mode $(MODE)

# Wipe the slate clean
clean: down
	@echo "Wiping all state, logs, and containers..."
	rm -rf envs/*.json logs/* nginx/conf.d/*.conf
	-@docker rm -f $$(docker ps -aq --filter label=sandbox.env) 2>/dev/null || true
	-@docker network rm $$(docker network ls -q --filter name=_net) 2>/dev/null || true
	@echo "Clean complete."