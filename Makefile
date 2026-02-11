.PHONY: help setup start-registry stop-registry verify test demo clean install publish pull daemon-start daemon-stop daemon-status

# Default target
help:
	@echo "ORAS PoC - Available Commands"
	@echo ""
	@echo "Setup Commands:"
	@echo "  make setup          - Install ORAS and start registry"
	@echo "  make install        - Install ORAS CLI"
	@echo "  make start-registry - Start Zot registry container"
	@echo "  make stop-registry  - Stop registry (preserve data)"
	@echo "  make verify         - Verify setup"
	@echo ""
	@echo "Testing Commands:"
	@echo "  make test           - Run end-to-end test"
	@echo "  make demo           - Run interactive continuous demo"
	@echo "  make clean          - Stop registry and remove all data"
	@echo ""
	@echo "Producer Commands:"
	@echo "  make publish V=v1.0.0  - Publish version (set V variable)"
	@echo ""
	@echo "Consumer Commands:"
	@echo "  make pull V=v1.0.0     - Pull version (set V variable)"
	@echo "  make daemon-start      - Start monitoring daemon"
	@echo "  make daemon-stop       - Stop monitoring daemon"
	@echo "  make daemon-status     - Check daemon status"
	@echo ""
	@echo "Examples:"
	@echo "  make setup"
	@echo "  make publish V=v1.0.0"
	@echo "  make daemon-start"
	@echo "  make test"

# Setup targets
setup: install start-registry verify
	@echo ""
	@echo "✓ Setup complete! Ready to use."
	@echo ""
	@echo "Next steps:"
	@echo "  make publish V=v1.0.0"
	@echo "  make daemon-start"

install:
	@./scripts/setup/install-oras.sh

start-registry:
	@./scripts/setup/start-registry.sh

stop-registry:
	@./scripts/setup/stop-registry.sh

verify:
	@./scripts/setup/verify-setup.sh

# Testing targets
test:
	@./tests/e2e-test.sh

demo:
	@./tests/continuous-demo.sh

clean:
	@./scripts/setup/stop-registry.sh --clean
	@rm -rf ./data/consumer/artifacts/*
	@rm -f ./data/consumer/state/last-version.txt
	@rm -f ./data/consumer/logs/daemon.log
	@rm -rf ./data/producer/staging/*
	@echo "✓ Cleaned all runtime data"

# Producer targets
publish:
ifndef V
	@echo "Error: Version required. Usage: make publish V=v1.0.0"
	@exit 1
endif
	@./scripts/producer/publish.sh --version $(V) --set-latest

# Consumer targets
pull:
ifndef V
	@echo "Error: Version required. Usage: make pull V=v1.0.0"
	@exit 1
endif
	@./scripts/consumer/pull-artifact.sh --version $(V)

daemon-start:
	@./scripts/consumer/daemon.sh start

daemon-stop:
	@./scripts/consumer/daemon.sh stop

daemon-status:
	@./scripts/consumer/daemon.sh status

daemon-restart:
	@./scripts/consumer/daemon.sh restart

# Utility targets
list-tags:
	@./bin/oras repo tags localhost:5000/poc/content --plain-http

show-logs:
	@tail -30 ./data/consumer/logs/daemon.log
