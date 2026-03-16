# Closeout & Scale

## ClientReadyOutputs
- **Project brief** — Markdown / PDF — scope, value proposition, supported domains, open questions
- **Technical spec pack** — YAML + Markdown — `project-spec.yaml`, JSON contracts, architecture notes
- **Execution pack** — Markdown — workplan, automation tasks, meeting flow, owners
- **API contract bundle** — JSON + Markdown — stable output schemas, auth/rate-limit notes, sample payloads
- **Reliability pack** — Markdown / CSV — smoke test results, quality gate status, risk log
- **Handover pack** — Markdown — SOPs, extractor maintenance rules, escalation paths, reusable assets

## WeeklyStatusTemplate
**Week:**  
**Overall status:** Green / Amber / Red  

**Completed**
- 
- 

**In progress**
- 
- 

**Next**
- 
- 

**Quality gates**
- Contract stability:
- Extractor reliability:
- Pipeline reproducibility:
- Smoke tests:
- Anti-bot / ToS check:

**Risks / blockers**
- 

**Client decisions needed**
- 

## RiskLogTemplate
| Risk | Owner | Impact | Mitigation | Status |
|---|---|---|---|---|
| Anti-bot protection blocks crawling | Data Infrastructure Engineer | High | Retry strategy, proxy controls, lower crawl frequency | Open |
| ToS restrictions on target source | Product Lead | High | Source review before launch, exclude restricted domains | Open |
| HTML changes break extractor | Extractor Engineer | High | Domain-specific extractors, parsing tests, fallback selectors | Monitoring |
| Contract drift across endpoints | Platform/API Engineer | High | Schema validation, versioning, release gate | Monitoring |
| Pipeline or scheduler instability | QA & Reliability Engineer | Medium | Daily runs, alerts, recovery SOP | Open |

## PostMortemQuestions
- Did the delivered endpoint stay within spec and scope?
- Which extractor or domain failed most often, and why?
- Where did contract stability degrade?
- Did the pipeline remain reproducible and idempotent?
- Were anti-bot or ToS risks flagged early enough?
- Which automation task saved the most time?
- Which handoff artifact was missing or weak?
- What should become a standard template for the next lead?

## ReusableSkillOutline
1. **Ingest sources** — spec, setup, team, transcript, requirements, prior project docs
2. **Validate scope** — confirm in/out boundaries and supported domains
3. **Define contracts** — JSON schema, sample outputs, stability rules
4. **Plan execution** — sprints, owners, AI agents, quality gates
5. **Operationalize** — scheduler, automation tasks, monitoring, SOPs
6. **Client reporting** — weekly updates, risk log, meeting summaries
7. **Closeout** — deliverables pack, handoff, post-mortem
8. **Reuse** — save templates, decisions, extractor patterns, recovery steps to project
