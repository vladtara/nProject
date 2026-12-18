# API canary через Ambassador

На одному `/api/` звичайні клієнти отримують `k8sdiy-api:599e1af`.
QA з правильним паролем і `X-Mode: qa` отримує `k8sdiy-api:802e329`.
[Карта ресурсів](MAP.md) · [Маніфест canary](releases/apps/new.yaml) · [Вихідний chart](https://github.com/den-vasyliev/go-demo-app/tree/41810beb32195656fe00a2fdf80e90be98361656/helm)

## Відповідь на завдання

З каталогу клонованого `go-demo-app` виконайте команду для namespace поточного релізу.
У цій лабораторії він називається `np-api-canary`. Якщо встановили chart у
`default`, приберіть `-n np-api-canary`.

```bash
helm template new-version ./helm -n np-api-canary \
  -s templates/api-deploy.yaml \
  -s templates/api-svc.yaml \
  -s templates/app-configmap.yaml \
  -s templates/secret.yaml \
  --set image.tag=build-802e329 \
  --set api.header=qa \
  --set nats.service.name=current-version-nats
```

[Helm template](https://helm.sh/docs/helm/helm_template/) генерує YAML локально.
Тільки після встановлення цього YAML може з’явитися Pod. У лабораторії `rune render`
виконує команду, а `rune sync` передає обидва релізи у Flux через локальний OCI registry.
Сирий результат у `.state/new.yaml` містить демонстраційну ліцензію. У Git і OCI
замість значення зберігаємо змінну для Flux post-build substitution.

## Діагноз

| Спостереження в namespace ticket | Причина | Виправлення |
| --- | --- | --- |
| `ContainerCreating`, `FailedMount` | Том `data` потребує `new-version-configmap` для `/data` | Додати `app-configmap.yaml` |
| Після додавання ConfigMap з’явився `CreateContainerConfigError` | `APP_LICENSE` читає ключ `license` із відсутнього `new-version-secret` | Додати `secret.yaml` |
| Сам Deployment не створює маршрут | Ambassador читає `getambassador.io/config` у Service | Додати `api-svc.yaml` і `api.header=qa` |

У [шаблоні Deployment](https://github.com/den-vasyliev/go-demo-app/blob/41810beb32195656fe00a2fdf80e90be98361656/helm/templates/api-deploy.yaml)
імена обох залежностей містять `.Release.Name`. Об’єкти `current-version` мають інші імена.
NATS subchart створив Service `current-version-nats`, тому явно передаємо цю назву обом API.
Початковий GET версії працював і з типовим `nats-cluster`.

Фрагменти фактичних Events у `ticket` під час відтворення

```text
FailedMount  MountVolume.SetUp failed for volume "data" : configmap "new-version-configmap" not found
Failed       Error: secret "new-version-secret" not found
```

[Шаблон Service](https://github.com/den-vasyliev/go-demo-app/blob/41810beb32195656fe00a2fdf80e90be98361656/helm/templates/api-svc.yaml)
додає умову `headers.x-mode: qa` до Mapping з тим самим `prefix: /api/`.
Вагу `api.canary` залишаємо за замовчуванням. Друга версія не бере частку випадкових запитів.

## Запуск

Працюйте з `labs/api-canary/`. Потрібні Linux amd64, Docker, Rune, kubectl, Flux CLI 2.9.5,
Git, curl, jq, tar, unzip, OpenSSL, Python 3 і PyYAML. Орієнтир для вузла — 4 CPU та
6 ГіБ вільної пам’яті. Перший запуск потребує мережі. Rune завантажує перевірені
OpenTofu 1.13.11 та Helm 3.19.4 у `.tools/` і фіксує версію chart у `.state/go-demo-app`.

```bash
rune check
rune plan
rune run
rune status
rune verify
rune forward
```

`rune forward` утримує локальний порт 8080 до Ctrl+C. В іншому терміналі з цієї ж папки
перевірте той самий URL трьома способами.

```bash
curl -i http://127.0.0.1:8080/api/
curl -i -H 'X-Mode: qa' http://127.0.0.1:8080/api/
curl -i -H 'X-Mode: qa' --netrc-file .state/qa.netrc http://127.0.0.1:8080/api/
```

Очікуйте 200 зі старою версією, 401, потім 200 із новою версією.
`rune verify` відкриває тимчасовий порт, перевіряє обидві ревізії Flux, виконує 10 пар
запитів і тестує відсутній та хибний пароль. Потім з Pod `cache` перевіряє прямі
TCP-з’єднання. Стабільний Service доступний, звернення до canary має завершитися
таймаутом через 3 секунди.

## Межі доступу

Заголовок контролює маршрутизацію. Будь-хто може його підставити.
Тому в лабораторії Service `ambassador:80` веде до [NGINX](releases/apps/nginx.conf)
з [Basic Auth](https://nginx.org/en/docs/http/ngx_http_auth_basic_module.html).
Він перевіряє локальний QA-акаунт, перезаписує X-Mode, видаляє Authorization і
передає запит Ambassador по HTTP/1.1. Перевірку додає саме лабораторія.
Одна команда Helm для вихідного chart налаштовує лише вибір версії.

Тримайте `.state/qa.netrc` приватним. Доступ лише через loopback. Обидва API мають
ClusterIP. NetworkPolicy дозволяє підключення до canary тільки від Pod Ambassador
у тому самому namespace за умови підтримки політик CNI. Не видавайте клієнтам
права port-forward до довільних Pod. Для зовнішнього середовища потрібні TLS,
персональні облікові записи з групою QA й заміна тестових налаштувань бази даних.

## Повторення інциденту

На окремому етапі після `rune cluster` можна тимчасово розгорнути оригінальний chart
у namespace `ticket`. Він використовує NodePort усередині kind. Не запускайте
другу копію поруч з основною на хості з обмеженим inotify.

```bash
rune current
rune ticket-forward
# В іншому терміналі
curl http://127.0.0.1:8080/api/
rune broken
rune diagnose
rune partial
rune diagnose
rune clean-repro
```

Дайте kubelet час на повторні спроби між кроками. `rune broken` пакує результат
вибору лише Deployment у тимчасовий Helm release. `rune partial` додає тільки
ConfigMap. `rune clean-repro` прибирає обидва тестові релізи й тимчасовий NATS PVC.
Після цього запускайте `rune run`.

## Діагностика та відкат

```bash
export KUBECONFIG="$PWD/.state/kubeconfig"
kubectl -n np-api-canary get pods,svc,pvc
kubectl -n np-api-canary describe pods -l app=new-version-api
kubectl -n np-api-canary logs deploy/ambassador -c ambassador --tail=20
flux get kustomizations
```

У старому NATS reloader під час відтворення виникло `too many open files`.
У фінальному рендері вимкнено reloader, тестовий nats-box і exporter з дубльованим
портом. Для Ambassador встановлено `maxSurge: 0` і `maxUnavailable: 1`, щоб під час
заміни gateway не працювали дві копії. Це може коротко перервати доступ до API.

Для відкату приберіть рядок `- new.yaml` із `releases/apps/kustomization.yaml`
та запустіть `rune sync`. Перевірте звичайний запит. Для повернення canary відновіть
рядок, виконайте `rune sync` та `rune verify`. Згенеровані `current.yaml` і
`new.yaml` оновлює `rune render`. Змінюйте параметри у `scripts/render.sh`.
`rune offline` перевіряє локальний рендер без завантажень.
`rune destroy` після підтвердження видаляє кластер і його дані.

Матеріали курсу — урок 5.4, конспект с. 1–2 та `week5/4.txt`, рядки 100–123
про шаблони й автоматичну конфігурацію API Gateway. Урок 8.3, конспект с. 2 та
`week8/3.txt`, рядки 57–65 про контроль доступу до мережевого трафіку.
