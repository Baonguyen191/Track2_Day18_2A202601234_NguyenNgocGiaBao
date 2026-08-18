## Day 18 Lakehouse Lab — student UX
## Two paths: lightweight (default, pure Python) and Spark (Docker, optional).

# ─────────────────────────────────────────────────────────────
# Environment
# ─────────────────────────────────────────────────────────────

VENV := .venv

# Windows uses .venv/Scripts/*
# Linux/macOS use .venv/bin/*
ifeq ($(OS),Windows_NT)
PY         := $(VENV)/Scripts/python.exe
PIP        := $(VENV)/Scripts/pip.exe
JUPYTER    := $(VENV)/Scripts/jupyter.exe
JUPYTEXT   := $(VENV)/Scripts/jupytext.exe
PYTEST     := $(VENV)/Scripts/pytest.exe
else
PY         := $(VENV)/bin/python
PIP        := $(VENV)/bin/pip
JUPYTER    := $(VENV)/bin/jupyter
JUPYTEXT   := $(VENV)/bin/jupytext
PYTEST     := $(VENV)/bin/pytest
endif

COMPOSE := docker compose -f docker/docker-compose.yml

.DEFAULT_GOAL := help


# ─────────────────────────────────────────────────────────────
# Help
# ─────────────────────────────────────────────────────────────

help: ## Show this help
	@awk 'BEGIN {FS = ":.*##"; printf "\nUsage:\n  make \033[36m<target>\033[0m\n\nLightweight path (default — no Docker):\n"} \
	      /^[a-zA-Z_-]+:.*?##/ { printf "  \033[36m%-14s\033[0m %s\n", $$1, $$2 }' $(MAKEFILE_LIST)


# ─────────────────────────────────────────────────────────────
# Lightweight path (default)
# Pure Python, no Docker, no JVM
# ─────────────────────────────────────────────────────────────

setup: ## [lite] Create venv + install dependencies
	@echo ""
	@echo "Creating Python 3.11 virtual environment..."
	@uv venv $(VENV) --python 3.11
	@echo ""
	@echo "Checking Python version..."
	@$(PY) --version
	@$(PY) -c 'import sys; raise SystemExit(0 if (3,10) <= sys.version_info[:2] < (3,15) else 1)' \
	  || { echo "ERROR: Python 3.10-3.14 required."; exit 1; }
	@echo ""
	@echo "Installing dependencies with uv..."
	@uv pip install --python $(PY) -r requirements.txt
	@echo ""
	@echo "Converting Jupytext notebooks..."
	@$(JUPYTEXT) --to notebook --update notebooks/*.py 2>/dev/null \
	  || $(JUPYTEXT) --to notebook notebooks/*.py
	@echo ""
	@echo "✓ Setup complete."
	@echo "Run: make smoke"
	@echo "Then: make lab"


smoke: ## [lite] ~15-second end-to-end smoke test (Delta + Iceberg + vectors)
	@$(PY) scripts/verify_lite.py


test: ## [lite] Run the pytest suite the instructor grades against
	@$(PYTEST) -q


lab: ## [lite] Open Jupyter Lab on http://localhost:8888
	@$(JUPYTEXT) --to notebook --update notebooks/*.py 2>/dev/null || true
	@$(JUPYTER) lab --notebook-dir=notebooks --ServerApp.token='' --no-browser


data: ## [lite] Generate 200K-row Bronze sample for NB4
	@$(PY) scripts/generate_data_lite.py


data-ai: ## [lite] Generate multimodal + agent-trajectory sample for NB7/NB8
	@$(PY) scripts/generate_ai_data.py


run-all: ## [lite] Execute every notebook headlessly (what CI does)
	@$(PY) scripts/run_all.py


simulate: ## [lite] Abuse the lab the way students do (12 scenarios)
	@$(PY) tests/simulate_students.py


clean: ## [lite] Wipe venv + lakehouse data
	rm -rf $(VENV) _lakehouse notebooks/.ipynb_checkpoints .pytest_cache


# ─────────────────────────────────────────────────────────────
# Apple container path
# macOS 15+ / Apple Silicon only
# ─────────────────────────────────────────────────────────────

AC := scripts/apple_container.sh


apple-up: ## [apple] Start MinIO + buckets + Spark/Jupyter via Apple container
	@$(AC) up


apple-smoke: ## [apple] Run scripts/verify.py in the Spark container
	@$(AC) smoke


apple-data: ## [apple] Generate the 1M-row Bronze table via Spark
	@$(AC) data


apple-status: ## [apple] Show containers + MinIO injected IP
	@$(AC) status


apple-down: ## [apple] Stop and remove containers (MinIO data kept)
	@$(AC) down


apple-clean: ## [apple] Same as apple-down, plus delete _minio-data/
	@$(AC) clean


# ─────────────────────────────────────────────────────────────
# Spark + Docker path
# Optional, production-fidelity
# ─────────────────────────────────────────────────────────────

spark-up: ## [spark] Start MinIO + Spark/Jupyter
	$(COMPOSE) up -d
	@echo "Jupyter -> http://localhost:8888 (token: lakehouse)"
	@echo "MinIO   -> http://localhost:9001 (minioadmin / minioadmin)"


spark-smoke: ## [spark] Smoke test inside Spark container
	$(COMPOSE) exec -T spark python /workspace/scripts/verify.py


spark-data: ## [spark] Generate 1M-row Bronze table using Spark
	$(COMPOSE) exec -T spark python /workspace/scripts/generate_data.py


spark-down: ## [spark] Stop Docker stack (data persists)
	$(COMPOSE) down


spark-clean: ## [spark] Stop AND wipe MinIO + ivy cache
	$(COMPOSE) down -v


# ─────────────────────────────────────────────────────────────
# Phony targets
# ─────────────────────────────────────────────────────────────

.PHONY: help setup smoke test lab data data-ai run-all clean \
        simulate apple-up apple-smoke apple-data apple-status \
        apple-down apple-clean spark-up spark-smoke spark-data \
        spark-down spark-clean