#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$(readlink -f "$0")")"

if [ ! -f .env ]; then
  echo "Файл .env не найден. Создаю из .env.example"
  # Сразу 0600: в .env лежит пароль администратора Grafana
  install -m 600 /dev/null .env
  # Генерация случайного пароля для Grafana.
  # Читаем фиксированный кусок /dev/urandom: связка `tr </dev/urandom | head -c`
  # роняет tr по SIGPIPE (код 141) и под pipefail обрывает установку.
  PASS=$(LC_ALL=C tr -dc 'A-Za-z0-9' < <(head -c 256 /dev/urandom))
  PASS=${PASS:0:16}
  # Пароль пишем через printf, а не аргументом sed: argv виден в `ps aux`
  sed '/^GRAFANA_ADMIN_PASSWORD=/d' .env.example >> .env
  printf 'GRAFANA_ADMIN_PASSWORD=%s\n' "$PASS" >> .env
  echo "Пароль Grafana сгенерирован и записан в .env (переменная GRAFANA_ADMIN_PASSWORD)."
fi

docker compose up -d
echo "Сервисы запущены."
echo "Grafana: http://localhost:3000 (логин: $(grep GRAFANA_ADMIN_USER .env | cut -d= -f2))"
