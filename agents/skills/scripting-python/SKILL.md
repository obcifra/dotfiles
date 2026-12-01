---
name: scripting-python
description: Write self-contained Python CLI scripts.
---

# Python Script Skill

## Purpose
Write self-contained Python CLI scripts.
These scripts run directly with `uv run`, 
declare their dependencies inline (PEP 723), 
and use Click for a GNU/Linux-style interface.

## Workflow
1. First, ask clarifying questions to fully specify the desired features
2. Next, confirm the full CLI signature `-h|--help` with the user and iterate
3. Once confirmed, proceed with script implementation
4. Lastly, verify all completion criteria are satisfied

## Script Template
```python
#!/usr/bin/env -S uv run --script
# /// script
# requires-python = ">=3.11"
# dependencies = [
#     "click>=8.1",
# ]
# ///
"""One-line summary of what the script does."""

import click

@click.command(context_settings={"help_option_names": ["-h", "--help"]})
@click.version_option("1.0.0", "-v", "--version")
@click.option("-n", "--name", required=True, help="Who to greet.")
@click.option("-q", "--quiet", is_flag=True, help="Suppress non-error output.")
def main(name: str, quiet: bool) -> None:
    """Greet NAME."""
    if not quiet:
        click.echo(f"Hello, {name}!")

if __name__ == "__main__":
    main()
```

## Best Practices

### Packaging and Execution
- Declare dependencies in the `# /// script` block (PEP 723)
- Never rely on a pre-existing venv
- Pin a lower bound with `>=` and set `requires-python` explicitly
- Use the shebang `#!/usr/bin/env -S uv run --script` so the file runs directly
- Keep the standard library as the first choice
- Add third-party deps only when they earn their place
- Run with `uv run --script script.py` to test; 
- Use `uv lock --script` to pin versions if reproducibility matters

### CLI Design (Click)
- Use `@click.command` with `context_settings={"help_option_names": ["-h", "--help"]}`
- Add `@click.version_option` for `-v|--version`
- Provide both short and long flags (`-o`, `--output`); follow GNU conventions for flag names
- Use `required=True` for mandatory options rather than checking manually
- Validate input using `click.Path(exists=True, dir_okay=False)`, 
  `click.Choice([...])`, and `click.IntRange(...)`
- Use `type=click.File("w")` or `click.Path` for file args
- Treat `-` as stdin/stdout by convention
- Use `envvar="APP_FOO"` for options that may come from the environment
- Use `is_flag=True` for booleans; avoid paired `--yes/--no` unless needed
- Prefer `nargs=-1` with `type=click.Path(...)` for variadic positional args
- Accept `--` to end option parsing (Click does this by default)
- Keep `--help` text concise; put usage details in the docstring

### Code Structure
- Put logic in plain functions with type hints
- Keep `main()` thin and only wire arguments
- Guard the entry point with `if __name__ == "__main__":`
- Use `snake_case` for functions and variables, `UPPER_CASE` for constants
- Use `pathlib.Path` instead of string path manipulation
- Use `subprocess.run([...], check=True, capture_output=True, text=True)`
- Never use `shell=True` with untrusted input
- Check for required external commands with `shutil.which()` and fail with a clear message

### Output and Errors
- Use `click.echo()` for output (handles encoding and newlines); use `err=True` for diagnostics
- Raise `click.ClickException("message")` for user-facing errors (exit code 1, message to stderr)
- Raise `click.BadParameter` for invalid option values
- Use `click.Abort` or `ctx.exit(code)` for other exit codes
- Avoid bare `sys.exit()` in helpers
- Never print tracebacks for expected failures; reserve them for bugs
- Support machine output with `--json` when the output is structured
- Keep human output on stdout and logs on stderr
- Respect `NO_COLOR`; use `click.style()` only when `sys.stdout.isatty()`

### Exit Codes
- `0` success, `1` general failure, `2` usage error (Click default)
- Document any other codes in the help text

## Completion Criteria
- `-h|--help` and `-v|--version` match the user specification
- Has a valid `# /// script` block and `uv`-compatible shebang
- Runs successfully via `uv run --script <file>` with the documented arguments
- Marked executable with `chmod +x`
- Passes `ruff check` and `ruff format --check` (or `uvx ruff check`) clean
- Passes `mypy --strict` or `uvx mypy` for typed functions, when practical
