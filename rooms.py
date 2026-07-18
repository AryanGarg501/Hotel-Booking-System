from datetime import date
from typing import Optional

from fastapi import APIRouter, Depends, HTTPException, status

from app.core.dependencies import get_current_user, require_admin, require_staff
from app.database import call_procedure
from app.schemas.room import AvailableRoomOut, RoomCreate, RoomOut, RoomUpdate

router = APIRouter(prefix="/api/rooms", tags=["Rooms"])


def _to_out(r: dict) -> RoomOut:
    return RoomOut(
        room_id=r["RoomId"],
        hotel_id=r["HotelId"],
        room_type_id=r["RoomTypeId"],
        room_number=r["RoomNumber"],
        floor=r["Floor"],
        status=r["Status"],
        is_active=r["IsActive"],
    )


@router.post("", response_model=dict, status_code=status.HTTP_201_CREATED)
def create_room(payload: RoomCreate, user=Depends(require_admin)):
    rows = call_procedure(
        "sp_Room_Insert",
        {
            "HotelId": payload.hotel_id,
            "RoomTypeId": payload.room_type_id,
            "RoomNumber": payload.room_number,
            "Floor": payload.floor,
        },
        user_id=user.user_id,
    )
    return {"room_id": rows[0]["RoomId"]}


@router.put("/{room_id}", response_model=dict)
def update_room(room_id: int, payload: RoomUpdate, user=Depends(require_admin)):
    call_procedure(
        "sp_Room_Update",
        {
            "RoomId": room_id,
            "RoomTypeId": payload.room_type_id,
            "RoomNumber": payload.room_number,
            "Floor": payload.floor,
            "Status": payload.status,
            "IsActive": payload.is_active,
        },
        user_id=user.user_id,
    )
    return {"message": "Room updated."}


@router.delete("/{room_id}", response_model=dict)
def delete_room(room_id: int, user=Depends(require_admin)):
    call_procedure("sp_Room_Delete", {"RoomId": room_id}, user_id=user.user_id)
    return {"message": "Room deleted."}


@router.get("/available", response_model=list[AvailableRoomOut])
def get_available_rooms(
    hotel_id: int,
    check_in_date: date,
    check_out_date: date,
    room_type_id: Optional[int] = None,
    user=Depends(require_staff),
):
    rows = call_procedure(
        "sp_Room_GetAvailable",
        {
            "HotelId": hotel_id,
            "CheckInDate": check_in_date,
            "CheckOutDate": check_out_date,
            "RoomTypeId": room_type_id,
        },
    )
    return [
        AvailableRoomOut(
            room_id=r["RoomId"],
            room_number=r["RoomNumber"],
            floor=r["Floor"],
            status=r["Status"],
            room_type_id=r["RoomTypeId"],
            type_name=r["TypeName"],
            base_rate=r["BaseRate"],
            max_occupancy=r["MaxOccupancy"],
            hotel_name=r["HotelName"],
        )
        for r in rows
    ]


@router.get("/{room_id}", response_model=RoomOut)
def get_room(room_id: int, user=Depends(get_current_user)):
    rows = call_procedure("sp_Room_GetById", {"RoomId": room_id})
    if not rows:
        raise HTTPException(status_code=404, detail="Room not found.")
    return _to_out(rows[0])


@router.get("", response_model=list[RoomOut])
def list_rooms(
    hotel_id: Optional[int] = None,
    room_type_id: Optional[int] = None,
    status_filter: Optional[str] = None,
    is_active: Optional[bool] = None,
    page: int = 1,
    page_size: int = 20,
    user=Depends(get_current_user),
):
    rows = call_procedure(
        "sp_Room_List",
        {
            "HotelId": hotel_id,
            "RoomTypeId": room_type_id,
            "Status": status_filter,
            "IsActive": is_active,
            "PageNumber": page,
            "PageSize": page_size,
        },
    )
    return [_to_out(r) for r in rows]
