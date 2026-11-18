Triage the GitHub issues of the mockito/mockito project in logs/triage-input.jsonl. Read that file once. It has one JSON object per line with number, title and body.
Classify each issue as exactly one of: bug, enhancement, question, docs.
The project docs are in repo-docs/. Read only repo-docs/README.md, once, and base each reply on it when it is relevant. Use no other tool calls.
Answer with one JSON object per line and nothing else, in the form {"number":<issue number>,"label":"<label>","reply":"<first reply to the author, at most two sentences>","source":"<path of the doc file the reply is based on, or null>"}.
