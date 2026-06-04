---
name: validate-docs
description: Validate documentation claims against source files. Dispatches
  parallel subagents to fact-check every assertion, code snippet, count, file
  path, and cross-reference. Reports VERIFIED/WRONG/UNVERIFIABLE per claim,
  then fixes errors after user approval. Use this skill whenever someone asks
  to validate docs, fact-check analysis, verify claims against code, check if
  documentation is accurate, audit a writeup, confirm numbers are right, prove
  assertions, verify an analysis document matches the codebase, or asks
  "does this doc match the code." Also use when the user says "assume it's all
  wrong", "are these numbers right", or any variant of wanting documentation
  checked against actual source files. If the user wrote or received analysis
  and wants confidence it's correct, this is the skill.
---

# Validate Documentation Against Source

Fact-check documentation files by verifying every claim against the actual
codebase. Assumes everything is wrong until proven otherwise.

## When to Use

- After writing or rewriting analysis documents
- After fixing errors from a previous validation round
- Before sharing analysis with stakeholders
- When documentation references specific files, counts, configs, or behaviors

## Inputs

| Input | Required | Description |
|-------|----------|-------------|
| `docs_dir` | Yes | Directory containing docs to validate (e.g., `supply-chain-analysis/`) |
| `source_dir` | No | Root of source repos (default: auto-discovered, see below) |
| `scope` | No | `all` (default), `changed` (git diff only), or specific filenames |

### Discovering `source_dir`

When `source_dir` is not provided, resolve it in order:

1. Check if docs reference specific repo paths — use the common ancestor
2. Check for sibling directories of `docs_dir` that look like source repos (contain `.git/`)
3. Check parent directory of `docs_dir` for source repos
4. Ask the user — do not guess or use a hardcoded default

## Workflow

### Phase 1: Inventory

1. List all documentation files in `docs_dir` (`.md`, `.adoc`, `.rst`, `.txt`)
2. For each file, count lines and note last-modified time
3. Group files into validation batches (2 files per agent max)
4. If more than 10 files: batch into 5 agents with even distribution,
   note in the report that larger batches reduce check depth

### Phase 2: Dispatch Validators

Dispatch one subagent per batch. Each agent receives this prompt template:

```
You are a fact-checker. Read [FILE] and verify EVERY factual claim against
actual source files under [SOURCE_DIR]. Assume everything is wrong until
proven otherwise.

Check these categories:

1. FILE PATHS: Every path mentioned — does it exist?
2. CODE SNIPPETS: Every code block — compare against actual file content.
   Are snippets accurate or fabricated/modified? Are omissions marked
   with `# ...`?
3. COUNTS: Line counts, package counts, rule counts, repo counts —
   use `wc -l`, `grep -c`, `find | wc -l`, or other shell commands.
   Never count manually or estimate — always use a command
4. CONFIGURATION CLAIMS: Read the actual config files (renovate.json,
   .tekton/*.yaml, Makefile, etc.) and verify every claim about their
   contents
5. CROSS-REFERENCES: Links to other docs — do the target files exist?
   Do descriptions match the target file's actual content?
6. FILE EXTENSIONS: `.yaml` vs `.yml` vs `.json` — verify actual
   extensions on disk
7. BEHAVIORAL CLAIMS: "X does Y" or "X does NOT do Y" — verify from
   source code, config, or task definitions
8. OWNERSHIP/ATTRIBUTION: "managed by X team" or "Company platform
   component" — verify from CODEOWNERS, repo ownership, or handbook docs
9. NOTABLE OBSERVATIONS / FINDINGS: Each finding — is the underlying
   claim true?
10. DIAGRAMS: Mermaid or other diagrams — do the nodes, arrows, and
    labels match the actual relationships?

For each claim, report:
- VERIFIED: [claim] — [evidence, including the command you ran or file you read]
- WRONG: [claim] — [actual value/state, with evidence]
- UNVERIFIABLE: [claim] — [why we can't check from available repos]

Evidence means showing your work. "VERIFIED" without a command output
or file excerpt is not verified — it's a guess. If you can't produce
evidence, mark UNVERIFIABLE, not VERIFIED.

Count your findings at the end:
- Total claims checked
- VERIFIED count
- WRONG count
- UNVERIFIABLE count
```

**Batch sizing**: 2 files per agent is ideal for thorough checking. When
file count exceeds 10, distribute evenly across 5 agents. Agent count
should not exceed 5 — diminishing returns on parallelism. Note reduced
depth in the report when batches exceed 2 files.

### Phase 3: Compile and Present Results

After all agents return:

1. Collect all WRONG findings across all files
2. Deduplicate (same error referenced in multiple files)
3. Categorize by severity:
   - **High**: Wrong numbers, wrong claims about behavior, fabricated
     snippets, incorrect file paths
   - **Medium**: Missing `# ...` truncation markers, incomplete lists
     presented as exhaustive, imprecise language
   - **Low**: Acceptable approximations, editorial choices, stale but
     harmless references
4. Present findings as a numbered list with file:line references
5. **Stop and present to user before fixing.** Show the full findings
   list and ask whether to fix all, fix selected items, or skip fixes.
   Do not auto-fix without approval.

### Phase 4: Fix

Only after user approves fixes from Phase 3.

Dispatch fix agents (one per file or pair of files) with explicit
instructions for each WRONG finding. Each fix agent receives:

```
Fix validated errors in [FILE]. Read the file, make these specific
corrections, and write the corrected version:

1. [error description] — [what to change]
2. [error description] — [what to change]
...

Do NOT change anything else. Preserve structure and length.
```

**Do not combine fix agents with validator agents.** Validators must
finish before fixers start — otherwise fixers work from stale data.

### Phase 5: Re-validate

After Phase 4 produces fixes, run Phase 2-3 again on the fixed files only.
Focus validators on the fixed areas. One round of re-validation is
usually sufficient — diminishing returns after that. If re-validation
finds new errors, present them to the user (same approval gate as Phase 3).

## Error Classification

| Category | Example | Severity |
|----------|---------|----------|
| Wrong count | "30 packages" when actual is 33 | High |
| Wrong behavior claim | "auto-merges X" when auto-merge is disabled | High |
| Fabricated snippet | Code block doesn't match source file | High |
| Wrong file extension | `.yaml` when actual is `.yml` | High |
| Dead reference | Link to deleted rule or nonexistent file | High |
| Missing truncation marker | Snippet omits content without `# ...` | Medium |
| Incomplete list as exhaustive | "Available files:" showing 10 of 25 | Medium |
| Stale count in prose | "17 repos" after adding 3 more | Medium |
| Imprecise language | "deploy time" when it's "package time" | Medium |
| Acceptable approximation | "~150 tarballs" when actual is 163 | Low |
| Editorial choice | Showing subset of config with clear context | Low |

## Validator Quality Standards

Good validators:
- Run `wc -l` on every file whose line count is claimed
- Read actual file content for every code snippet comparison
- `grep` for every claimed tool/flag/param in the actual config
- Check both presence AND absence claims ("X does NOT do Y")
- Verify cross-file consistency (same fact stated differently in 2 files)
- Show the command or file excerpt that proves each VERIFIED claim

Bad validators:
- Trust file names as evidence of content
- Skip "obvious" claims
- Report VERIFIED without showing evidence
- Conflate "I didn't find a contradiction" with "verified"
- Count things by reading and estimating instead of using shell commands

## Output Format

Final report after all phases:

```markdown
## Validation Report — [docs_dir]

**Files validated**: N
**Total claims checked**: N
**VERIFIED**: N
**WRONG**: N (M fixed)
**UNVERIFIABLE**: N

### Errors Found and Fixed

| # | File | Line | Error | Fix Applied |
|---|------|------|-------|-------------|
| 1 | foo.md | 42 | Count "30" → actual 33 | Changed to 33 |

### Remaining UNVERIFIABLE Claims

| # | File | Claim | Why |
|---|------|-------|-----|
| 1 | foo.md | "Clair detects Python packages" | Depends on clair-in-ci image config |

### Validation Not Attempted

- [list any files or sections skipped and why]
```
