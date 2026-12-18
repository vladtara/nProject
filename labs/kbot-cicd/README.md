# Kbot CI/CD

[Карта ресурсів](MAP.md) · [Workflow](../../.github/workflows/kbot-cicd.yml) · [Chart](helm/)

Після push до `develop` GitHub Actions тестує код, публікує образ Linux amd64
та фіксує новий тег у Helm values. Argo CD відстежує цей каталог у Git.
Flux встановлює контролери й Application. Лише Argo CD керує Deployment бота.

Урок 6.3, конспект с. 1–2 та `week6/3.txt`, рядки 77–104, описує версіонування,
публікацію і оновлення values. Урок 4.6, рядки 65–76, пояснює синхронізацію Argo CD.
Використано Makefile і Dockerfile з кореня та адаптацію chart з `labs/kbot-release`.

З цієї папки запустіть `rune check`, `rune plan`, `rune run`. Для перевірки
використовуйте `rune status` і `rune verify`. Після роботи — `rune destroy`.

## Передумови і запуск

Потрібні Linux amd64, Docker з Buildx, Make, Git, gh, kubectl, Flux CLI 2.9.5, Rune,
jq, tar, unzip і curl. Запас для вузла — 4 CPU і 5 ГіБ. Rune завантажує перевірені
Helm 3.19.4 та OpenTofu 1.13.11. Працюйте на актуальному коміті `develop`.

```bash
git switch develop
git pull --ff-only
cd labs/kbot-cicd
rune run
export KUBECONFIG="$PWD/.state/kubeconfig"
kubectl -n argocd get application kbot
kubectl -n np-kbot-cicd logs deploy/kbot
```

Стан має бути `Synced` і `Healthy`. Перевірка звіряє Git SHA, посилання та ID образу
в containerd, відповідь на /version і помилку для некоректного аргументу.
`rune build` виконує тести всередині Docker та запускає образ без зовнішньої мережі.
`rune offline` перевіряє локальні Kustomize-ресурси і Bash.

## Як проходить реліз

1. Job `image` збирає код з `kbot/` через кореневі Makefile і Dockerfile. Формат
   `ghcr.io/vladtara/kbot:v<appVersion>-<короткий SHA>-linux-amd64`.
2. Job `promote` після успішного pull змінює лише `helm/values.yaml`,
   виконує Helm lint, template і package. Стандартний GITHUB_TOKEN дозволяє
   оновити гілку без рекурсивного запуску. Push без force захищає новіші коміти.
3. Job `deploy` створює окремий тимчасовий kind-кластер. Flux встановлює Argo CD
   через OCI та створює AppProject і Application. Argo CD читає `develop` з GitHub.
   Права проєкту обмежені Deployment і Secret у namespace `np-kbot-cicd`.
   Runner використовує короткочасний токен з `packages: read` для pull з GHCR.

Локальний кластер залишається після тесту. Для приватного пакета передайте
`GHCR_TOKEN` з правом читання через захищене середовище під час `rune run`.
Без нього Rune спочатку пробує Docker pull і, якщо registry вимагає вхід,
імпортує копію з Actions за SHA та перевіряє ID. Копія доступна сім днів.
Для наступного приватного образу без токена оновіть локальну гілку та виконайте
`rune sync` і `rune verify`. Не комітьте секрети, kubeconfig або OpenTofu state.

## Telegram і діагностика

У demo-режимі бот викликає реальний обробник /version через loopback API.
Для живого polling створіть Secret у namespace бота з ключем TELE_TOKEN і вкажіть
його назву в `TELE_TOKEN.existingSecret` для окремої інсталяції. Використовуйте
одну репліку на токен. Workflow перевіряє саме demo-режим.

Якщо синхронізація затримується, перегляньте `rune status`,
`kubectl -n argocd describe application kbot` і
`kubectl -n np-kbot-cicd describe pod -l app.kubernetes.io/name=kbot`.
Для відкату поверніть зміни коду через `git revert` на develop. Новий push
заново збере протестовану версію та оновить values. `rune destroy` видаляє локальний кластер.
