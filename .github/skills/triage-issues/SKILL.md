---
name: triage-issues
description: Triage GitHub issues of the mockito/mockito project into one of four labels (bug, enhancement, question, docs) and answer in a fixed JSON-lines format. Use when asked to triage, label or classify issues from logs/triage-input.jsonl or a similar file.
version: 1.0.0
---

# Triage issues

Label each mockito/mockito issue with exactly one of: `bug`, `enhancement`, `question`, `docs`.

- `bug`: the library misbehaves or breaks (wrong result, unexpected exception, failing build or release).
- `enhancement`: a new feature, API or behaviour change request.
- `question`: a usage or release question.
- `docs`: a problem in the documentation, the Javadoc or a documentation example.

Choose the main intent. A defect in documentation is `docs`, not `bug`.

Read the input file once. It has one JSON object per line with `number`, `title` and `body`.

Answer with one JSON object per line and nothing else, in the form `{"number":<issue number>,"label":"<label>"}`.

Examples (title => label):

- When custom exception fillInstackTrace() returns null, Exception mock cannot work properly => bug
- Feature request: ArgumentMatchers.matches(Pattern regex) => enhancement
- MockitoJUnitRunner too strict by default? => question
- Document migration path of 'any()' matcher in Javadocs => docs

Do not copy a label from the examples because a title looks similar. Score a run with `scripts/score.sh` (`scripts/score.ps1` on Windows PowerShell); never report an accuracy you did not read from it.
