#!/usr/bin/env bash
# Проверяет уже запущенный стек: данные реально собираются, а не просто «контейнеры Up».
set -euo pipefail
cd "$(dirname "$0")/.."
PASS=$(sed -n 's/^GRAFANA_ADMIN_PASSWORD=//p' .env)

# check <что> <команда>: ждёт до 2 минут
check() {
  local name=$1; shift
  for _ in $(seq 40); do
    if "$@" >/dev/null 2>&1; then echo "ok    $name"; return; fi
    sleep 3
  done
  echo "FAIL  $name" >&2
  "$@" >&2 || true
  exit 1
}
# prom <запрос>: запрос вернул хотя бы один ряд
prom() { curl -fsSG 127.0.0.1:9090/api/v1/query --data-urlencode "query=$1" | jq -e '.data.result | length > 0'; }
loki() { curl -fsSG 127.0.0.1:3100/loki/api/v1/query_range --data-urlencode "query=$1" | jq -e '.data.result | length > 0'; }
grafana() { curl -fsS -u "admin:$PASS" "127.0.0.1:3000$1" | jq -e "$2"; }

check "все цели отвечают"                prom 'count(up == 1) == 7 unless count(up == 0)'
check "диск сервера виден"               prom 'node_filesystem_size_bytes{mountpoint="/"}'
check "трафик самого сервера виден"      prom 'container_network_receive_bytes_total{id="/",interface=~"e.*"} > 0'
check "у контейнеров есть имена"         prom 'container_memory_working_set_bytes{name="grafana"}'
check "счётчик OOM есть"                 prom 'node_vmstat_oom_kill'
check "правила алертов загружены"        prom 'prometheus_rule_group_rules > 0'
check "Alertmanager подключён"           prom 'prometheus_notifications_alertmanagers_discovered == 1'
check "логи контейнеров идут в Loki"     loki '{job="docker",container="grafana"}'
check "дашборд загружен"                 grafana /api/dashboards/uid/server '.dashboard.panels | length > 10'
check "Grafana видит оба источника"      grafana /api/datasources 'length == 2'

# shellcheck disable=SC2016  # $instance и $__rate_interval это переменные Grafana
# Каждый запрос дашборда к Prometheus должен быть рабочим и не пустым
jq -r '.panels[] | select(.datasource.type == "prometheus") | .targets[].expr' grafana/dashboards/server.json \
  | sed 's/\$instance/server/g; s/\$__rate_interval/1m/g' \
  | while IFS= read -r expr; do check "панель: ${expr:0:60}" prom "$expr"; done

docker stop node-exporter >/dev/null
check "остановка цели замечена"          prom 'ALERTS{alertname="TargetDown"}'
docker start node-exporter >/dev/null
echo "Всё работает."
