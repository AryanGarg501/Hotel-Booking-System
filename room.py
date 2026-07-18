from decimal import Decimal
from typing import Optional

from pydantic import BaseModel, Field


class RoomTypeBase(BaseModel):
    hotel_id: int
    type_name: str = Field(..., max_length=100)
    description: Optional[str] = Field(None, max_length=500)
    base_rate: Decimal = Field(..., ge=0)
    max_occupancy: int = Field(..., gt=0)


class RoomTypeCreate(RoomTypeBase):
    pass


class RoomTypeUpdate(BaseModel):
    type_name: str = Field(..., max_length=100)
    description: Optional[str] = Field(None, max_length=500)
    base_rate: Decimal = Field(..., ge=0)
    max_occupancy: int = Field(..., gt=0)
    is_active: Optional[bool] = None


class RoomTypeOut(RoomTypeBase):
    room_type_id: int
    is_active: bool


class RoomBase(BaseModel):
    hotel_id: int
    room_type_id: int
    room_number: str = Field(..., max_length=20)
    floor: Optional[int] = None


class RoomCreate(RoomBase):
    pass


class RoomUpdate(BaseModel):
    room_type_id: int
    room_number: str = Field(..., max_length=20)
    floor: Optional[int] = None
    status: Optional[str] = Field(None, pattern="^(Available|Occupied|Maintenance|Inactive)$")
    is_active: Optional[bool] = None


class RoomOut(BaseModel):
    room_id: int
    hotel_id: int
    room_type_id: int
    room_number: str
    floor: Optional[int] = None
    status: str
    is_active: bool


class AvailableRoomOut(BaseModel):
    room_id: int
    room_number: str
    floor: Optional[int] = None
    status: str
    room_type_id: int
    type_name: str
    base_rate: Decimal
    max_occupancy: int
    hotel_name: str
