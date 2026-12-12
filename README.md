# Docker Monitoring Stack

[![CI](https://github.com/RoXyGeNOFF/docker-monitoring-stack/actions/workflows/ci.yml/badge.svg)](https://github.com/RoXyGeNOFF/docker-monitoring-stack/actions/workflows/ci.yml)

Мониторинг сервера и контейнеров одной командой: метрики, логи, готовый дашборд и алерты в Telegram. Prometheus, Alertmanager, Loki, Alloy и Grafana в Docker Compose.

*One-command monitoring for a single Docker host: metrics, logs, a ready dashboard and Telegram alerts. Docs in Russian.*

```bash
git clone https://github.com/RoXyGeNOFF/docker-monitoring-stack.git
cd docker-monitoring-stack
./install.sh
```

Откройте http://127.0.0.1:3000. Логин `admin`, пароль лежит в `.env`. Дашборд «Сервер и контейнеры» откроется сразу, настраивать ничего не нужно.

С другого компьютера: `ssh -L 3000:127.0.0.1:3000 user@server`.

## Что вы получите

- **Сервер:** CPU, память, диски, сеть, время работы.
- **Контейнеры:** CPU и память каждого, по именам.
- **Логи** всех контейнеров и `/var/log` с поиском. Ошибки вынесены на дашборд.
- **Алерты**, проверенные тестами:

| Алерт | Когда срабатывает |
|---|---|
| `DiskAlmostFull` | свободно меньше 10% |
| `DiskFillsWithin24h` | при текущей скорости место кончится за сутки |
| `OomKill` | ядро убило процесс из-за нехватки памяти |
| `MemoryLow` | 10 минут свободно меньше 10% памяти |
| `CpuBusy` | 15 минут CPU занят больше чем на 90% |
| `ContainerRestarting` | контейнер перезапускается по кругу |
| `TargetDown` | источник метрик не отвечает 3 минуты |

## Алерты в Telegram

1. Создайте бота у [@BotFather](https://t.me/BotFather) и напишите ему любое сообщение.
2. Узнайте свой chat id, например у [@userinfobot](https://t.me/userinfobot).
3. Впишите в `.env` `TELEGRAM_BOT_TOKEN` и `TELEGRAM_CHAT_ID`, запустите `./install.sh` ещё раз.

## Требования

Linux, Docker с Compose v2, свободные порты 3000, 9090, 9093, 3100 и 12345 на loopback.

## Настройки

Всё в `.env`. После изменений запустите `./install.sh`.

| Переменная | По умолчанию | |
|---|---|---|
| `GRAFANA_BIND` | `127.0.0.1` | адрес Grafana. Для локальной сети впишите IP сервера |
| `PROMETHEUS_RETENTION` | `15d` | сколько хранить метрики |
| `LOKI_RETENTION_PERIOD` | `168h` | сколько хранить логи |
| `TELEGRAM_BOT_TOKEN`, `TELEGRAM_CHAT_ID` | пусто | алерты в Telegram |

`GRAFANA_ADMIN_PASSWORD` действует только при первом запуске, потом пароль меняется в самой Grafana.

**Ещё один сервер:** поставьте на него node_exporter и добавьте адрес в `prometheus/prometheus.yml`, пример там же. **Свои дашборды:** положите JSON в `grafana/dashboards/`.

## Управление

```bash
./status.sh             # состояние
./logs.sh               # логи стека
./update.sh             # применить новые версии после git pull
./uninstall.sh          # удалить контейнеры, данные останутся
docker compose down -v  # удалить вместе с данными
```

## Безопасность

- Все порты слушают только `127.0.0.1`. У Prometheus, Loki и Alertmanager нет авторизации, наружу их открывать нельзя.
- Чтобы открыть Grafana в интернет, поставьте перед ней reverse proxy с TLS.
- cAdvisor запускается с `privileged`, Alloy от root с доступом к `docker.sock`. Без этого не собрать метрики и логи контейнеров, но учитывайте это на чужих серверах.
- `.env` и `generated/` содержат пароль и токен. В git они не попадают.

## Переход со старой версии

Раньше репозиторий назывался `Prometheus-Loki-Promtail-Grafana-ALLinOne`, старые ссылки работают. После `git pull` запустите `./install.sh`, данные сохранятся. Важно: **Grafana теперь по умолчанию доступна только с самого сервера.** Чтобы вернуть доступ по сети, задайте `GRAFANA_BIND` в `.env`.

Перед переходом сделайте копию тома Grafana: обновляется её мажорная версия, и откатить базу назад нельзя.

## Как это проверяется

На каждый коммит CI ставит стек с нуля и [проверяет](tests/smoke.sh), что данные действительно идут: имена контейнеров на месте, логи доходят до Loki, каждая панель дашборда возвращает значения, а остановка цели поднимает алерт.

## Лицензия

[MIT](LICENSE)

<sub>Поддержать проект: USDT TRC20 `TDb2rmYkYGoX2o322JmPR12oAUJbkgtaWg`</sub>
