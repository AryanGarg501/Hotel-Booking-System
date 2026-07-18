import csv
import io
from datetime import date
from typing import Optional

from fastapi import APIRouter, Depends, Query
from fastapi.responses import StreamingResponse

from app.core.dependencies import require_staff
from app.database import call_procedure

router = APIRouter(prefix="/api/reports", tags=["Reports"])


def _export(rows: list[dict], filename: str, export_format: str) -> StreamingResponse:
    if not rows:
        rows = []

    if export_format == "csv":
        buffer = io.StringIO()
        if rows:
            writer = csv.DictWriter(buffer, fieldnames=list(rows[0].keys()))
            writer.writeheader()
            writer.writerows(rows)
        buffer.seek(0)
        return StreamingResponse(
            iter([buffer.getvalue()]),
            media_type="text/csv",
            headers={"Content-Disposition": f"attachment; filename={filename}.csv"},
        )

    # excel
    from openpyxl import Workbook

    wb = Workbook()
    ws = wb.active
    ws.title = filename[:31]
    if rows:
        ws.append(list(rows[0].keys()))
        for row in rows:
            ws.append(list(row.values()))
    stream = io.BytesIO()
    wb.save(stream)
    stream.seek(0)
    return StreamingResponse(
        stream,
        media_type="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet",
        headers={"Content-Disposition": f"attachment; filename={filename}.xlsx"},
    )


@router.get("/bookings")
def report_bookings(
    from_date: date,
    to_date: date,
    hotel_id: Optional[int] = None,
    status_filter: Optional[str] = None,
    export_format: Optional[str] = Query(None, pattern="^(csv|excel)$"),
    user=Depends(require_staff),
):
    rows = call_procedure(
        "sp_Report_Bookings",
        {"FromDate": from_date, "ToDate": to_date, "HotelId": hotel_id, "Status": status_filter},
    )
    return _export(rows, "booking_report", export_format) if export_format else rows


@router.get("/occupancy")
def report_occupancy(
    as_of_date: date,
    hotel_id: Optional[int] = None,
    export_format: Optional[str] = Query(None, pattern="^(csv|excel)$"),
    user=Depends(require_staff),
):
    rows = call_procedure("sp_Report_Occupancy", {"AsOfDate": as_of_date, "HotelId": hotel_id})
    return _export(rows, "occupancy_report", export_format) if export_format else rows


@router.get("/guests")
def report_guests(
    from_date: Optional[date] = None,
    to_date: Optional[date] = None,
    export_format: Optional[str] = Query(None, pattern="^(csv|excel)$"),
    user=Depends(require_staff),
):
    rows = call_procedure("sp_Report_Guests", {"FromDate": from_date, "ToDate": to_date})
    return _export(rows, "guest_report", export_format) if export_format else rows


@router.get("/revenue")
def report_revenue(
    from_date: date,
    to_date: date,
    hotel_id: Optional[int] = None,
    export_format: Optional[str] = Query(None, pattern="^(csv|excel)$"),
    user=Depends(require_staff),
):
    rows = call_procedure(
        "sp_Report_Revenue", {"FromDate": from_date, "ToDate": to_date, "HotelId": hotel_id}
    )
    return _export(rows, "revenue_report", export_format) if export_format else rows


@router.get("/available-rooms")
def report_available_rooms(
    check_in_date: date,
    check_out_date: date,
    hotel_id: Optional[int] = None,
    export_format: Optional[str] = Query(None, pattern="^(csv|excel)$"),
    user=Depends(require_staff),
):
    rows = call_procedure(
        "sp_Report_AvailableRooms",
        {"CheckInDate": check_in_date, "CheckOutDate": check_out_date, "HotelId": hotel_id},
    )
    return _export(rows, "available_rooms_report", export_format) if export_format else rows
