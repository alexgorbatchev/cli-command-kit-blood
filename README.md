# Blood CLI Command Kit

Add shared help, shell completion, agent output, and skill installation to a native Blood command tree. Applications still define their commands with `std.cli` and use their existing Blood decoders for application arguments.

## Add the package

Use Blood 0.0.30 and the full commit SHA of the revision to deploy. Add this dependency to your `package.blood` and run `blood pkg lock`.

```blood
Dep {
    name: "cli_command_kit",
    source: .Git {
        url: "https://github.com/alexgorbatchev/cli-command-kit-blood.git",
        rev: "FULL_COMMIT_SHA",
    },
    caps: [.Env, .Fs, .Process, .Stdio],
}
```

Pass your completed `cli.Spec` to `cli_command_kit.setup`. Use `parse_env` for process arguments and native environment fallbacks, `parse` for an explicit argument vector, or `dispatch` for existing `cli.Matches`. Handle `Action.Domain` with your own decoder, write `Action.Print` with `write`, and pass `Action.InstallSkill` to `install_response` if your application supports installation. The [demo](examples/demo/main.blood) shows all three actions with a derived nested command. Applications can also render help directly and provide command explanations and examples through `HelpOptions.catalog`.

| Invocation | Behavior |
| --- | --- |
| `notes --help`, `notes help doc list` | Show native command help with a visible command tree. Human help shows descendant usage, supported completion shells, and how to open help for a subcommand. `AGENT=1` uses a width-independent text format. |
| `notes completion bash` | Generate a native Bash, Zsh, or Fish completion script. |
| `notes skill` | Print the same installation instructions in both modes. |
| `notes skill install ~/skills` | Copy the configured repository's `skills/notes` directory to a fresh `~/skills/notes` directory without overwriting an existing skill. |

Help and completion routes are enabled by default. Set `Options.skill` to a `SkillSource` to add the skill routes. The repository is specified as `owner/repo`, the branch is explicit, and the source directory is `skills`. Installation needs Git on `PATH`. Agent mode recognizes `1`, `true`, and `yes`, ignoring case and enclosing whitespace. Human help uses a width supplied by the caller, or by `terminal_width()` using `COLUMNS` with a default of 100 columns. `write` returns 0 for success, 1 for operational errors, and 2 for argument errors. It writes diagnostics to stderr and propagates stream write failures.

## Render help for an existing command tree

Use `render_spec(spec, cmd, level, mode, options)` when you only need help for a native `cli.Spec`. It preserves the command tree you defined. Use `render_help(app, cmd, level, mode, options)` for an app already configured with `setup`.

Use `mode_from_env()` for agent mode and `terminal_options(columns, options)` to honor a positive `COLUMNS` override while preserving the help catalog. Pass the width measured by your application, or zero for unwrapped help when the width is unknown. An application that measures stdout with Blood's TTY service declares its own TTY capability.

## Match a Rust command kit CLI

`setup` renders Blood's native help layout and `std.cli` diagnostics. A port of a CLI built on [cli-command-kit-rust](https://github.com/alexgorbatchev/cli-command-kit-rust) declares a `Tree` instead. `parse_tree` accepts the arguments, and `tree_help` and the `Reject` text reproduce the Rust kit's human and agent help and clap's usage diagnostics. A process exits 1 after a rejection, as the Rust CLIs do.

```blood
let tree = cli_command_kit.Tree { commands: [
    cli_command_kit.TreeCommand { name: "notes", about: "Manage notes", params: [
        cli_command_kit.TreeParam { id: "help", short: "h", long: "help", help: "Print help" },
    ] },
    cli_command_kit.TreeCommand { name: "show", about: "Show one note", params: [
        cli_command_kit.TreeParam { id: "file", value_name: "file", kind: "path", required: true, help: "Note to show" },
        cli_command_kit.TreeParam { id: "help", short: "h", long: "help", help: "Print help" },
    ] },
] }
```

Command 0 is the root and `parent` defaults to it. List every parameter a command accepts, including global ones, in the order help shows them. `tree_help` takes the terminal width to wrap to; zero leaves human text unwrapped. The tree covers flags, single-value options, positionals, closed value sets, and subcommands. Counted flags, environment fallbacks, and completion scripts are not part of it.

Arguments can also repeat (`multiple`), require or exclude other arguments (`requiring`, `conflicts`, `required_unless`, `required_when`), validate their value (`check`), and accept values that start with a hyphen (`allow_hyphen`). `Tree.single_use` rejects a repeated argument, as clap does by default. Commands and long options take `aliases`, either can be `hidden` from help, and an `optional_value` option reads its value only from `--name=value`. `Tree.env` lists environment variables on the root page.

## Interactive prompts

`select(prompt, items, initial, check)` draws an arrow-key menu on standard error, the way dialoguer's plain theme does, and returns the chosen index or `.None` for Escape and `q`. `confirm(prompt, fallback, check)` asks a `[Y/n]` question answered by one key. Both need a terminal on standard input and standard error, use `/bin/stty` (POSIX only), keep signals enabled, and run `check` about ten times a second so a caller can cancel.

## Development

Run `just setup` and `just check` with Blood 0.0.30 on `PATH`, or set `BLOOD_BIN` to its executable. The smoke suite builds the demo and tests the skill installer against an isolated local Git fixture.

## Attribution

MIT licensed. The behavior is based on [cli-command-kit-rust](https://github.com/alexgorbatchev/cli-command-kit-rust/tree/775644e5995526d56377c695bb55904b4fafdc0b), which credits [cobra-help-tree](https://github.com/alexgorbatchev/cobra-help-tree/tree/2bc93c950a10681dcc916702f61d3b7b52ad602d). The Go baseline was also reviewed at [d0a694d](https://github.com/alexgorbatchev/cobra-help-tree/tree/d0a694dbce8a2070c35b639af857ba80ef0e835b).
