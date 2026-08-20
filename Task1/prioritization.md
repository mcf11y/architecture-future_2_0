# Приоритизация проблем

Приоритет определяется влиянием на выручку, time-to-market, качество медицинских/финансовых сервисов и безопасность регулируемых данных. Идентификаторы соответствуют [`problem-analysis.md`](problem-analysis.md).

## Сводная приоритизация

| ID | MoSCoW | Эйзенхауэр | Приоритетная мера и обоснование |
|---|---|---|---|
| **P01** | Must | Q1 | Заморозить новую логику в legacy, стабилизировать и мигрировать по strangler: риск простоя и безопасности. |
| **P02** | Must | Q1 | Разделить operational и analytical workloads: защита клинических/финансовых сервисов. |
| **P03** | Must | Q1 | Вынести приоритетные отчёты в semantic/OLAP-слой и запустить portal MVP: обязательная годовая цель. |
| **P04** | Must | Q1 | Зафиксировать домены, Data Owners, contracts и SLO: основа независимых релизов. |
| **P05** | Must | Q1/Q2 | Q1 — freeze и inventory каждого Camel route: operational API/event, data delivery, adapter или business orchestration; назначить owner/SLO. Q2 — strangler: dual-run/count-hash только для read/data; для commands — shadow/dry-run или one-active canary, idempotency, business-result reconciliation и traffic rollback. |
| **P06** | Must | Q1 | Физически разделить медицинский, банковский и аналитический контуры; клинические данные блокировать до ingestion. |
| **P07** | Must | Q1 | До открытия self-service внедрить IdP, RBAC+ABAC, RLS/CLS, masking и audit. |
| **P08** | Must/Should | Q2 | Must — owner, catalog, classification, DQ и минимальный реестр KPI; Should — полный MDM и автоматизация lineage. |
| **P09** | Must | Q1 | Выделить защищённый путь EHR/PACS ↔ ИИ; в аналитику отдавать только очищенную агрегированную телеметрию. |
| **P10** | Must | Q1 | Согласовать RPO/RTO/SLO и пройти restore/DR-тест: простой влияет на лечение и финоперации. |
| **P11** | Must | Q1/Q2 | Q1 — план волн, reconciliation и rollback; Q2 — миграция с ограниченным dual-run. |
| **P12** | Must/Should | Q2 | Must — базовые quotas, workload isolation и trust boundary; Should — FinOps и автоматизированный onboarding. |

## Матрица Эйзенхауэра

|  | Срочно | Не срочно |
|---|---|---|
| **Важно** | **Q1:** P01, P02, P03, P04, P06, P07, P09, P10; freeze и планирование для P05/P11. | **Q2:** миграция P05/P11, governance P08, isolation/FinOps/onboarding P12. |
| **Не важно стратегически** | **Q3:** только временный ремонт существующих отчётов и legacy-маршрутов с owner и сроком удаления. | **Q4:** big bang rewrite, real-time для всех данных, косметическая миграция редко используемых отчётов. |

## Дополнительные границы MoSCoW

- **Could:** near-real-time для отдельных экономически обоснованных наборов, рекомендации данных в портале, advanced FinOps.
- **Won’t в течение года:** перенос медкарт, историй, снимков и исследований в аналитику; единая физическая БД всех доменов; полное выключение всего legacy независимо от риска.

## Связь с целями бизнеса

| Цель | Критичные проблемы |
|---|---|
| Выручка и непрерывность услуг | P01, P02, P05, P10, P11 |
| Time-to-market новых направлений | P04, P05, P12 |
| Качество медицинских и финансовых сервисов | P02, P06, P09, P10 |
| Быстрые отчёты и единые KPI | P03, P08 |
| Безопасность и регуляторика | P06, P07, P09, P10 |

## Порядок выполнения

1. **0–2 месяца:** доменные границы, классификация Camel routes и их владельцев, security guardrails, legacy freeze, RPO/RTO и restore-тест.
2. **2–6 месяцев:** cloud foundation, ingestion, lakehouse, catalog/policy и первые быстрые отчёты.
3. **6–9 месяцев:** portal/semantic MVP, перенос приоритетных Power BI-моделей, workload isolation.
4. **9–12 месяцев:** onboarding нового домена, DR-тесты и вывод legacy после reconciliation/cutover.
