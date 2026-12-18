# Jenkins для kbot

Завдання `kbot` завантажує [Declarative Pipeline](../../pipeline/jenkins.groovy)
з GitHub через **Pipeline script from SCM**. [Карта ресурсів](MAP.md) показує
мережу та власників компонентів. Урок 6.4, конспект с. 1–2 та
`week6/4.txt`, рядки 52–59, 74–82 і 121–125, пояснює Helm, агенти та параметри.
[Приклад курсу](https://github.com/den-vasyliev/kbot/blob/main/pipeline/jenkins.groovy)
адаптовано до модуля `kbot/` і кореневого Makefile.

## Запуск

Потрібні Linux amd64, Docker з BuildKit, Rune, Git, kubectl, Flux CLI 2.9.5,
curl, tar, unzip, jq та sha256sum. Залиште 4 CPU, 6 ГіБ RAM і 12 ГіБ диска.
Потрібен вихід у мережу для отримання образів, плагінів, коду та Go modules.
З кореня репозиторію виконайте

```bash
cd labs/jenkins
rune analyze
rune check
rune plan
rune run
```

Перевірте план перед створенням єдиного кластера `np-jenkins`. Rune готує
інструменти й локальний образ Jenkins, встановлює Flux та запускає перевірку Job.
Для повторної перевірки використовуйте `rune verify`.

## Збірка

Виконайте `rune ui`, відкрийте http://127.0.0.1:8080 і увійдіть як `admin`.
Отримайте згенерований пароль через `rune password` у приватному терміналі.
Виберіть **kbot → Build with Parameters**.

| Параметр | Типове значення | Вибір |
| --- | --- | --- |
| OS | linux | linux, darwin, windows |
| ARCH | amd64 | amd64, arm64 |
| SKIP_TESTS | false | пропустити go test |
| SKIP_LINT | false | пропустити go vet |

Тести виконуються на хості Jenkins. `make build` компілює під вибрану пару.
Завантажте файл у **Build Artifacts**, наприклад `bin/kbot-windows-arm64.exe`.
За умовою завдання використовується [built-in node](https://www.jenkins.io/doc/book/security/controller-isolation/).
Виконуйте лише довірений код. Для цієї лабораторної не потрібні Docker socket,
GitHub token чи TELE_TOKEN.

## Діагностика й видалення

Перегляньте `rune status`, потім **Build → Console Output**.
Після зміни маніфестів виконайте `rune sync` та `rune verify`.
Для відкату поверніть перевірену версію Groovy в Git і запустіть Job знову.
`rune destroy` видаляє кластер та історію Jenkins. Спочатку збережіть потрібні файли.

Якщо під час створення другого кластера containerd повідомляє
`failed to create fsnotify watcher: too many open files`, перевірте
`sysctl fs.inotify.max_user_instances`. На цьому хості для двох кластерів
знадобилося тимчасово збільшити ліміт зі 128 до 512. Rune не змінює sysctl.

## Конфігурація Jenkins

Helm запускає Jenkins 2.580.3 з одним executor і Job `kbot`. Поля для
відтворення через UI наведено нижче.

| Поле | Значення |
| --- | --- |
| Definition | Pipeline script from SCM |
| SCM | Git |
| Repository URL | https://github.com/vladtara/nProject.git |
| Branch Specifier | `*/main` |
| Script Path | `pipeline/jenkins.groovy` |

До першого запуску доступна кнопка **Build Now**. Після читання Groovy
Jenkins показує **Build with Parameters**. `rune verify` перевіряє синтаксис
Pipeline, відхилення некоректного файлу і SHA-256 артефактів двох збірок
(`linux/amd64` та `windows/arm64`). У другій збірці пропускається lint.
Команда `rune matrix` перевіряє всі шість пар OS та ARCH. Для чотирьох додаткових збірок
нативні тести пропускаються, а `go vet` залишається увімкненим.
Файл `bootstrap/plugins.lock` фіксує версії та SHA-256 плагінів Git,
Workflow і Configuration as Code із залежностями за даними Jenkins Update Center.
