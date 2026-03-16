# Project Sources

## ProjectSources

files / notes / channels to upload or link

**Core specification** - `project-spec.yaml` -- single source of truth
for scope, architecture constraints, and risks. - `project-setup.md` --
workspace rules, milestones, and project instructions. -
`project-team.md` -- roles, AI agents, quality gates, and escalation
paths.

**Architecture & planning** - `requirements.md` -- minimum contracts
(video input → transcript → structured analysis). -
`implementation-plan.md` -- step sequence for validation, domain
definition, adapter build, and tests. - `analysis.md` -- risks,
dependencies, and priority evaluation.

**Source inputs** - `/sources/videos/` -- raw video inputs used to
generate transcripts. - `/sources/transcripts/` -- cleaned transcripts
derived from source videos. - `/sources/analysis/` -- structured
analyses generated from transcripts.

**Operational docs** - `/docs/contracts/` -- JSON output contracts and
schemas. - `/docs/extractors/` -- domain‑specific extraction rules. -
`/docs/pipeline/` -- crawler → extractor → normalization pipeline notes.

**Channels** - `#api-design` - `#extractors` - `#pipeline-ops` -
`#quality-gates`

## ConnectedApps

apps to enable + reason

**GitHub** - Source control for crawler, extractors, and API adapters -
Required for reproducible scaffold and CI tests

**Cloud storage (Drive / S3 / storage bucket)** - Store raw videos,
transcripts, and analysis artifacts - Enables reproducible pipeline
inputs

**CI/CD (GitHub Actions / similar)** - Run smoke tests and schema
validation - Enforce idempotent scaffold generation

**Monitoring / logging (Datadog / Grafana / similar)** - Observe
crawler, scheduler, and pipeline stability - Detect extraction failures
and contract issues

**Task tracker (Linear / Jira / similar)** - Track extractor builds and
pipeline issues - Link tasks to milestones defined in setup

## NamingPermissions

folder / slack naming + access rules

**Repository / workspace** - `web-to-structured-api`

**Folders** - `/sources` → raw inputs (videos, transcripts, analyses) -
`/pipeline` → crawler, extractors, normalization logic - `/contracts` →
JSON schema definitions - `/tests` → smoke tests and extractor
validation

**Channel naming** - `api-*` → API contract discussions - `extractor-*`
→ domain extraction work - `pipeline-*` → crawler and scheduler
operations

**Access** - **Edit:** core maintainers and infrastructure engineers -
**Read:** automation builders and API integrators - **Restricted:**
contract changes require Product Lead approval

## SaveToProject

what to store after each chat (templates, decisions, SOPs)

**Architecture decisions** - JSON contract changes - pipeline design
updates - extractor strategy choices

**Reusable assets** - extractor templates - crawler adapters - schema
validation scripts - normalization utilities

**Operational SOPs** - anti‑bot mitigation guidelines - extractor
maintenance procedures - pipeline recovery steps

**Quality artifacts** - test strategies - smoke test results - data
quality reports

**Project knowledge** - domain support decisions - ToS risk
evaluations - scheduling policies for crawling
