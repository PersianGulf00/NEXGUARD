"""
Admin CLI Module — owner bootstrap and one-time setup keys
"""

import asyncio

from app.db.base import GetDB
from app.db.crud.admin import create_admin, get_owner, update_owner_password
from app.db.crud.temp_key import create_temp_key
from app.models.admin import AdminCreate
from cli import console

MIN_PASSWORD_LENGTH = 8


async def _generate_temp_key():
    async with GetDB() as db:
        key = await create_temp_key(db)
        console.print(f"[bold green]Temp key:[/bold green] {key.key}")
        console.print(f"[yellow]Expires at:[/yellow] {key.expires_at.strftime('%Y-%m-%d %H:%M:%S UTC')}")
        console.print("[dim]This key is valid for 5 minutes and can only be used once.[/dim]")


def generate_temp_key():
    """Generate a one-time temp key for owner setup operations."""
    asyncio.run(_generate_temp_key())


async def _ensure_owner(username: str, password: str, reset_password: bool) -> int:
    if len(password) < MIN_PASSWORD_LENGTH:
        console.print(f"[red]Error:[/red] password must be at least {MIN_PASSWORD_LENGTH} characters.")
        return 2

    async with GetDB() as db:
        owner = await get_owner(db)

        if owner is None:
            created = await create_admin(db, AdminCreate(username=username, password=password, role_id=1))
            console.print(f"[bold green]Owner created:[/bold green] {created.username}")
            return 0

        if not reset_password:
            console.print(f"[yellow]Owner already exists:[/yellow] {owner.username}")
            console.print("[dim]Pass --reset-password to set a new password for it.[/dim]")
            return 0

        updated = await update_owner_password(db, owner, password)
        console.print(f"[bold green]Owner password updated:[/bold green] {updated.username}")
        return 0


def ensure_owner(username: str, password: str, reset_password: bool = False) -> int:
    """Create the owner account, or update its password when it already exists."""
    return asyncio.run(_ensure_owner(username, password, reset_password))
