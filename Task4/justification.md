# Обоснование Terraform-конфигурации

## Границы решения

Конфигурация разворачивает минимальный IaaS-срез портала самообслуживания в Yandex Cloud. Это не вся целевая data-платформа: клинический и банковский контуры, базы данных, Kafka и BI-сервисы должны иметь отдельные folders/VPC/state и собственные проекты. Узлы этого стенда обрабатывают только неклинический portal traffic; медицинские карты, истории, исследования и patient-linked payload здесь запрещены.

## Ресурсы и параметры

- Две private VM размещаются в `ru-central1-a` и `ru-central1-b`. Публичных IP и SSH-ingress нет; отказ одной VM или зоны не блокирует весь входной контур.
- Для каждой VM выбраны `standard-v3`, 2 vCPU, 4 GiB RAM и `core_fraction = 100`: этого достаточно для лабораторного web/API-узла без компромисса по задержкам. Production sizing определяется по SLI, профилю нагрузки и нагрузочному тесту.
- Boot SSD 32 GiB хранит ОС и Nginx. Отдельный реплицируемый SSD 64 GiB предназначен только для cache/telemetry buffer и не является источником данных. Non-replicated SSD исключён из допустимых значений.
- Внешний Network Load Balancer распределяет TCP/80 на два private-узла и проверяет `/healthz`. Для каждой subnet/AZ создаётся отдельная target group — так выполняется ограничение Yandex NLB и сохраняется межзонная отказоустойчивость. HTTP выбран только для технического стенда с безопасной статической страницей; DNS, сертификат и TLS/WAF должны быть добавлены после выделения домена до пользовательского запуска.
- Security Group разрешает application port только из `allowed_ingress_cidrs` и от встроенной цели `loadbalancer_healthchecks`; других входящих правил нет. Тестовый CIDR `192.0.2.0/24` необходимо заменить на адрес корпоративного VPN/proxy перед apply.
- Managed NAT и маршрут `0.0.0.0/0 → gateway_id` дают private-VM только исходящий доступ для пакетов и telemetry. NAT не является входным маршрутом. Один региональный gateway — разумный лабораторный минимум; для внешних allowlist с фиксированным egress IP потребуется отдельное решение.
- `preemptible = false` сохраняет качество сервиса. `deletion_protection = false` облегчает удаление лаборатории; для production NLB и state должны иметь защиту и break-glass-процесс.

## Что автоматизировано и что остаётся ручным

Terraform управляет VPC, двумя подсетями, route table, NAT gateway, Security Group, VM, boot/data disks, отдельной target group для каждой зоны, NLB и cloud-init. Связи заданы ссылками между ресурсами, поэтому Terraform сам строит порядок создания.

Ручной bootstrap: cloud/folder, billing и quotas; deployer service account; краткоживущие `YC_TOKEN`, `YC_CLOUD_ID`, `YC_FOLDER_ID`; approval сохранённого plan; remote state/locking. Backend нельзя создавать тем же state, который должен в нём храниться. В репозиторий не помещаются token, JSON-ключ, state и plan.

После инфраструктурного apply отдельно выполняются DNS/TLS, production application release, IdP/policy, monitoring alerts, backup/restore и security tests. Terraform создаёт границы инфраструктуры, но не доказывает отсутствие клинических полей — это обеспечивают data contracts, DLP и negative-path tests.

## Почему декларативный IaC

HCL фиксирует целевое состояние, а plan показывает разницу до изменения среды. Версионирование, review и единые variables уменьшают ручной drift; одинаковая конфигурация воспроизводит dev/stage/prod с разными `tfvars`. `for_each` по карте зон добавляет узел и subnet без копирования блоков, поэтому схема масштабируется горизонтально. Outputs дают безопасные идентификаторы и private IP для следующих модулей, не раскрывая credentials.

## Проверка в текущей среде

- Terraform `1.15.8`, Yandex provider `0.215.0`; архив CLI проверен по опубликованному SHA-256.
- `terraform fmt -check` — успешно.
- `terraform init -backend=false` — успешно в изолированной временной копии.
- `terraform validate` с загруженной схемой provider — успешно.
- `terraform graph -type=plan` — успешно; зависимости двух зон и target groups разрешены.
- `terraform plan` был запущен, но **не завершился из-за отсутствия авторизованных Yandex Cloud credentials** (`token` или service-account identity), cloud/folder и billing context.
- `terraform apply` и настоящий `apply-result.png` поэтому не создавались. Подменять их mock-выводом нельзя.

После выдачи доступа нужно заменить ingress CIDR, получить краткоживущие переменные окружения через service-account impersonation и выполнить `terraform plan -out=tfplan`, review, `terraform apply tfplan`, `terraform output`, затем `terraform plan -detailed-exitcode`. Только вывод `Apply complete!` и post-apply exit code `0` являются основанием для скриншота результата.
