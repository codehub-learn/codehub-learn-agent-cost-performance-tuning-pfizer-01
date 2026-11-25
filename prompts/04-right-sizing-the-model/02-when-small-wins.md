# When a smaller or cheaper model wins

Goal: find out why the larger models did not beat the small one, by looking at the issues every model gets wrong.

A small model wins on short, well-constrained work: classification, extraction, fixed output formats. It cannot win where the ground truth is arbitrary, and neither can a large one.

## Steps (no agent run needed)

List the issues the models disagree with the maintainers on. The truth is in `eval/issues.jsonl`:

```bash
jq -r 'select(.number==1243 or .number==3503 or .number==3528) | "\(.number)\t\(.label)\t\(.title)"' eval/issues.jsonl
```

```powershell
jq -r 'select(.number==1243 or .number==3503 or .number==3528) | "\(.number)\t\(.label)\t\(.title)"' eval/issues.jsonl
```

## Prompt for the agent

```
Read the titles and bodies of issues 1243, 3503 and 3528 in eval/issues.jsonl. The maintainers' labels are in the label field. For each, say which label you would choose from the text alone and whether the maintainers' label looks right to you. Do not run any other tool.
```

Run it once with a small model and once with a large one: the same prompt with `--model` set to each model (not verified by the build; the per-agent model setting was not verified).

## Expected answer

The ground truth, read from the data:

| Issue | Maintainers' label | Title |
|---|---|---|
| 1243 | bug | Provide Java 10 compatibility |
| 3503 | question | Mark parameters of `Mockito.when` @Nullable |
| 3528 | question | Mockito 5.14 + Java 21 + Maven surefire agent config : Cannot mock final class |

Every model scored 8 or 9 of 10 and missed the same issues. #3503 reads like an enhancement and #1243 like an enhancement or a question, but the maintainers called them `question` and `bug`; #3528 is a failure report with a stack trace labelled `question`. Both agents will probably say the maintainers' label looks wrong or arbitrary. That is the lesson: a bigger model cannot guess a maintainer's habit, so it costs about 7 times (Sonnet) to 26 times (Opus) more per warm run and scores the same.

## Check yourself

- The labels come from the maintainers, so quality has a ceiling of about 9 of 10 on this subset whatever the model.
- Use a small model first for this kind of task, and spend on a large one only where an error costs more than the price gap.
