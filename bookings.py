from datetime import date
from typing import Optional

from fastapi import APIRouter, Depends, HTTPException, status

from app.core.dependencies import get_current_user, require_staff
from app.database import call_booking_create, call_procedure
from app.schemas.booking import BookingCreate, BookingCreateResponse, BookingOut

router = APIRouter(prefix="/api/bookings", tags=["Bookings"])


def _to_out(r: dict) -> BookingOut:
    return BookingOut(
        booking_id=r["BookingId"],
        booking_number=r["BookingNumber"],
        guest_id=r["GuestId"],
        hotel_id=r["HotelId"],
        check_in_date=r["CheckInDate"],
        check_out_date=r["CheckOutDate"],
        status=r["Status"],
        total_amount=r["TotalAmount"],
        first_name=r.get("FirstName"),
        last_name=r.get("LastName"),
        hotel_name=r.get("HotelName"),
    )


@router.post("", response_model=BookingCreateResponse, status_code=status.HTTP_201_CREATED)
def create_booking(payload: BookingCreate, user=Depends(require_staff)):
    """
    Creates a booking with one or more rooms. The stored procedure
    sp_Booking_Create enforces: no overlapping bookings per room, room
    capacity vs guest count, and auto-generates the booking number.
    """
    result = call_booking_create(
        guest_id=payload.guest_id,
        hotel_id=payload.hotel_id,
        check_in_date=payload.check_in_date.isoformat(),
        check_out_date=payload.check_out_date.isoformat(),
        rooms=[
            {"room_id": r.room_id, "rate_per_night": r.rate_per_night, "guests_count": r.guests_count}
            for r in payload.rooms
        ],
        created_by=user.user_id,
        notes=payload.notes,
        user_id=user.user_id,
    )
    return BookingCreateResponse(
        booking_id=result["BookingId"],
        booking_number=result["BookingNumber"],
        total_amount=result["TotalAmount"],
    )


@router.post("/{booking_id}/cancel", response_model=dict)
def cancel_booking(booking_id: int, user=Depends(require_staff)):
    call_procedure("sp_Booking_Cancel", {"BookingId": booking_id, "CancelledBy": user.user_id}, user_id=user.user_id)
    return {"message": "Booking cancelled."}


@router.post("/{booking_id}/check-in", response_model=dict)
def check_in_booking(booking_id: int, user=Depends(require_staff)):
    call_procedure("sp_Booking_CheckIn", {"BookingId": booking_id}, user_id=user.user_id)
    return {"message": "Guest checked in."}


@router.post("/{booking_id}/check-out", response_model=dict)
def check_out_booking(booking_id: int, user=Depends(require_staff)):
    call_procedure("sp_Booking_CheckOut", {"BookingId": booking_id}, user_id=user.user_id)
    return {"message": "Guest checked out."}


@router.get("/{booking_id}", response_model=dict)
def get_booking(booking_id: int, user=Depends(get_current_user)):
    result_sets = call_procedure("sp_Booking_GetById", {"BookingId": booking_id}, fetch_all_result_sets=True)
    header_rows, room_rows = result_sets[0], result_sets[1] if len(result_sets) > 1 else []
    if not header_rows:
        raise HTTPException(status_code=404, detail="Booking not found.")
    return {"booking": header_rows[0], "rooms": room_rows}


@router.get("", response_model=list[BookingOut])
def list_bookings(
    hotel_id: Optional[int] = None,
    guest_id: Optional[int] = None,
    status_filter: Optional[str] = None,
    from_date: Optional[date] = None,
    to_date: Optional[date] = None,
    page: int = 1,
    page_size: int = 20,
    user=Depends(get_current_user),
):
    rows = call_procedure(
        "sp_Booking_List",
        {
            "HotelId": hotel_id,
            "GuestId": guest_id,
            "Status": status_filter,
            "FromDate": from_date,
            "ToDate": to_date,
            "PageNumber": page,
            "PageSize": page_size,
        },
    )
    return [_to_out(r) for r in rows]


@router.get("/guest/{guest_id}/history", response_model=list[dict])
def booking_history(guest_id: int, user=Depends(get_current_user)):
    return call_procedure("sp_Booking_History", {"GuestId": guest_id})
