"""
Data access layer.

CRITICAL RULE for this project: the application NEVER writes ad-hoc SQL
against tables. Every read or write goes through a stored procedure
(dbo.sp_*). This module only knows how to (a) open a connection, (b) call a
named procedure with parameters, and (c) build the one Table-Valued
Parameter batch that the booking-create flow needs. It does not construct
SELECT/INSERT/UPDATE/DELETE statements against base tables anywhere.
"""

import pyodbc
from contextlib import contextmanager
from typing import Any, Optional

from app.config import get_settings

settings = get_settings()


@contextmanager
def get_connection():
    """Yields a pyodbc connection, always closed on exit."""
    conn = pyodbc.connect(settings.connection_string, autocommit=False)
    try:
        yield conn
    finally:
        conn.close()


def _rows_to_dicts(cursor) -> list[dict[str, Any]]:
    if cursor.description is None:
        return []
    columns = [col[0] for col in cursor.description]
    return [dict(zip(columns, row)) for row in cursor.fetchall()]


def set_session_user(cursor, user_id: Optional[int]) -> None:
    """Stores the acting user's id in SESSION_CONTEXT so audit triggers can
    read it (see sql/02_triggers.sql)."""
    if user_id is not None:
        cursor.execute("EXEC sp_set_session_context @key=N'UserId', @value=?", user_id)


def call_procedure(
    proc_name: str,
    params: Optional[dict[str, Any]] = None,
    user_id: Optional[int] = None,
    fetch_all_result_sets: bool = False,
):
    """
    Executes a stored procedure by name with named parameters.

    Returns:
      - a single list[dict] for the first result set, unless
        fetch_all_result_sets=True, in which case a list of result sets
        (each a list[dict]) is returned (used by sp_Booking_GetById, which
        returns a header result set followed by a room-lines result set).
    """
    params = params or {}
    placeholders = ", ".join(f"@{name}=?" for name in params)
    sql = f"EXEC dbo.{proc_name} {placeholders}" if placeholders else f"EXEC dbo.{proc_name}"

    with get_connection() as conn:
        cursor = conn.cursor()
        try:
            set_session_user(cursor, user_id)
            cursor.execute(sql, list(params.values()))

            if fetch_all_result_sets:
                result_sets = [_rows_to_dicts(cursor)]
                while cursor.nextset():
                    result_sets.append(_rows_to_dicts(cursor))
                conn.commit()
                return result_sets

            rows = _rows_to_dicts(cursor)
            conn.commit()
            return rows
        except pyodbc.Error:
            conn.rollback()
            raise


def call_booking_create(
    guest_id: int,
    hotel_id: int,
    check_in_date: str,
    check_out_date: str,
    rooms: list[dict[str, Any]],
    created_by: Optional[int] = None,
    notes: Optional[str] = None,
    user_id: Optional[int] = None,
) -> dict[str, Any]:
    """
    Calls dbo.sp_Booking_Create, which takes a Table-Valued Parameter
    (dbo.RoomSelectionTVP). pyodbc's native TVP support is version-
    sensitive, so we build a small, fully parameterized batch: declare a
    local table variable of the TVP type, insert the selected rooms into it
    with bound parameters, then EXEC the procedure passing that variable.
    No user-supplied value is ever concatenated into the SQL text.
    """
    if not rooms:
        raise ValueError("At least one room must be selected.")

    row_values_sql = ", ".join("(?, ?, ?)" for _ in rooms)
    row_params: list[Any] = []
    for r in rooms:
        row_params.extend([r["room_id"], r["rate_per_night"], r.get("guests_count", 1)])

    sql = f"""
        DECLARE @Rooms dbo.RoomSelectionTVP;
        INSERT INTO @Rooms (RoomId, RatePerNight, GuestsCount) VALUES {row_values_sql};
        EXEC dbo.sp_Booking_Create
            @GuestId=?, @HotelId=?, @CheckInDate=?, @CheckOutDate=?,
            @CreatedBy=?, @Notes=?, @Rooms=@Rooms;
    """
    params = row_params + [guest_id, hotel_id, check_in_date, check_out_date, created_by, notes]

    with get_connection() as conn:
        cursor = conn.cursor()
        try:
            set_session_user(cursor, user_id)
            cursor.execute(sql, params)
            result = _rows_to_dicts(cursor)
            conn.commit()
            if not result:
                raise RuntimeError("Booking creation did not return a result.")
            return result[0]
        except pyodbc.Error:
            conn.rollback()
            raise
