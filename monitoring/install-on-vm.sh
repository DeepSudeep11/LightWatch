#!/usr/bin/env bash

set -euo pipefail

if [[ "${EUID}" -ne 0 ]]; then
    echo "Run this installer with sudo."
    exit 1
fi

SOURCE_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TIMESTAMP="$(date -u +%Y%m%dT%H%M%SZ)"
BACKUP_DIR="/var/backups/lightwatch-task9/${TIMESTAMP}"
PROMETHEUS_RULES="/etc/prometheus/rules/lightwatch_rules.yml"
PROMETHEUS_CONFIG="/etc/prometheus/prometheus.yml"

if [[ ! -s "${SOURCE_DIR}/prometheus/prometheus.yml" \
    || ! -s "${SOURCE_DIR}/prometheus/lightwatch_rules.yml" \
    || ! -s "${SOURCE_DIR}/grafana/provisioning/datasources/prometheus.yaml" \
    || ! -s "${SOURCE_DIR}/grafana/provisioning/dashboards/lightwatch.yaml" \
    || ! -s "${SOURCE_DIR}/grafana/dashboards/lightwatch-sre.json" ]]; then
    echo "A required Task 9 monitoring file is missing."
    exit 1
fi

promtool check rules "${SOURCE_DIR}/prometheus/lightwatch_rules.yml"
promtool check config "${SOURCE_DIR}/prometheus/prometheus.yml"
python3 -m json.tool "${SOURCE_DIR}/grafana/dashboards/lightwatch-sre.json" >/dev/null

mkdir -p "${BACKUP_DIR}" \
    /etc/prometheus/rules \
    /etc/grafana/provisioning/datasources \
    /etc/grafana/provisioning/dashboards \
    /var/lib/grafana/dashboards/lightwatch

if [[ -f "${PROMETHEUS_RULES}" ]]; then
    cp -a "${PROMETHEUS_RULES}" "${BACKUP_DIR}/lightwatch_rules.yml"
fi
if [[ -f "${PROMETHEUS_CONFIG}" ]]; then
    cp -a "${PROMETHEUS_CONFIG}" "${BACKUP_DIR}/prometheus.yml"
fi
if [[ -f /etc/grafana/provisioning/datasources/lightwatch-prometheus.yaml ]]; then
    cp -a /etc/grafana/provisioning/datasources/lightwatch-prometheus.yaml "${BACKUP_DIR}/"
fi
if [[ -f /etc/grafana/provisioning/dashboards/lightwatch.yaml ]]; then
    cp -a /etc/grafana/provisioning/dashboards/lightwatch.yaml "${BACKUP_DIR}/"
fi
if [[ -f /var/lib/grafana/dashboards/lightwatch/lightwatch-sre.json ]]; then
    cp -a /var/lib/grafana/dashboards/lightwatch/lightwatch-sre.json "${BACKUP_DIR}/"
fi

install -o root -g root -m 0644 \
    "${SOURCE_DIR}/prometheus/lightwatch_rules.yml" "${PROMETHEUS_RULES}"
install -o root -g root -m 0644 \
    "${SOURCE_DIR}/prometheus/prometheus.yml" "${PROMETHEUS_CONFIG}"
install -o root -g root -m 0644 \
    "${SOURCE_DIR}/grafana/provisioning/datasources/prometheus.yaml" \
    /etc/grafana/provisioning/datasources/lightwatch-prometheus.yaml
install -o root -g root -m 0644 \
    "${SOURCE_DIR}/grafana/provisioning/dashboards/lightwatch.yaml" \
    /etc/grafana/provisioning/dashboards/lightwatch.yaml
install -o grafana -g grafana -m 0644 \
    "${SOURCE_DIR}/grafana/dashboards/lightwatch-sre.json" \
    /var/lib/grafana/dashboards/lightwatch/lightwatch-sre.json

promtool check rules "${PROMETHEUS_RULES}"
promtool check config /etc/prometheus/prometheus.yml

systemctl restart prometheus
systemctl restart grafana-server
curl --fail --silent http://127.0.0.1:9090/-/ready >/dev/null
curl --fail --silent http://127.0.0.1:3000/api/health >/dev/null

echo "Task 9 monitoring provisioned."
echo "Backup: ${BACKUP_DIR}"
echo "Dashboard: http://127.0.0.1:3000/d/lightwatch-sre/lightwatch-sre"