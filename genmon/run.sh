#!/usr/bin/with-contenv bashio
# shellcheck shell=bash
set -euo pipefail

readonly CONFIG_DIR="/addons/genmon"
readonly GENMON_DIR="/opt/genmon"
readonly MARKER_FILE="${CONFIG_DIR}/modified_configs"
readonly LOG_FILE="/etc/genmon/kwlog.txt"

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
    bashio::log.green "${1}"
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

enable_mqtt_config() {
    if [ "${enable_mqtt}" != true ] && [ "${enable_mqtt}" != "true" ] && [ "${enable_mqtt}" != 1 ]; then
        return
    fi

    log_info "Enabling and setting up MQTT..."
    replace_value "${GENLOADER_CONF}" "\[genmqtt\]\\nmodule = genmqtt.py\\nenable = False" "[genmqtt]\nmodule = genmqtt.py\nenable = True"
    set_key_value "${GENMQTT_CONF}" "mqtt_address" "${mqtt_ip_address}"
    set_key_value "${GENMQTT_CONF}" "mqtt_port" "${mqtt_port}"
    set_key_value "${GENMQTT_CONF}" "username" "${mqtt_username}"
    set_key_value "${GENMQTT_CONF}" "password" "${mqtt_password}"
    set_key_value "${GENMQTT_CONF}" "flush_interval" "60"
    replace_value "${GENMQTT_CONF}" "numeric_json = False" "numeric_json = true"
}

ensure_config_dir

touch "${LOG_FILE}"

if [ ! -f "${MARKER_FILE}" ]; then
    log_info "Modifying configuration files..."

    replace_value "${GENMON_CONF}" "use_serial_tcp = False" "use_serial_tcp = True"
    replace_value "${GENMON_CONF}" "disableoutagecheck = False" "disableoutagecheck = true"

    replace_value "${MYMAIL_CONF}" "disableemail = false" "disableemail = true"
    replace_value "${MYMAIL_CONF}" "disableimap = false" "disableimap = true"
    replace_value "${MYMAIL_CONF}" "disablesmtp = false" "disablesmtp = true"

    if [ -f "${CONFIG_DIR}/requirements.txt" ]; then
        # log_warn "Installing requirements..."
        pip install --no-cache-dir -r "${CONFIG_DIR}/requirements.txt"
    fi

    append_if_missing "${GENMON_CONF}" "useraspberrypicputempgauge = false"
    set_key_value "${GENMON_CONF}" "nominalkw" "${generator_size}"
    set_key_value "${GENMON_CONF}" "fueltype" "${fuel_type}"
    set_key_value "${GENMON_CONF}" "sitename" "${sitename}"
    set_key_value "${GENMON_CONF}" "serial_tcp_address" "${serial_tcp_ip_address}"
    set_key_value "${GENMON_CONF}" "serial_tcp_port" "${serial_tcp_port}"

    enable_mqtt_config

    touch "${MARKER_FILE}"
    log_info "Config updates complete!"
fi

bashio::log.yellow "Starting GenMon services..."
"${GENMON_DIR}/startgenmon.sh" start -c "${CONFIG_DIR}" && tail -F /var/log/genmon.log