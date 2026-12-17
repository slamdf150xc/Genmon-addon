#!/usr/bin/with-contenv bashio
# shellcheck shell=bash
set -euo pipefail

readonly CONFIG_DIR="/addons/genmon"
readonly GENMON_DIR="/opt/genmon"
readonly KWLOG_FILE="${CONFIG_DIR}/kwlog.txt"

readonly GENMON_CONF="${CONFIG_DIR}/genmon.conf"
readonly MYMAIL_CONF="${CONFIG_DIR}/mymail.conf"
readonly GENLOADER_CONF="${CONFIG_DIR}/genloader.conf"
readonly GENMON_JS_FILE="${GENMON_DIR}/static/js/genmon.js"

# Deploy any missing default .conf files without overwriting existing user configs
ensure_config_files() {
    local copied=0
    local src base dst

    mkdir -p "${CONFIG_DIR}"

    for src in "${GENMON_DIR}"/conf/*.conf; do
        [ -f "${src}" ] || continue
        base="$(basename "${src}")"
        dst="${CONFIG_DIR}/${base}"
        if [ ! -f "${dst}" ]; then
            cp "${src}" "${dst}"
            copied=$((copied + 1))
        fi
    done

    if [ "${copied}" -gt 0 ]; then
        bashio::log.info "Deployed ${copied} default configuration file(s) to ${CONFIG_DIR}"
    fi
}

# Section-aware, comment-preserving, literal-safe INI updater.
# Only writes the file and logs when a change is actually required.
set_ini_value() {
    local file="${1}"
    local section="${2}"
    local key="${3}"
    local value="${4}"
    local message="${5:-}"
    local result

    [ -f "${file}" ] || return 0

    result="$(python3 - "${file}" "${section}" "${key}" "${value}" <<'PYEOF'
import os
import re
import sys

path, target_section, key, new_val = sys.argv[1:5]

with open(path, "r", encoding="utf-8-sig", errors="replace") as fh:
    lines = fh.readlines()

section_re = re.compile(r"^\s*\[([^\]]+)\]\s*$")
active_re = re.compile(r"^\s*" + re.escape(key) + r"\s*=(.*)$", re.IGNORECASE)
comment_re = re.compile(r"^\s*#\s*" + re.escape(key) + r"\s*=.*$", re.IGNORECASE)

in_section = False
section_found = False
active_idx = None
comment_idx = None
insert_idx = len(lines)

for idx, line in enumerate(lines):
    m_sec = section_re.match(line)
    if m_sec:
        if in_section:
            insert_idx = idx
            break
        if m_sec.group(1).strip().lower() == target_section.lower():
            in_section = True
            section_found = True
        continue

    if in_section:
        m_act = active_re.match(line)
        if m_act:
            if m_act.group(1).strip() == new_val:
                print("unchanged")
                sys.exit(0)
            active_idx = idx
            break
        if comment_idx is None and comment_re.match(line):
            comment_idx = idx

new_line = f"{key} = {new_val}\n"

if active_idx is not None:
    lines[active_idx] = new_line
elif comment_idx is not None:
    lines[comment_idx] = new_line
elif section_found:
    # Insert right before trailing blank lines of the section
    pos = insert_idx
    while pos > 0 and lines[pos - 1].strip() == "":
        pos -= 1
    if pos > 0 and not lines[pos - 1].endswith("\n"):
        lines[pos - 1] += "\n"
    lines.insert(pos, new_line)
else:
    if lines and not lines[-1].endswith("\n"):
        lines[-1] += "\n"
    lines.append(f"\n[{target_section}]\n{new_line}")

tmp_path = f"{path}.tmp.{os.getpid()}"
with open(tmp_path, "w", encoding="utf-8") as fh:
    fh.writelines(lines)
os.replace(tmp_path, path)
print("changed")
PYEOF
)"

    if [ "${result}" = "changed" ] && [ -n "${message}" ]; then
        bashio::log.info "${message}"
    fi
}

# Read a key from an INI section (returns empty string if not set)
get_ini_value() {
    local file="${1}"
    local section="${2}"
    local key="${3}"

    [ -f "${file}" ] || return 0

    python3 - "${file}" "${section}" "${key}" <<'PYEOF'
import re
import sys

path, target_section, key = sys.argv[1:4]
section_re = re.compile(r"^\s*\[([^\]]+)\]\s*$")
active_re = re.compile(r"^\s*" + re.escape(key) + r"\s*=(.*)$", re.IGNORECASE)

in_section = False
with open(path, "r", encoding="utf-8-sig", errors="replace") as fh:
    for line in fh:
        m_sec = section_re.match(line)
        if m_sec:
            if in_section:
                break
            in_section = m_sec.group(1).strip().lower() == target_section.lower()
            continue
        if in_section:
            m_act = active_re.match(line)
            if m_act:
                print(m_act.group(1).strip())
                break
PYEOF
}

# Ensure genmon.js uses relative cmd/ URLs for Home Assistant Ingress
ensure_ingress_baseurl() {
    if [ -f "${GENMON_JS_FILE}" ] && grep -qE "baseUrl:[[:space:]]*'/cmd/'" "${GENMON_JS_FILE}"; then
        bashio::log.info "Patching baseUrl in genmon.js for Home Assistant Ingress..."
        sed -i "s|baseUrl:[[:space:]]*'/cmd/'|baseUrl:      'cmd/'|" "${GENMON_JS_FILE}"
    fi
}

# Graceful shutdown handler for SIGTERM / SIGINT
tail_pid=""
shutdown() {
    bashio::log.info "Shutting down GenMon services..."
    "${GENMON_DIR}/startgenmon.sh" -c "${CONFIG_DIR}" stop || true
    if [ -n "${tail_pid}" ] && kill -0 "${tail_pid}" 2>/dev/null; then
        kill "${tail_pid}" 2>/dev/null || true
    fi
    exit 0
}
trap shutdown SIGTERM SIGINT

ensure_config_files
ensure_ingress_baseurl

bashio::log.info "Validating GenMon configuration..."

# Core Home Assistant add-on settings
set_ini_value "${GENMON_CONF}" "GenMon" "allow_iframe" "True" "Enabling iframe support for Home Assistant Ingress..."
set_ini_value "${GENMON_CONF}" "GenMon" "web_behind_proxy" "True" "Enabling reverse-proxy header support for Ingress..."
set_ini_value "${GENMON_CONF}" "GenMon" "disableoutagecheck" "True" "Disabling outage check..."
set_ini_value "${GENMON_CONF}" "GenMon" "disableplatformstats" "True" "Disabling platform stats (container environment)..."
set_ini_value "${GENMON_CONF}" "GenMon" "kwlog" "${KWLOG_FILE}" "Setting persistent kW log path to ${KWLOG_FILE}..."

# Optional add-on configuration options from Home Assistant UI
if bashio::config.has_value 'sitename'; then
    sitename="$(bashio::config 'sitename')"
    set_ini_value "${GENMON_CONF}" "GenMon" "sitename" "${sitename}" "Setting site name to ${sitename}..."
fi

if bashio::config.has_value 'serial_tcp_ip_address'; then
    serial_tcp_ip_address="$(bashio::config 'serial_tcp_ip_address')"
    set_ini_value "${GENMON_CONF}" "GenMon" "use_serial_tcp" "True" "Enabling serial over TCP..."
    set_ini_value "${GENMON_CONF}" "GenMon" "serial_tcp_address" "${serial_tcp_ip_address}" "Setting serial TCP address to ${serial_tcp_ip_address}..."
fi

if bashio::config.has_value 'serial_tcp_port'; then
    serial_tcp_port="$(bashio::config 'serial_tcp_port')"
    set_ini_value "${GENMON_CONF}" "GenMon" "serial_tcp_port" "${serial_tcp_port}" "Setting serial TCP port to ${serial_tcp_port}..."
fi

if bashio::config.has_value 'generator_size'; then
    generator_size="$(bashio::config 'generator_size')"
    set_ini_value "${GENMON_CONF}" "GenMon" "nominalkw" "${generator_size}" "Setting generator size to ${generator_size} kW..."
fi

if bashio::config.has_value 'fuel_type'; then
    fuel_type="$(bashio::config 'fuel_type')"
    set_ini_value "${GENMON_CONF}" "GenMon" "fueltype" "${fuel_type}" "Setting fuel type to ${fuel_type}..."
fi

# Native Home Assistant integration (genhalink)
if ! bashio::config.has_value 'enable_genhalink' || bashio::config.true 'enable_genhalink'; then
    set_ini_value "${GENLOADER_CONF}" "genhalink" "enable" "True" "Enabling native Home Assistant integration (genhalink)..."
else
    set_ini_value "${GENLOADER_CONF}" "genhalink" "enable" "False" "Disabling native Home Assistant integration (genhalink)..."
fi

# Disable local email engine by default
set_ini_value "${MYMAIL_CONF}" "MyMail" "disableemail" "true" "Disabling local email engine..."
set_ini_value "${MYMAIL_CONF}" "MyMail" "disableimap" "true" "Disabling local IMAP engine..."
set_ini_value "${MYMAIL_CONF}" "MyMail" "disablesmtp" "true" "Disabling local SMTP engine..."

# Resolve active log directory from genmon.conf (GenMon 2.0.6+ defaults to /var/log/genmon/)
log_dir="$(get_ini_value "${GENMON_CONF}" "GenMon" "loglocation")"
log_dir="${log_dir:-/var/log/genmon}"
log_dir="${log_dir%/}"
mkdir -p "${log_dir}"
touch "${log_dir}/genmon.log"

bashio::log.green "Configuration validated. Starting GenMon services..."

"${GENMON_DIR}/startgenmon.sh" -c "${CONFIG_DIR}" start

tail -F "${log_dir}/genmon.log" &
tail_pid=$!
wait "${tail_pid}"
