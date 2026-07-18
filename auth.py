from typing import Optional

from pydantic import BaseModel, EmailStr, Field


class LoginRequest(BaseModel):
    username: str
    password: str


class TokenResponse(BaseModel):
    access_token: str
    token_type: str = "bearer"
    role: str
    username: str


class UserCreate(BaseModel):
    username: str = Field(..., min_length=3, max_length=50)
    password: str = Field(..., min_length=8, max_length=100)
    full_name: str = Field(..., max_length=150)
    email: Optional[EmailStr] = None
    role_name: str = Field(..., pattern="^(Admin|Receptionist)$")


class UserOut(BaseModel):
    user_id: int
    username: str
    full_name: str
    email: Optional[str] = None
    role_name: str
    is_active: bool
