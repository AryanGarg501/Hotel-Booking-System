from typing import Optional

from pydantic import BaseModel, Field


class HotelBase(BaseModel):
    hotel_name: str = Field(..., max_length=150)
    address: Optional[str] = Field(None, max_length=250)
    city: Optional[str] = Field(None, max_length=100)
    state: Optional[str] = Field(None, max_length=100)
    country: Optional[str] = Field(None, max_length=100)
    phone_number: Optional[str] = Field(None, max_length=30)
    email: Optional[str] = Field(None, max_length=150)
    star_rating: Optional[int] = Field(None, ge=1, le=5)


class HotelCreate(HotelBase):
    pass


class HotelUpdate(HotelBase):
    is_active: Optional[bool] = None


class HotelOut(HotelBase):
    hotel_id: int
    is_active: bool
