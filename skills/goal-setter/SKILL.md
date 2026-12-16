---
name: goal-setter
description: Breaks a task into quantified subtasks, gives each one a validation gate, writes a prompt for Claude Code's /goal command from them, and copies it to the clipboard ready to paste. Use when the user invokes goal-setter or asks to turn a task into a goal or a /goal prompt. Do not use for ordinary coding requests that don't mention goals.
argument-hint: "<task>"
allowed-tools: Bash(${CLAUDE_SKILL_DIR}/scripts/goal.sh *)
---

# Goal setter

Task: $ARGUMENTS

Turn the task into a `/goal` that can only finish when the work is really done, then hand it to the user to paste. Don't start the work yourself. If no task was given, ask for one and stop.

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

With the project root as the working directory, run `${CLAUDE_SKILL_DIR}/scripts/goal.sh new <slug>`. (`${CLAUDE_SKILL_DIR}` is this skill's folder; if it wasn't filled in, use the folder that holds this file.) It creates `.goals/<slug>/`, which git ignores, and prints the path. Write two files there.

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
When finished, list the follow-ups for a person from the plan.
Or stop after <N> turns and list each gate as met or unmet with its last output.
```

Set N to about three turns per subtask. Include pushing, publishing, deploying, deleting data or messaging people only if the user asked for it in the task; otherwise add a constraint against it.

Before going on, read `goal.txt` as the judging model would: with only the conversation to go on, could it answer yes or no for every gate? Rewrite any gate where it couldn't.

## 4. Hand over the goal

`/goal` is a command that only the user can type. The Skill tool refuses it, so don't try that, and don't start a separate `claude` process to get around it.

Show the user the subtask table and any assumptions. Then always run this, as a command of its own, without asking first:

```bash
${CLAUDE_SKILL_DIR}/scripts/goal.sh copy .goals/<slug>/goal.txt
```

It checks the prompt, prints it and copies it to the clipboard. If it reports a problem, fix `goal.txt` and run it again.

End your reply with:

- the full prompt in a code block, in case the clipboard is overwritten or unavailable
- one line telling the user to paste it here and press Enter, or, if the copy failed, to copy it from the block first
- if this session isn't in auto mode, a note that a goal doesn't change the permission mode, so switching to auto mode first lets it run without stopping for approvals

Then stop. The goal starts when the user pastes it, and its final run of every gate is the proof that the work is done.

## Example

Task: "make the CSV importer handle bad rows"

| | Outcome | Baseline → target | Gate |
|---|---|---|---|
| S1 | Bad rows are skipped and the good rows are imported | 0 → 3 passing tests | `pytest tests/test_import.py -k bad_rows -q` → exit 0, `3 passed` |
| S2 | The command reports how many rows it skipped | no → yes | `python -m importer tests/data/mixed.csv` → exit 0, last line `imported 8, skipped 2` |
| S3 | No regressions | 41 → at least 44 passing, 0 failing | `pytest -q` → exit 0, at least `44 passed` |

Weak gates for the same task: "error handling is robust" (no measure), "`grep -c try importer.py` prints 1 or more" (proves nothing about behaviour), "tests pass" (which tests, how many?).
