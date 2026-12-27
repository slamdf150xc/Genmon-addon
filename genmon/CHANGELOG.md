# Changelog

## 2.0.7

- Updated upstream GenMon to **2.0.7** ([`32edc32`](https://github.com/jgyates/genmon/commit/32edc32060b54eef0e25c610cdb90286a103597f)).

### Upstream GenMon Highlights
- First step toward translating the web interface: added Language to Settings (language, default en). Each other choice is a translation file in static/lang (static/lang/<language>.json); Russian is included. In this first step the key/value rows and section headers of the Detailed Status, Maintenance, Outage, Logs, Monitor and About pages are translated. Everything else, and any text without a translation yet, is shown in English. Only what is shown on the page is translated: MQTT, Home Assistant, the logs and the data genmon sends stay in English. The page reloads after the setting is saved (PR #1614)
- Web interface translation: the Russian translation now covers the status, maintenance, outage, logs and monitor pages of every supported controller, including the Raspberry Pi and weather rows. Translations can now hold values and plural forms (the entry count on the Logs page). For translators: Genmon.i18n.debug(true) in the browser console records the text a page could not translate (Genmon.i18n.missing() and Genmon.i18n.dump() list it), and tests/check_lang.py checks a translation file and lists keys whose English text is no longer used (PR #1617)
- Service Journal: added a Print button, back from the 1.x web interface. It prints the entries shown (search and sort order applied) as a table with the date, type, engine hours and comment, headed by the site name and generator model (discussion #1619)
- Web interface translation: the labels and descriptions of the settings on the Settings page are now translated, and Search finds a setting by its translated or its English name. The category tabs, buttons and dialogs of the Settings page are still in English. Values a controller pads with spaces (the H-100 engine state) are now translated. The Russian translation was reviewed: terms now follow Generac's Russian manuals, and alarm texts end with the name the controller screen shows, e.g. (OVERCRANK) (PR #1620)
- genhalink: /api/info now says where genmon's web interface is: the User URL setting if set (WebURL), and HTTPS and the port genmon's web server uses (WebHTTPS, WebPort). The Home Assistant integration uses it for the device's Visit link and the link in update notices, which always pointed at port 8000 before
- Fixed the web interface not starting since 2.0.6 with a custom or Local CA HTTPS certificate on systems with Werkzeug older than 2.0, such as Raspberry Pi OS 11 (Bullseye) with its own python3-flask. genserv.log showed "Unable to create a self signed certificate, the web server can not start" (issue #1621)
- Fixed genserv and the add ons using full CPU and no longer getting answers from genmon when genmon closed the connection in the middle of an answer (e.g. when it was restarted). They now connect again and send the request again
- Fixed config files and tooltips with text outside ASCII (e.g. an em dash or Cyrillic) being read in the system's ANSI code page on Windows, so they showed as garbled text. Config files are now always read and written as UTF-8. Nothing changes on Linux (PR #1623)
- Web interface translation: shorter Russian alarm texts, so each fits in two lines on a phone. Search on the Settings page now also finds Enable Weather, Enable Outbound Email (SMTP) and Enable Inbound Email Commands (IMAP) by their English name (PR #1622)
- Web interface translation: the rest of the Settings page is now translated: the category tabs, the Security and Email sections, the HTTPS certificate choices, MFA setup, passkeys and backup codes, the Notifications, Advanced and System Actions panels, and the page's buttons and dialogs. The OK, Cancel and Confirm buttons and the restart dialog are translated on every page. The certificate import guide is still in English. The System Actions confirmation now names the button (e.g. Run "Reboot System"?) instead of the internal command, and the MFA notes now point to the Email tab instead of the Communication tab (PR #1624)
- Web interface translation: the certificate import guide (Settings, Security, Local CA mode) and the navigation menu are now translated. The guide's browser tabs now wrap on narrow screens, so the Android tab is no longer cut off on a phone (PR #1625)
- Web interface translation: the advisory messages under the Settings fields (e.g. "Must be between 1500 and 4000", "Invalid email address") are now translated. A language file can now translate a word differently as a status name and as a status value. Unused pieces of sentences removed from the Russian file (PR #1626)
- Web interface translation: the Dashboard (tile titles and labels, status values such as "Stopped in Alarm", the edit controls, the hidden tile drawer, the clock, weather and overview tiles and the outage texts), the welcome tour and the frame around every page (connection state, header indicators, status badge, the "Denied" and "Unsaved Changes" dialogs) are now translated. The tile edit controls now wrap inside a narrow tile instead of running past it, and the gauge style buttons now show "Round gauge", "Half-round gauge" and "Bar gauge" when pointed at instead of the internal names (PR #1627)
- Web interface translation: units of measure (V, kW, Hz...) on the Dashboard gauges and tiles and in Detailed Status, the chart time range buttons, the overview and WiFi tile edit controls, the Copy buttons and list choices in Settings, the system health alert, and test email, MFA and passkey messages from the server are now translated. Passkey errors now show in a dialog instead of a browser alert (PR #1628)
- Web interface translation: dates, times and numbers are now shown in the page language: the header time, the Dashboard clock (including AM/PM and its date line), the times in Detailed Status, the decimal separator in values with a unit (e.g. 13,00 V in Russian) and the month and weekday names of the Logs calendar. English is unchanged. gui_status_json now also returns the monitor and generator times as ISO 8601 local time (DateISO), so the page can show them without misreading month and day; status_json and the MQTT data are unchanged. Passkey registration errors now always show in a dialog (PR #1629)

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
