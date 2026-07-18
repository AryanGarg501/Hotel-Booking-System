import logging

import pyodbc
from fastapi import Request, status
from fastapi.responses import JSONResponse

logger = logging.getLogger("hotel_booking_api")


def register_exception_handlers(app):
    @app.exception_handler(pyodbc.Error)
    async def pyodbc_exception_handler(request: Request, exc: pyodbc.Error):
        # RAISERROR(..., 16, 1) inside a stored procedure surfaces here as a
        # pyodbc.ProgrammingError / pyodbc.Error with the message text from
        # the procedure (business-rule violations: overlapping bookings,
        # referenced-data deletes, invalid status transitions, etc).
        message = str(exc.args[1]) if len(exc.args) > 1 else str(exc)
        logger.warning("Database error: %s", message)
        return JSONResponse(
            status_code=status.HTTP_400_BAD_REQUEST,
            content={"detail": _clean_db_message(message)},
        )

    @app.exception_handler(Exception)
    async def unhandled_exception_handler(request: Request, exc: Exception):
        logger.exception("Unhandled error on %s", request.url)
        return JSONResponse(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            content={"detail": "An unexpected error occurred."},
        )


def _clean_db_message(raw: str) -> str:
    """pyodbc error strings look like:
    "[42000] [Microsoft][ODBC Driver 18 for SQL Server][SQL Server]
    Cannot delete hotel: ... (n) (SQLExecDirectW)"
    Strip the driver/provider prefix so the API returns just the business
    message raised by RAISERROR.
    """
    if "]" in raw:
        parts = raw.split("]")
        raw = parts[-1]
    return raw.split("(SQLExecDirectW)")[0].strip() or "Database operation failed."
