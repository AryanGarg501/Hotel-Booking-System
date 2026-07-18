from datetime import date
from decimal import Decimal
from typing import Optional

from pydantic import BaseModel, Field


class RoomSelection(BaseModel):
    room_id: int
    rate_per_night: Decimal = Field(..., ge=0)
    guests_count: int = Field(1, gt=0)


class BookingCreate(BaseModel):
    guest_id: int
    hotel_id: int
    check_in_date: date
    check_out_date: date
    notes: Optional[str] = Field(None, max_length=500)
    rooms: list[RoomSelection] = Field(..., min_length=1)


class BookingCreateResponse(BaseModel):
    booking_id: int
    booking_number: str
    total_amount: Decimal


class BookingOut(BaseModel):
    booking_id: int
    booking_number: str
    guest_id: int
    hotel_id: int
    check_in_date: date
    check_out_date: date
    status: str
    total_amount: Decimal
    first_name: Optional[str] = None
    last_name: Optional[str] = None
    hotel_name: Optional[str] = None
