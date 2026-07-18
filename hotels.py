from typing import Optional

from fastapi import APIRouter, Depends, HTTPException, status

from app.core.dependencies import get_current_user, require_admin
from app.database import call_procedure
from app.schemas.hotel import HotelCreate, HotelOut, HotelUpdate

router = APIRouter(prefix="/api/hotels", tags=["Hotels"])


def _to_out(r: dict) -> HotelOut:
    return HotelOut(
        hotel_id=r["HotelId"],
        hotel_name=r["HotelName"],
        address=r["Address"],
        city=r["City"],
        state=r["State"],
        country=r["Country"],
        phone_number=r["PhoneNumber"],
        email=r["Email"],
        star_rating=r["StarRating"],
        is_active=r["IsActive"],
    )


@router.post("", response_model=dict, status_code=status.HTTP_201_CREATED)
def create_hotel(payload: HotelCreate, user=Depends(require_admin)):
    rows = call_procedure(
        "sp_Hotel_Insert",
        {
            "HotelName": payload.hotel_name,
            "Address": payload.address,
            "City": payload.city,
            "State": payload.state,
            "Country": payload.country,
            "PhoneNumber": payload.phone_number,
            "Email": payload.email,
            "StarRating": payload.star_rating,
        },
        user_id=user.user_id,
    )
    return {"hotel_id": rows[0]["HotelId"]}


@router.put("/{hotel_id}", response_model=dict)
def update_hotel(hotel_id: int, payload: HotelUpdate, user=Depends(require_admin)):
    call_procedure(
        "sp_Hotel_Update",
        {
            "HotelId": hotel_id,
            "HotelName": payload.hotel_name,
            "Address": payload.address,
            "City": payload.city,
            "State": payload.state,
            "Country": payload.country,
            "PhoneNumber": payload.phone_number,
            "Email": payload.email,
            "StarRating": payload.star_rating,
            "IsActive": payload.is_active,
        },
        user_id=user.user_id,
    )
    return {"message": "Hotel updated."}


@router.delete("/{hotel_id}", response_model=dict)
def delete_hotel(hotel_id: int, user=Depends(require_admin)):
    call_procedure("sp_Hotel_Delete", {"HotelId": hotel_id}, user_id=user.user_id)
    return {"message": "Hotel deleted."}


@router.get("/{hotel_id}", response_model=HotelOut)
def get_hotel(hotel_id: int, user=Depends(get_current_user)):
    rows = call_procedure("sp_Hotel_GetById", {"HotelId": hotel_id})
    if not rows:
        raise HTTPException(status_code=404, detail="Hotel not found.")
    return _to_out(rows[0])


@router.get("", response_model=list[HotelOut])
def list_hotels(
    search: Optional[str] = None,
    is_active: Optional[bool] = None,
    page: int = 1,
    page_size: int = 20,
    user=Depends(get_current_user),
):
    rows = call_procedure(
        "sp_Hotel_List",
        {"SearchTerm": search, "IsActive": is_active, "PageNumber": page, "PageSize": page_size},
    )
    return [_to_out(r) for r in rows]
