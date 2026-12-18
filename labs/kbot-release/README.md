# Kbot Helm release

[Карта ресурсів](MAP.md) · [Chart](kbot/) · [Workflow](../../.github/workflows/kbot-release.yml)

Окремий kind-кластер для перевірки Helm-пакета бота з кореневого `kbot/`.
Потрібні Linux amd64, Docker, Go, Rune, kubectl, Flux CLI, curl, tar, unzip, jq та gh.
З цієї папки виконайте `rune check`, `rune plan`, `rune run`. Стан через
`rune status`, повторна перевірка через `rune verify`. Для видалення виконайте `rune destroy`.

Курс 5.5, рядки 53–68, описує values, lint і template. Конспект 5.4 с. 1–2
пояснює Helm. Урок 6.3, рядки 44–58 і конспект с. 1–2, описує події GitHub Actions та jobs.

## Пакет та встановлення

[Реліз v0.1.0](https://github.com/vladtara/nProject/releases/tag/v0.1.0) · [kbot-0.1.0.tgz](https://github.com/vladtara/nProject/releases/download/v0.1.0/kbot-0.1.0.tgz) · [Інструкція встановлення](kbot/README.md)

Реліз містить chart, два Linux-образи та SHA256SUMS. Образи постачаються як архіви.
`localhost:5000/vladtara` — локальна назва для імпорту. Перед звичайним
`helm install` завантажте відповідний образ на вузол за інструкцією.
Для іншого registry змініть `image.repository` і збережіть тег з архітектурою.

```bash
cd labs/kbot-release
rune run
export KUBECONFIG="$PWD/.state/kubeconfig"
kubectl -n np-kbot-release get helmrelease,pods
kubectl -n np-kbot-release logs deployment/kbot
rune install-url
```

Очікуваний результат — `Demo reply verified: kbot 0.1.0`. Команда `demo` раз на хвилину
викликає справжній обробник /version з локальним HTTP-сервером. Для реального
Telegram створіть Secret з ключем TELE_TOKEN і задайте `TELE_TOKEN.existingSecret`
у власному namespace за інструкцією. Не зберігайте токен у Git, values чи OCI.
Лабораторія використовує Linux amd64, один вузол і один Pod бота. CI збирає
arm64 через кроскомпіляцію. Запуск на фізичному ARM-вузлі потребує окремої перевірки.

## Автоматизація

- `rune package` перевіряє lint, рендер для обох архітектур, відмову для невідомої архітектури та створює архів у `.state/dist/`.
- `rune sync` збирає образи, імпортує amd64 у kind та публікує chart і маніфести до локального registry. Flux керує HelmRelease. Після змін запустіть `rune verify`.
- `rune install-url` перевіряє контрольні суми, публічний URL і окреме встановлення в `kbot-install`. Після перевірки тимчасовий release видаляється.
- `gh workflow run kbot-release.yml --ref main` запускає перевірку в тимчасовому кластері GitHub Actions. Додавання `-f publish=true` створює GitHub Release з перевірених артефактів і тестує URL. Перед новою публікацією оновіть версію в Chart.yaml, values.yaml, OCIRepository, інструкції та коді бота.

## Діагностика і відкат

`rune status` показує стан вузла та Flux. Для помилок завантаження образу звірте
тег у `kubectl -n np-kbot-release describe pod -l app.kubernetes.io/name=kbot` з
`docker exec np-kbot-release-control-plane crictl images`. Для запуску двох кластерів
на цій машині знадобилося 256 inotify instances замість 128. Скрипти не змінюють sysctl.
Для відкату Flux поверніть попередню версію коду і chart, виконайте `rune sync` і
`rune verify`. Для ручного релізу використовуйте `helm history kbot` та `helm rollback kbot REVISION`.
