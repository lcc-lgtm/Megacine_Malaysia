from sqlalchemy import func, select
from sqlalchemy.ext.asyncio import AsyncSession
from app.models.entities import Auditorium, Cinema, Seat


class CinemaRepository:
    def __init__(self, db: AsyncSession) -> None:
        self.db = db

    async def list_active_cinemas(self) -> list[Cinema]:
        stmt = select(Cinema).where(Cinema.is_active.is_(True)).order_by(Cinema.name.asc())
        return list((await self.db.execute(stmt)).scalars().all())

    async def list_all_auditoriums(self) -> list[Auditorium]:
        stmt = select(Auditorium).order_by(Auditorium.name.asc())
        return list((await self.db.execute(stmt)).scalars().all())

    async def get_auditorium_seat_stats(self) -> tuple[dict, dict]:
        count_stmt = select(Seat.auditorium_id, func.count(Seat.id)).group_by(Seat.auditorium_id)
        counts = {row[0]: int(row[1]) for row in (await self.db.execute(count_stmt)).all()}

        vip_stmt = (
            select(Seat.auditorium_id, Seat.row_label)
            .where(Seat.seat_zone == "VIP")
            .distinct()
            .order_by(Seat.row_label.asc())
        )
        vip_rows: dict = {}
        for aud_id, row_label in (await self.db.execute(vip_stmt)).all():
            vip_rows.setdefault(aud_id, []).append(row_label)
        return counts, vip_rows
