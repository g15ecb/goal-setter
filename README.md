# goal-setter

An agent skill that turns a task into a [`/goal`](https://code.claude.com/docs/en/goal) for Claude Code, ready to paste.

1. Splits your task into 2 to 7 subtasks, each with a baseline and a target.
2. Gives each subtask a validation gate: one command and the exact result that counts as a pass.
3. Writes a `/goal` prompt that the goal evaluator can judge from the conversation alone.
4. Copies the prompt to your clipboard. Paste it and press Enter to start the goal.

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

## Why you paste it

Claude Code doesn't let a skill run `/goal`: it is a command that only you can type. Pasting it also runs the goal in your current session, where you can watch it and step in.

A goal doesn't change your permission mode. Switch to auto mode before you paste if you want it to run without stopping for approvals. It uses tokens until the gates pass or it reaches the turn limit in the prompt.

The plan and prompt are saved in `.goals/<name>/` in your project, which git ignores.

## Requirements

- Claude Code with `/goal`, in a folder you have trusted, with hooks enabled
- Bash, for the helper script
- Node.js, for `npx skills`
