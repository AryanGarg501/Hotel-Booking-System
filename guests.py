from typing import Optional

from fastapi import APIRouter, Depends, HTTPException, status

from app.core.dependencies import get_current_user, require_staff
from app.database import call_procedure
from app.schemas.guest import GuestCreate, GuestOut, GuestUpdate

router = APIRouter(prefix="/api/guests", tags=["Guests"])


def _to_out(r: dict) -> GuestOut:
    return GuestOut(
        guest_id=r["GuestId"],
        first_name=r["FirstName"],
        last_name=r["LastName"],
        email=r["Email"],
        phone=r["Phone"],
        id_proof_type=r["IdProofType"],
        id_proof_number=r["IdProofNumber"],
        address=r["Address"],
        is_active=r["IsActive"],
    )


@router.post("", response_model=dict, status_code=status.HTTP_201_CREATED)
def create_guest(payload: GuestCreate, user=Depends(require_staff)):
    rows = call_procedure(
        "sp_Guest_Insert",
        {
            "FirstName": payload.first_name,
            "LastName": payload.last_name,
            "Email": payload.email,
            "Phone": payload.phone,
            "IdProofType": payload.id_proof_type,
            "IdProofNumber": payload.id_proof_number,
            "Address": payload.address,
        },
        user_id=user.user_id,
    )
    return {"guest_id": rows[0]["GuestId"]}


@router.put("/{guest_id}", response_model=dict)
def update_guest(guest_id: int, payload: GuestUpdate, user=Depends(require_staff)):
    call_procedure(
        "sp_Guest_Update",
        {
            "GuestId": guest_id,
            "FirstName": payload.first_name,
            "LastName": payload.last_name,
            "Email": payload.email,
            "Phone": payload.phone,
            "IdProofType": payload.id_proof_type,
            "IdProofNumber": payload.id_proof_number,
            "Address": payload.address,
            "IsActive": payload.is_active,
        },
        user_id=user.user_id,
    )
    return {"message": "Guest updated."}


@router.delete("/{guest_id}", response_model=dict)
def delete_guest(guest_id: int, user=Depends(require_staff)):
    call_procedure("sp_Guest_Delete", {"GuestId": guest_id}, user_id=user.user_id)
    return {"message": "Guest deleted."}


@router.get("/{guest_id}", response_model=GuestOut)
def get_guest(guest_id: int, user=Depends(get_current_user)):
    rows = call_procedure("sp_Guest_GetById", {"GuestId": guest_id})
    if not rows:
        raise HTTPException(status_code=404, detail="Guest not found.")
    return _to_out(rows[0])


@router.get("", response_model=list[GuestOut])
def list_guests(
    search: Optional[str] = None,
    is_active: Optional[bool] = None,
    page: int = 1,
    page_size: int = 20,
    user=Depends(get_current_user),
):
    rows = call_procedure(
        "sp_Guest_List",
        {"SearchTerm": search, "IsActive": is_active, "PageNumber": page, "PageSize": page_size},
    )
    return [_to_out(r) for r in rows]
