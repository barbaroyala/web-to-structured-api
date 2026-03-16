# Project Delivery Team

## HumanRoles

**Product Lead** - Owns product scope and priorities - Confirms
supported domains and roadmap - Approves milestone completion

**Data Infrastructure Engineer** - Builds crawler, scheduler and
extraction infrastructure - Maintains normalization pipeline and JSON
contracts

**Extractor Engineer** - Develops domain‑specific extractors - Maintains
parsing reliability when HTML changes

**Platform / API Engineer** - Implements API endpoints and contract
stability - Handles rate limiting, auth, and integration readiness

**QA & Reliability Engineer** - Designs test suites and smoke tests -
Monitors extraction reliability and pipeline stability

## AI_Agents

**SpecGuardian** - Purpose: Enforce adherence to `project-spec.yaml` -
Inputs: specifications, architecture docs, PRs - Outputs: compliance
checks, spec drift warnings - Tools: spec parser, diff checker -
Guardrails: never modify scope; only flag inconsistencies

**ExtractorBuilder** - Purpose: Generate and update domain-specific
extractors - Inputs: target URLs, HTML structure, extraction rules -
Outputs: extractor modules and parsing tests - Tools: scraping
frameworks, HTML parser templates - Guardrails: avoid brittle selectors;
enforce normalization

**PipelineOperator** - Purpose: Maintain crawl → extract → normalize
pipeline - Inputs: crawl schedules, transcripts, extraction results -
Outputs: structured JSON outputs and pipeline logs - Tools: scheduler,
queue system, monitoring - Guardrails: ensure idempotent and
reproducible runs

**QualitySentinel** - Purpose: Validate output data quality and contract
stability - Inputs: pipeline outputs, test results - Outputs: quality
reports, failure alerts - Tools: schema validator, test runner -
Guardrails: block releases if contract integrity fails

## QualityGates

Definition of Done:

-   JSON output contract validated and stable
-   Extractor works for supported domain
-   Pipeline execution reproducible and idempotent
-   Smoke tests pass for crawling and extraction
-   Data normalization confirmed
-   No critical anti‑bot or ToS violations detected

## EscalationRules

**Extractor failures** → Escalate to Extractor Engineer

**Pipeline instability or scheduler failures** → Escalate to Data
Infrastructure Engineer

**API contract changes or integration breaks** → Escalate to
Platform/API Engineer

**Scope conflicts or milestone delays** → Escalate to Product Lead

**Repeated quality gate failures** → Escalate to QA & Reliability
Engineer and Product Lead
