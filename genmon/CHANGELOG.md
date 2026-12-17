# Changelog

## 2.0.6-1

- Migrated deprecated `map` type `addons` to `local_apps` (mounted at `/addons`) to eliminate Home Assistant Supervisor validation warnings while preserving existing `/addons/genmon` configurations.

## 2.0.6

Synced add-on versioning with upstream [GenMon](https://github.com/jgyates/genmon) **2.0.6** and optimized the add-on architecture.

### Upstream Update Tracking
- Aligned add-on `version` with upstream GenMon (`GENMON_VERSION`) and pinned `GENMON_COMMIT` in `Dockerfile` so Docker properly invalidates cached layers on updates.
- Added automated GitHub Actions workflow (`check-genmon-update.yaml`) to check upstream GenMon every 6 hours, verify the Docker build, and bump `config.yaml`, `Dockerfile`, and `CHANGELOG.md` so Home Assistant automatically displays an update notification when a new GenMon release is available.

### `Dockerfile`
- Switched from hardcoded `amd64-base-python:3.12-alpine3.19` to multi-arch `ghcr.io/home-assistant/base-python:3.12-alpine3.22` (`amd64` and `aarch64`).
- Replaced `genmonmaint.sh -i` (which ran Debian `apt-get` commands and left Rust/GCC toolchains behind) with direct `pip install --no-cache-dir --prefer-binary` and a virtual `.build-deps` layer stripped after install—dramatically reducing final image size.
- Added `procps-ng` (GNU `pkill` support required by `genloader.py`) and `tzdata`.
- Fixed `ARG` scoping so `io.hass.*` and `org.opencontainers.image.*` labels populate properly.
- Patched `genmon.js` relative `baseUrl` at build time for Ingress compatibility.

### `run.sh`
- Replaced multiline `grep`/`sed` (which could not match `[genhalink]`) with a section-aware, comment-preserving, literal-safe INI updater.
- Enabled `allow_iframe = True` and `web_behind_proxy = True` for native GenMon 2.0 Ingress iframe compatibility (removing the need for `genservext.py`).
- Replaced obsolete `useraspberrypicputempgauge` with `disableplatformstats = True`.
- Dynamically reads `loglocation` from `genmon.conf` (fixing GenMon 2.0.6+ defaulting to `/var/log/genmon/`).
- Deploys any newly introduced upstream `.conf` files without overwriting existing user configs.
- Added `SIGTERM`/`SIGINT` trap for graceful GenMon shutdown.
- Fixed BusyBox `date %3N` timestamp issue by using standard `bashio::log.*` helpers and removed unused MQTT config reads.

### `config.yaml` & `apparmor.txt`
- Added `watchdog`, `ports_description`, optional `8000/tcp` mapping, `enable_genhalink` option, and UI `translations/en.yaml`.
- Removed unused `hassio_api`/`hassio_role` permissions and hardcoded personal IP default.
- Fixed `apparmor.txt` profile name (`genmon`) and rules for s6-overlay, Python (`/usr/local/bin/python3`), `sudo`, signals, and HAOS compatibility.

## 1.1.0

### `run.sh`
- The `set_key_value`, `replace_value` and `append_if_missing` functions now check if a value is already correct before attempting a write.
- Log messages now only appear when a change is actually about to be made.
- Added `is_key_value_set` which handles regex-based checking of configuration files for specific key-value pairs while accounting for whitespace.
- The logic for "should I log?" and "should I change?" is now fully contained within the utility functions.
- The main execution flow is now a simple list of desired states.
- Added `GENMON_JS_FILE` to the list of readonly paths, targeting the standard location in `/opt/genmon/static/js/genmon.js`.

### `Dockerfile`
- Removed `COPY` command for `genmon.js` as the file will now be modified if needed in the `run.sh` script.

### `config.yaml`
- Removed commented out lines.
