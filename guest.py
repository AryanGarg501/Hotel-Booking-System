from typing import Optional

from pydantic import BaseModel, Field


class GuestBase(BaseModel):
    first_name: str = Field(..., max_length=100)
    last_name: str = Field(..., max_length=100)
    email: Optional[str] = Field(None, max_length=150)
    phone: Optional[str] = Field(None, max_length=30)
    id_proof_type: Optional[str] = Field(None, max_length=50)
    id_proof_number: Optional[str] = Field(None, max_length=50)
    address: Optional[str] = Field(None, max_length=250)


class GuestCreate(GuestBase):
    pass


class GuestUpdate(GuestBase):
    is_active: Optional[bool] = None


class GuestOut(GuestBase):
    guest_id: int
    is_active: bool
