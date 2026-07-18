from typing import Optional

from fastapi import APIRouter, Depends, HTTPException, status

from app.core.dependencies import get_current_user, require_admin
from app.database import call_procedure
from app.schemas.room import RoomTypeCreate, RoomTypeOut, RoomTypeUpdate

router = APIRouter(prefix="/api/room-types", tags=["Room Types"])


def _to_out(r: dict) -> RoomTypeOut:
    return RoomTypeOut(
        room_type_id=r["RoomTypeId"],
        hotel_id=r["HotelId"],
        type_name=r["TypeName"],
        description=r["Description"],
        base_rate=r["BaseRate"],
        max_occupancy=r["MaxOccupancy"],
        is_active=r["IsActive"],
    )


@router.post("", response_model=dict, status_code=status.HTTP_201_CREATED)
def create_room_type(payload: RoomTypeCreate, user=Depends(require_admin)):
    rows = call_procedure(
        "sp_RoomType_Insert",
        {
            "HotelId": payload.hotel_id,
            "TypeName": payload.type_name,
            "Description": payload.description,
            "BaseRate": payload.base_rate,
            "MaxOccupancy": payload.max_occupancy,
        },
        user_id=user.user_id,
    )
    return {"room_type_id": rows[0]["RoomTypeId"]}


@router.put("/{room_type_id}", response_model=dict)
def update_room_type(room_type_id: int, payload: RoomTypeUpdate, user=Depends(require_admin)):
    call_procedure(
        "sp_RoomType_Update",
        {
            "RoomTypeId": room_type_id,
            "TypeName": payload.type_name,
            "Description": payload.description,
            "BaseRate": payload.base_rate,
            "MaxOccupancy": payload.max_occupancy,
            "IsActive": payload.is_active,
        },
        user_id=user.user_id,
    )
    return {"message": "Room type updated."}


@router.delete("/{room_type_id}", response_model=dict)
def delete_room_type(room_type_id: int, user=Depends(require_admin)):
    call_procedure("sp_RoomType_Delete", {"RoomTypeId": room_type_id}, user_id=user.user_id)
    return {"message": "Room type deleted."}


@router.get("/{room_type_id}", response_model=RoomTypeOut)
def get_room_type(room_type_id: int, user=Depends(get_current_user)):
    rows = call_procedure("sp_RoomType_GetById", {"RoomTypeId": room_type_id})
    if not rows:
        raise HTTPException(status_code=404, detail="Room type not found.")
    return _to_out(rows[0])


@router.get("", response_model=list[RoomTypeOut])
def list_room_types(
    hotel_id: Optional[int] = None,
    is_active: Optional[bool] = None,
    page: int = 1,
    page_size: int = 20,
    user=Depends(get_current_user),
):
    rows = call_procedure(
        "sp_RoomType_List",
        {"HotelId": hotel_id, "IsActive": is_active, "PageNumber": page, "PageSize": page_size},
    )
    return [_to_out(r) for r in rows]
