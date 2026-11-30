import uuid
from pydantic import BaseModel, ConfigDict, Field


class AuditoriumBriefDTO(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: uuid.UUID
    cinema_id: uuid.UUID
    name: str
    total_rows: int
    total_cols: int
    total_seats: int = 0
    vip_rows: list[str] = Field(default_factory=list)


class CinemaWithAuditoriumsDTO(BaseModel):
    id: uuid.UUID
    name: str
    address: str
    city: str
    state: str
    auditoriums: list[AuditoriumBriefDTO]
