---
name: goal-setter
description: Breaks a task into quantified subtasks, gives each one a validation gate, writes a prompt for Claude Code's /goal command from them, and starts the goal. Use when the user invokes goal-setter or asks to turn a task into a goal or a /goal prompt. Do not use for ordinary coding requests that don't mention goals, because it starts an autonomous run.
argument-hint: "[--here] <task>"
---

# Goal setter

Task: $ARGUMENTS

Turn the task into a `/goal` that can only finish when the work is really done, then start it. If no task was given, ask for one and stop.

## How `/goal` judges completion

After each turn, a small model reads the condition and the conversation, then decides whether the condition is met. Three things follow:

- It can't run commands or open files. A gate counts only if its command and output appear in the conversation.
- The condition is also the instruction Claude works from, so it has to say what to do as well as how to check it.
- The condition can be at most 4,000 characters. Put gates in the condition and background in the plan file.

## 1. Look before planning

Read enough of the project to find the real test, build and lint commands, the files involved, and any rules in CLAUDE.md or AGENTS.md. Measure the current state: how many tests fail, what the coverage is, how long the request takes. Targets need a starting number.

Ask the user only if two readings of the task would lead to different gates and the project doesn't settle it. Otherwise choose the sensible reading and record it in the plan as an assumption.

## 2. Split the task into subtasks

Aim for 2 to 7, in dependency order. Each subtask has:

- **Outcome**: one result, stated as a fact that will be true, not an activity. "`/users` returns at most 50 rows per page", not "work on pagination".
- **Measure**: a number or a yes/no fact, as baseline → target. "Failing tests: 4 → 0."
- **Gate**: one command and the exact result that counts as a pass.

A good gate:

- exits by itself, gives the same answer every time, and prints little. Pipe long output through a filter, but keep the exit code of the real command.
- fails now and passes only when the outcome is true. If it passes already, it is a regression guard: label it so.
- can't be passed by an empty result. "0 failures" also needs "at least 12 tests ran".
- tests behaviour. Searching the source for a string shows that text exists, not that it works.

When quality can't be measured by a command, use a checklist of yes/no facts that Claude must answer with quoted evidence. If a subtask needs a person's judgement, leave it out of the goal and list it for the user as a follow-up.

Add a final gate that runs the project's full existing checks, so that one subtask can't break another.

Run every gate once now. Fix any that error for the wrong reason, such as a missing tool or a wrong path, and record the baseline. If a gate would change data or reach an outside service, don't run it; note that its baseline is unknown.

## 3. Write the plan and the prompt

Run `scripts/goal.sh new <slug>` from this skill's folder, with the project root as the working directory. It creates `.goals/<slug>/`, which git ignores, and prints the path. Write two files there.

`plan.md`: the task in the user's words, assumptions, relevant files and commands, the subtask table (outcome, baseline → target, gate), and follow-ups for a person.

`goal.txt`: the prompt, in this shape:

```text
/goal <End state in one sentence>. This is met only when every gate below passes in one final run made after the last edit, with each command, its output and its exit code shown in the conversation.

Read .goals/<slug>/plan.md first for context.

Gates, in order:
- S1 <outcome>: `<command>` → <exact passing result> (now: <baseline>)
- S2 <outcome>: `<command>` → <exact passing result> (now: <baseline>)
- S3 no regressions: `<full check command>` → <exact passing result>

Constraints:
- Do not change a gate, or skip, delete or loosen a test or check, to make it pass.
- <What must not change: files, public API, dependencies>

Work on one subtask at a time and show its gate's output before starting the next. If a gate can't be met, say which one and why.
Or stop after <N> turns and list each gate as met or unmet with its last output.
```

Set N to about three turns per subtask. Include pushing, publishing, deploying, deleting data or messaging people only if the user asked for it in the task; otherwise add a constraint against it.

Before going on, read `goal.txt` as the judging model would: with only the conversation to go on, could it answer yes or no for every gate? Rewrite any gate where it couldn't.

## 4. Start the goal

Show the user the subtask table and the full prompt. Then start it without asking for another confirmation, because invoking this skill was the request.

`/goal` is a command for the user to type. The Skill tool refuses it, so don't try that. Choose the first case that applies:

1. **The user passed `--here` or asked for only the prompt, or this isn't Claude Code**: run `scripts/goal.sh copy .goals/<slug>/goal.txt`. It puts the prompt on the clipboard where it can. Tell the user to paste it and press Enter to run the goal in this session.
2. **This session is in auto mode, or the user asked for a background run**: run this as a background command:

   ```bash
   scripts/goal.sh run .goals/<slug>/goal.txt --permission-mode auto
   ```

   It runs `/goal` in a new headless Claude Code session in the same folder. Options after the file go to `claude`, such as `--model` or `--max-budget-usd`.
   Add a budget only if the user gave one, and don't set a timeout on the background command: either could kill the run partway through. The turn limit in the prompt is what bounds it.
3. **Anything else**: do the same as case 1. A headless run can't answer permission prompts, so it would stall. Mention that switching to auto mode lets the skill start the goal itself.

Never use `bypassPermissions` unless the user names it.

After a background start, tell the user that the goal is running in a separate session, and give them the `claude --resume <id>` command that the script printed, to use once the run ends. Don't edit the project while it runs.

## 5. Check the result

When a background run ends, run every gate yourself. The run's own summary isn't proof, and it can end at the turn limit with gates unmet. Report each gate as met or unmet with its real output, what changed, and the follow-ups for a person. If gates are unmet, say what blocked them and offer a narrower goal; don't start another one unasked.

## Example

Task: "make the CSV importer handle bad rows"

| | Outcome | Baseline → target | Gate |
|---|---|---|---|
| S1 | Bad rows are skipped and the good rows are imported | 0 → 3 passing tests | `pytest tests/test_import.py -k bad_rows -q` → exit 0, `3 passed` |
| S2 | The command reports how many rows it skipped | no → yes | `python -m importer tests/data/mixed.csv` → exit 0, last line `imported 8, skipped 2` |
| S3 | No regressions | 41 → at least 44 passing, 0 failing | `pytest -q` → exit 0, at least `44 passed` |

Weak gates for the same task: "error handling is robust" (no measure), "`grep -c try importer.py` prints 1 or more" (proves nothing about behaviour), "tests pass" (which tests, how many?).
