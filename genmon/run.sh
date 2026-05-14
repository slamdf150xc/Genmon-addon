#!/usr/bin/with-contenv bashio
# shellcheck shell=bash
set -euo pipefail

readonly CONFIG_DIR="/addons/genmon"
readonly GENMON_DIR="/opt/genmon"
readonly MARKER_FILE="${CONFIG_DIR}/modified_configs"
readonly LOG_FILE="${CONFIG_DIR}/kwlog.txt"

readonly GENMON_CONF="${CONFIG_DIR}/genmon.conf"
readonly GENMQTT_CONF="${CONFIG_DIR}/genmqtt.conf"
readonly MYMAIL_CONF="${CONFIG_DIR}/mymail.conf"
readonly GENLOADER_CONF="${CONFIG_DIR}/genloader.conf"

sitename="$(bashio::config 'sitename')"
serial_tcp_ip_address="$(bashio::config 'serial_tcp_ip_address')"
serial_tcp_port="$(bashio::config 'serial_tcp_port')"
generator_size="$(bashio::config 'generator_size')"
fuel_type="$(bashio::config 'fuel_type')"
enable_mqtt="$(bashio::config 'enable_mqtt')"
mqtt_ip_address="$(bashio::config 'mqtt_ip_address')"
mqtt_username="$(bashio::config 'mqtt_username')"
mqtt_password="$(bashio::config 'mqtt_password')"
mqtt_port="$(bashio::config 'mqtt_port')"

log_info() {
    bashio::log "${1}"
}

log_warn() {
    bashio::log.yellow "${1}"
}

ensure_config_dir() {
    if [ ! -d "${CONFIG_DIR}" ]; then
        log_info "Deploying config files..."
        "${GENMON_DIR}/genmonmaint.sh" -s -c "${CONFIG_DIR}"
    fi
}

set_key_value() {
    local file="${1}"
    local key="${2}"
    local value="${3}"

    [ -n "${value}" ] || return
    [ -f "${file}" ] || return

    if grep -qE "^[[:space:]]*${key}[[:space:]]*=" "${file}"; then
        sed -i "s|^[[:space:]]*${key}[[:space:]]*=.*|${key} = ${value}|" "${file}"
    else
        echo "${key} = ${value}" >> "${file}"
    fi
}

replace_value() {
    local file="${1}"
    local search="${2}"
    local replacement="${3}"

    [ -f "${file}" ] || return
    sed -i "s|${search}|${replacement}|g" "${file}"
}

append_if_missing() {
    local file="${1}"
    local line="${2}"

    [ -f "${file}" ] || return
    grep -Fq "${line}" "${file}" || echo "${line}" >> "${file}"
}

ensure_config_dir

# Create necessary directories for logs - FIXED TYPO
mkdir -p /var/log
mkdir -p /etc/genmon

log_warn "Modifying configuration files..."

log_info "Home Assistant Integration (Native)..."
replace_value "${GENLOADER_CONF}" "\[genhalink\]\\nmodule = genhalink.py\\nenable = False" "[genhalink]\nmodule = genhalink.py\nenable = True"

replace_value "${GENMON_CONF}" "# kwlog=" "kwlog= ${LOG_FILE}"

log_info "Enabling serial TCP..."
set_key_value "${GENMON_CONF}" "use_serial_tcp" "True"
log_info "Disabling outage check..."
set_key_value "${GENMON_CONF}" "disableoutagecheck" "True"

log_info "Modifying email files..."
set_key_value "${MYMAIL_CONF}" "disableemail" "true"
set_key_value "${MYMAIL_CONF}" "disableimap" "true"
set_key_value "${MYMAIL_CONF}" "disablesmtp" "true"

log_info "Disabling Raspberry Pi CPU temperature gauge..."
append_if_missing "${GENMON_CONF}" "useraspberrypicputempgauge = false"
log_info "Setting generator size..."
set_key_value "${GENMON_CONF}" "nominalkw" "${generator_size}"
log_info "Setting fuel type..."
set_key_value "${GENMON_CONF}" "fueltype" "${fuel_type}"
log_info "Setting site name..."
set_key_value "${GENMON_CONF}" "sitename" "${sitename}"
log_info "Setting serial TCP address..."
set_key_value "${GENMON_CONF}" "serial_tcp_address" "${serial_tcp_ip_address}"
log_info "Setting serial TCP port..."
set_key_value "${GENMON_CONF}" "serial_tcp_port" "${serial_tcp_port}"

log_info "Config updates complete!"

bashio::log.green "Starting GenMon services..."
"${GENMON_DIR}/startgenmon.sh" -c "${CONFIG_DIR}" start && tail -F /var/log/genmon.log
