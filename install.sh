#!/usr/bin/env bash
# Ставит стек или применяет изменения из .env. Запускать повторно безопасно.
set -euo pipefail
cd "$(dirname "$(readlink -f "$0")")"

if ! docker compose version >/dev/null 2>&1; then
  echo "Нужен Docker с плагином Compose v2: https://docs.docker.com/engine/install/" >&2
  exit 1
fi

if [ ! -f .env ]; then
  # Сразу 0600: в .env лежит пароль администратора Grafana
  install -m 600 /dev/null .env
  # Читаем фиксированный кусок /dev/urandom: связка `tr </dev/urandom | head -c`
  # роняет tr по SIGPIPE (код 141) и под pipefail обрывает установку.
  PASS=$(LC_ALL=C tr -dc 'A-Za-z0-9' < <(head -c 512 /dev/urandom))
  # Пароль пишем через printf, а не аргументом sed: argv виден в `ps aux`
  sed '/^GRAFANA_ADMIN_PASSWORD=/d' .env.example >> .env
  printf 'GRAFANA_ADMIN_PASSWORD=%s\n' "${PASS:0:20}" >> .env
  echo "Создан .env, пароль Grafana сгенерирован."
fi

# Читаем по ключу, а не через source: значения не должны исполняться как код
env_get() { sed -n "s/^$1=//p" .env | tail -n 1; }

TOKEN=$(env_get TELEGRAM_BOT_TOKEN)
CHAT=$(env_get TELEGRAM_CHAT_ID)
if [ -n "$TOKEN$CHAT" ]; then
  if ! [[ "$TOKEN" =~ ^[0-9]+:[A-Za-z0-9_-]+$ && "$CHAT" =~ ^-?[0-9]+$ ]]; then
    echo "Проверьте TELEGRAM_BOT_TOKEN и TELEGRAM_CHAT_ID в .env: нужны оба, chat id — число." >&2
    exit 1
  fi
fi

# Каталог закрыт от других пользователей. Сам файл читает nobody внутри контейнера
mkdir -p generated
chmod 700 generated
{
  cat <<'YML'
route:
  receiver: default
  group_by: [alertname, instance]
  group_wait: 30s
  group_interval: 5m
  repeat_interval: 12h
receivers:
  - name: default
YML
  if [ -n "$TOKEN" ]; then
    cat <<YML
    telegram_configs:
      - bot_token: "$TOKEN"
        chat_id: $CHAT
        parse_mode: ""
        message: |-
          {{ range .Alerts }}{{ if eq .Status "firing" }}🔴{{ else }}🟢 Прошло:{{ end }} {{ .Annotations.summary }}
          {{ end }}
YML
  fi
} > generated/alertmanager.yml
chmod 644 generated/alertmanager.yml

docker compose up -d --remove-orphans
# Конфиги смонтированы файлами: compose не замечает, что их содержимое изменилось
docker compose restart alertmanager prometheus >/dev/null 2>&1

BIND=$(env_get GRAFANA_BIND)
echo
echo "Готово. Grafana: http://${BIND:-127.0.0.1}:3000"
echo "Логин $(env_get GRAFANA_ADMIN_USER), пароль: grep GRAFANA_ADMIN_PASSWORD .env"
if [ -z "$BIND" ] || [ "$BIND" = 127.0.0.1 ]; then
  echo "С другого компьютера: ssh -L 3000:127.0.0.1:3000 user@server"
fi
if [ -z "$TOKEN" ]; then
  echo "Алерты в Telegram выключены: заполните TELEGRAM_* в .env и запустите ./install.sh ещё раз."
fi
