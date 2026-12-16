# goal-setter

An agent skill that turns a task into a [`/goal`](https://code.claude.com/docs/en/goal) for Claude Code and starts it.

1. Splits your task into 2 to 7 subtasks, each with a baseline and a target.
2. Gives each subtask a validation gate: one command and the exact result that counts as a pass.
3. Writes a `/goal` prompt that the goal evaluator can judge from the conversation alone.
4. Starts the goal and, for a background run, re-runs every gate when it ends.

## Install

```bash
npx skills add g15ecb/goal-setter
```

For Claude Code only, in every project, without prompts:

```bash
npx skills add g15ecb/goal-setter -g -a claude-code -y
```

## Use

```text
/goal-setter make the CSV importer handle bad rows
```

To try it without installing:

```bash
npx skills use g15ecb/goal-setter@goal-setter --agent claude-code
```

## How the goal starts

Claude Code doesn't let a skill run `/goal` in the current session: it is a command that only you can type. So the skill does one of two things:

| When | What happens |
|---|---|
| Your session is in auto mode | The skill runs `claude -p "/goal …" --permission-mode auto` in the background, in the same folder, then checks the gates itself. You can open that session afterwards with `claude --resume <id>`. |
| Any other mode, or you pass `--here` | The skill copies the prompt to your clipboard. Paste it and press Enter to run the goal in your current session. |

A background run works unattended and uses tokens until the gates pass or it reaches the turn limit in the prompt. To cap the cost, ask for a budget in your task, such as "spend at most $5".

The plan and prompt are saved in `.goals/<name>/` in your project, which git ignores.

## Requirements

- Claude Code with `/goal`, in a folder you have trusted, with hooks enabled
- Bash, for the helper script
- Node.js, for `npx skills`
