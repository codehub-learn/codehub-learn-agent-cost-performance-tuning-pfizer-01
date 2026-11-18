# Triage rules

Label each mockito/mockito issue with exactly one of: bug (library misbehaves or breaks), enhancement (new feature or change request), question (usage or release question), docs (documentation, Javadoc or doc example problem).
Choose the main intent. A defect in documentation is docs, not bug. Output one JSON object per line and nothing else: {"number":<issue number>,"label":"<label>"}.

Examples (title => label):
- When custom exception fillInstackTrace() returns null, Exception mock cannot work properly => bug
- Feature request: ArgumentMatchers.matches(Pattern regex) => enhancement
- MockitoJUnitRunner too strict by default? => question
- Document migration path of 'any()' matcher in Javadocs => docs
