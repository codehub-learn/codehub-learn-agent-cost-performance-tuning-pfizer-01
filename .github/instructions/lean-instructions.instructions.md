---
applyTo: "logs/triage-input*.jsonl,eval/**"
---
<!-- Generated for GitHub Copilot CLI. Do not edit by hand. -->

# Triage rules

Label each mockito/mockito issue with exactly one of: bug (library misbehaves or breaks), enhancement (new feature or change request), question (usage or release question), docs (documentation, Javadoc or doc example problem).
Choose the main intent. A defect in documentation is docs, not bug. Output one JSON object per line and nothing else: {"number":<issue number>,"label":"<label>"}.

Keep instructions this short. In the author's measurement a 9 KB version with 12 worked examples added 6.4K input tokens over the two calls of a run and no accuracy.
