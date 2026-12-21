# sdlc

The development rules shared by all our projects, kept in one place.

[AGENTS.md](AGENTS.md) holds the rules. Most coding agents, including Codex, Cursor and Copilot's coding
agent, read a file with that name. Claude Code reads it through the one-line [CLAUDE.md](CLAUDE.md).

## Use it in a project

```sh
bin/sync-agents.sh ../notedude2            # copy the shared rules into the project
bin/sync-agents.sh --check ../notedude2    # only report whether the copy is out of date
```

The rules go into the project's `AGENTS.md` between two marker lines. Everything outside the markers
belongs to the project: its commands, stack and exceptions. The script also makes sure `CLAUDE.md`
imports `AGENTS.md`. Commit the result in the project.

The rules are copied, not linked, because a cloud session or a CI job checks out one repository only.

## Change a rule

Open a pull request here. After it merges, run the sync for each project.

Test the script with `bash test/sync-agents.test.sh`.
