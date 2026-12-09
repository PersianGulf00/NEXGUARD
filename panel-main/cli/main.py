#!/usr/bin/env python3
"""NEXGUARD CLI"""

import typer

from cli import console
from cli.admin import ensure_owner, generate_temp_key

app = typer.Typer(
    name="NEXGUARD",
    help="NEXGUARD CLI",
    add_completion=False,
    rich_markup_mode="rich",
)


@app.command("create-owner")
def cmd_create_owner(
    username: str = typer.Option("admin", "--username", "-u", help="Owner username."),
    password: str = typer.Option(..., "--password", "-p", help="Owner password (min 8 characters)."),
    reset_password: bool = typer.Option(
        False,
        "--reset-password",
        help="If an owner already exists, reset its password instead of leaving it untouched.",
    ),
) -> None:
    """Create the owner account directly in the database (no setup key needed)."""
    raise typer.Exit(code=ensure_owner(username, password, reset_password))


@app.command("generate-temp-key")
def cmd_generate_temp_key():
    """Generate a one-time temp key for owner setup (create/reset/delete)."""
    generate_temp_key()


@app.command()
def version():
    """Show NEXGUARD version."""
    from app import __version__

    console.print(f"[bold blue]NEXGUARD[/bold blue] version [bold green]{__version__}[/bold green]")


if __name__ == "__main__":
    app()
