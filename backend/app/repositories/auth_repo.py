# backend/app/repositories/auth_repo.py
import uuid
from sqlalchemy import func, select
from sqlalchemy.dialects.postgresql import insert
from sqlalchemy.exc import IntegrityError
from sqlalchemy.ext.asyncio import AsyncSession
from app.models.entities import Role, User, UserRole


class AuthRepository:
    def __init__(self, db: AsyncSession) -> None:
        self.db = db

    async def upsert_user(self, user_id: uuid.UUID, email: str, full_name: str | None) -> User:
        safe_name = (full_name or "").strip() or (email.split("@")[0] if "@" in email else "Member")

        # 1. Check by primary key id first
        existing_by_id = (await self.db.execute(select(User).where(User.id == user_id))).scalar_one_or_none()
        if existing_by_id is not None:
            if existing_by_id.email != email:
                existing_by_id.email = email
            if not existing_by_id.full_name:
                existing_by_id.full_name = safe_name
            await self.db.flush()
            return existing_by_id

        # 2. Check by email (case-insensitive) to avoid UniqueViolationError on users_email_key
        existing_by_email = (
            await self.db.execute(select(User).where(func.lower(User.email) == email.lower()))
        ).scalar_one_or_none()
        if existing_by_email is not None:
            if not existing_by_email.full_name:
                existing_by_email.full_name = safe_name
            await self.db.flush()
            return existing_by_email

        # 3. Insert new user with IntegrityError race-condition fallback
        try:
            async with self.db.begin_nested():
                stmt = (
                    insert(User)
                    .values(id=user_id, email=email, full_name=safe_name)
                    .on_conflict_do_update(
                        index_elements=["id"],
                        set_={"email": email},
                    )
                    .returning(User)
                )
                result = await self.db.execute(stmt)
                return result.scalar_one()
        except IntegrityError:
            fallback = (
                await self.db.execute(select(User).where(func.lower(User.email) == email.lower()))
            ).scalar_one_or_none()
            if fallback is not None:
                return fallback
            raise

    async def ensure_default_customer_role(self, user_id: uuid.UUID) -> None:
        role_stmt = select(Role.id).where(Role.code == "CUSTOMER")
        customer_role_id = (await self.db.execute(role_stmt)).scalar_one_or_none()
        if customer_role_id is None:
            for code, name in (
                ("CUSTOMER", "Customer"),
                ("PLATFORM_ADMIN", "Platform Admin"),
                ("CINEMA_ADMIN", "Cinema Admin"),
            ):
                await self.db.execute(
                    insert(Role)
                    .values(code=code, name=name)
                    .on_conflict_do_nothing(index_elements=["code"])
                )
            customer_role_id = (await self.db.execute(role_stmt)).scalar_one_or_none()
            if customer_role_id is None:
                return
        assign_stmt = (
            insert(UserRole)
            .values(user_id=user_id, role_id=customer_role_id, cinema_id=None)
            .on_conflict_do_nothing(constraint="uq_user_roles_scope")
        )
        await self.db.execute(assign_stmt)

    async def get_user_roles(self, user_id: uuid.UUID) -> list[tuple[str, uuid.UUID | None]]:
        stmt = (
            select(Role.code, UserRole.cinema_id)
            .join(Role, Role.id == UserRole.role_id)
            .where(UserRole.user_id == user_id)
        )
        rows = (await self.db.execute(stmt)).all()
        return [(row[0], row[1]) for row in rows]
