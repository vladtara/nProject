# 5. Адміністрування Kubernetes і Helm

Передумови — компоненти кластера та context (4.4–4.5). У `week5/info.txt` окремі посилання на Kubernetes Core Objects і Helm.

| Урок | Мета й поняття | Практика, за якою перевірити розуміння |
| --- | --- | --- |
| 5.1 | Розрізнити get, top, create та apply, вибір namespace і формат виводу kubectl. | За scripts/kubeplugin і збереженим прикладом пояснити, звідки беруться CPU та memory і як вибрано namespace. |
| 5.2 | Пов’язати Pod, ReplicaSet, Deployment і Service. Пояснити роль labels та selector. | Зіставити labels і selector в AsciiArtify/mvp/workload.yaml. Передбачити наслідок розбіжності. |
| 5.3 | Читати YAML, spec, probes та зв’язок PV і PVC. | Знайти readinessProbe і посилання на PVC у шаблоні registry. Пояснити наслідки невдалої перевірки готовності. |
| 5.4 | Розділити chart, repository, release та результат helm template. | За Monitoring/charts/registry простежити шлях параметра image від values.yaml до Deployment. |
| 5.5 | Налаштувати values, перевірити chart через lint і template. Лише TXT. | Передбачити результат helm template demo Monitoring/charts/registry --set storage=8Gi та знайти змінене поле без інсталяції. |

Перевіряй, чи є Helm локально. Якщо немає, розбери підстановку без виконання. Вивід шаблону не доводить працездатність кластера.
