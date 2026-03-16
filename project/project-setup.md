# Project Setup

## ProjectName

Web To Structured API (`web-to-structured-api`)

## Icon+Color

Icon: 🕸️ → API\
Color: Teal / Data Blue

## Memory

**Project-only memory**

Justification: The project requires stable contracts, reproducible
scaffolds, and consistent architectural decisions. Limiting memory to
the project prevents unrelated chats from influencing technical
assumptions or pipeline design.

## ProjectInstructions

Use `project-spec.yaml` as the single source of truth. Focus on
transforming websites into structured API endpoints. Maintain a stable
JSON output contract. Ensure the pipeline remains reproducible and
idempotent. Respect scope boundaries defined in the specification.
Prioritize reliability of extracted and normalized data. Assume
domain‑specific extractors will be required. Design solutions that
tolerate HTML structure changes. Flag anti‑bot or ToS risks early. Do
not build consumer apps; only infrastructure. All outputs must support
API consumption. Keep implementations modular and testable.

## InitialMilestones

1.  **Source & Scope Validation**
    -   Confirm supported domains and initial targets
    -   Validate transcript → analysis pipeline inputs
2.  **Core Architecture Definition**
    -   Define JSON output contracts
    -   Implement main crawler/extractor adapter
    -   Establish normalization pipeline
3.  **Operationalization**
    -   Add scheduler for crawling
    -   Implement tests and smoke tests
    -   Ensure reproducible scaffold generation

## InvitePlan

**Edit access** - Core maintainers - Backend/data infrastructure
developers

**Chat access** - Automation builders - SaaS experimenters - API
integration developers
