SCRIPT      := src/90-smart-health
MOTD_DIR    := /etc/update-motd.d
TARGET      := $(DESTDIR)$(MOTD_DIR)/90-smart-health
CACHE_FILE  := /var/cache/smart-motd-status.txt
SHELL_FILES := $(SCRIPT) scripts/install-smart-motd.sh scripts/uninstall-smart-motd.sh tests/run-tests.sh tests/mock/smartctl

.PHONY: help lint test install uninstall check

help: ## Show available targets
	@grep -E '^[a-z]+:.*## ' $(MAKEFILE_LIST) | awk -F':.*## ' '{printf "  %-10s %s\n", $$1, $$2}'

lint: ## Run ShellCheck on all scripts
	shellcheck $(SHELL_FILES)

test: ## Run the test suite against a mock smartctl (no root or disks needed)
	tests/run-tests.sh

install: ## Install the MOTD script (run with sudo)
	install -D -o root -g root -m 755 $(SCRIPT) $(TARGET)
	rm -f $(CACHE_FILE)
	@echo "Installed $(TARGET)"

uninstall: ## Remove the MOTD script and its cache (run with sudo)
	./scripts/uninstall-smart-motd.sh

check: ## Confirm run-parts will execute the installed script
	run-parts --test $(MOTD_DIR) | grep -q '90-smart-health' && echo "OK: 90-smart-health is active" || { echo "Not found in $(MOTD_DIR)"; exit 1; }
