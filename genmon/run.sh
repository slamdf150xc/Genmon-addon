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
readonly GENMON_JS_FILE="${GENMON_DIR}/static/js/genmon.js"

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

ensure_config_dir() {
    if [ ! -d "${CONFIG_DIR}" ]; then
        bashio::log "$(date +'%Y-%m-%d %H:%M:%S,%3N') : Deploying config files..."
        "${GENMON_DIR}/genmonmaint.sh" -s -c "${CONFIG_DIR}"
    fi
}

is_key_value_set() {
    local file="${1}"
    local key="${2}"
    local value="${3}"
    [ -n "${value}" ] || return 0
    [ -f "${file}" ] || return 1
    grep -qE "^[[:space:]]*${key}[[:space:]]*=[[:space:]]*${value}[[:space:]]*$" "${file}"
}

set_key_value() {
    local file="${1}"
    local key="${2}"
    local value="${3}"
    local message="${4:-}"

    [ -f "${file}" ] || return

    is_key_value_set "${file}" "${key}" "${value}" && return

    if [ -n "${message}" ]; then
        bashio::log "$(date +'%Y-%m-%d %H:%M:%S,%3N') : ${message}"
    fi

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
    local message="${4:-}"

    [ -f "${file}" ] || return

    if grep -q "${search}" "${file}"; then
        if [ -n "${message}" ]; then
            bashio::log "$(date +'%Y-%m-%d %H:%M:%S,%3N') : ${message}"
        fi
        sed -i "s|${search}|${replacement}|g" "${file}"
    fi
}

append_if_missing() {
    local file="${1}"
    local line="${2}"
    local message="${3:-}"

    [ -f "${file}" ] || return
    if ! grep -Fq "${line}" "${file}"; then
        if [ -n "${message}" ]; then
            bashio::log "$(date +'%Y-%m-%d %H:%M:%S,%3N') : ${message}"
        fi
        echo "${line}" >> "${file}"
    fi
}

ensure_config_dir

# Create necessary directories for logs - FIXED TYPO
mkdir -p /var/log
mkdir -p /etc/genmon

bashio::log "$(date +'%Y-%m-%d %H:%M:%S,%3N') : Validating configuration files..."

replace_value "${GENMON_JS_FILE}" "baseUrl:      '/cmd/'," "baseUrl:      'cmd/'," "Fixing baseUrl in genmon.js..."
replace_value "${GENLOADER_CONF}" "\[genhalink\]\\nmodule = genhalink.py\\nenable = False" "[genhalink]\nmodule = genhalink.py\nenable = True" "Enabling Home Assistant Integration (Native)..."
replace_value "${GENMON_CONF}" "# kwlog=" "kwlog= ${LOG_FILE}" "Setting up kW logging directory..."

set_key_value "${GENMON_CONF}" "use_serial_tcp" "True" "Enabling serial TCP..."
set_key_value "${GENMON_CONF}" "disableoutagecheck" "True" "Disabling outage check..."
set_key_value "${GENMON_CONF}" "nominalkw" "${generator_size}" "Setting generator size to ${generator_size}..."
set_key_value "${GENMON_CONF}" "fueltype" "${fuel_type}" "Setting fuel type to ${fuel_type}..."
set_key_value "${GENMON_CONF}" "sitename" "${sitename}" "Setting site name to ${sitename}..."
set_key_value "${GENMON_CONF}" "serial_tcp_address" "${serial_tcp_ip_address}" "Setting serial TCP address to ${serial_tcp_ip_address}..."
set_key_value "${GENMON_CONF}" "serial_tcp_port" "${serial_tcp_port}" "Setting serial TCP port to ${serial_tcp_port}..."

append_if_missing "${GENMON_CONF}" "useraspberrypicputempgauge = false" "Disabling Raspberry Pi CPU temperature gauge..."

set_key_value "${MYMAIL_CONF}" "disableemail" "true" "Disabling local email engine..."
set_key_value "${MYMAIL_CONF}" "disableimap" "true" "Disabling local IMAP engine..."
set_key_value "${MYMAIL_CONF}" "disablesmtp" "true" "Disabling local SMTP engine..."

bashio::log.green  "$(date +'%Y-%m-%d %H:%M:%S,%3N') : Config updates complete!"

bashio::log.green  "$(date +'%Y-%m-%d %H:%M:%S,%3N') : Starting GenMon services..."
"${GENMON_DIR}/startgenmon.sh" -c "${CONFIG_DIR}" start && tail -F /var/log/genmon.log
