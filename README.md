# Hotel-Booking-System
Built a production-style hotel booking system using React, ASP.NET Core 8 or FastAPI, SQL Server, and Stored Procedures.
# Hotel Booking Management System — Backend

FastAPI + SQL Server backend for the Hotel Booking Management System internship project.
**All database access goes through stored procedures** — the Python layer never writes
ad-hoc SQL against a table (see `app/database.py`).

## Stack

- **API:** Python, FastAPI, Uvicorn
- **Data access:** `pyodbc`, calling stored procedures only
- **Database:** SQL Server (tables, constraints, indexes, stored procedures, audit triggers)
- **Auth:** JWT (`python-jose`), bcrypt password hashing (`passlib`)
- **Reports:** CSV and Excel export (`openpyxl`)

## Project layout

```
hotel-booking-backend/
├── sql/
│   ├── 01_schema.sql               # tables, PK/FK, indexes, constraints
│   ├── 02_triggers.sql             # audit-log triggers (Hotels/Rooms/Bookings/Guests)
│   ├── 03_sp_crud.sql              # CRUD procs: Hotels, RoomTypes, Rooms, Guests, Users
│   ├── 04_sp_bookings_reports.sql  # booking lifecycle + all report procs
│   └── 05_seed_data.sql            # Roles + default admin user
├── app/
│   ├── main.py                     # FastAPI app, router registration, CORS
│   ├── config.py                   # settings from environment variables
│   ├── database.py                 # pyodbc connection + generic proc-caller
│   ├── core/
│   │   ├── security.py             # JWT + bcrypt
│   │   ├── dependencies.py         # current-user / role-based auth guards
│   │   └── exceptions.py           # maps RAISERROR messages to HTTP 400s
│   ├── schemas/                    # Pydantic request/response models
│   └── routers/                    # auth, hotels, room_types, rooms, guests, bookings, reports
├── scripts/hash_password.py        # generate a bcrypt hash for seed data
├── requirements.txt
└── .env.example
```

## Database setup

1. Install SQL Server (local, Docker, or Azure SQL) and the **ODBC Driver 18 for SQL Server**
   on the machine running the API.
2. Run the SQL scripts **in order** against your server (SSMS, Azure Data Studio, or `sqlcmd`):
   ```
   sqlcmd -S <server> -U sa -P <password> -i sql/01_schema.sql
   sqlcmd -S <server> -U sa -P <password> -i sql/02_triggers.sql
   sqlcmd -S <server> -U sa -P <password> -i sql/03_sp_crud.sql
   sqlcmd -S <server> -U sa -P <password> -i sql/04_sp_bookings_reports.sql
   sqlcmd -S <server> -U sa -P <password> -i sql/05_seed_data.sql
   ```
3. Generate a real password hash for the seed admin user and update the row:
   ```
   python scripts/hash_password.py "Admin@123"
   ```
   ```sql
   UPDATE dbo.Users SET PasswordHash = '<hash from above>' WHERE Username = 'admin';
   ```

## API setup

```bash
python -m venv venv
source venv/bin/activate          # venv\Scripts\activate on Windows
pip install -r requirements.txt
cp .env.example .env              # then edit DB_SERVER / DB_USER / DB_PASSWORD / JWT_SECRET_KEY
uvicorn app.main:app --reload
```

- Swagger UI: `http://localhost:8000/docs`
- Health check: `GET /api/health`

## Authentication

`POST /api/auth/login` with `{"username": "...", "password": "..."}` returns a JWT.
Send it as `Authorization: Bearer <token>` on subsequent requests.

Roles: **Admin** (full access, including Hotel/RoomType/Room/User management) and
**Receptionist** (guests, bookings, check-in/out, reports — no hotel/room-type/room setup).

## Business rules enforced in the database layer

- **No overlapping bookings** — `sp_Booking_Create` checks for date-range overlap per room
  and locks candidate rows (`UPDLOCK, HOLDLOCK`) to avoid race conditions between two
  concurrent booking requests for the same room.
- **Room capacity** — guest count per room is checked against the room type's `MaxOccupancy`.
- **Auto-generated booking numbers** — format `BKG-YYYYMMDD-#####`, generated inside the
  transaction that creates the booking.
- **Referenced-data protection** — deleting a Hotel/RoomType/Room/Guest that has related
  RoomTypes/Rooms/Bookings is rejected; deactivate (`IsActive=0`) instead.
- **Status transitions** — check-in only from Pending/Confirmed, check-out only from
  CheckedIn, cancel not allowed once CheckedOut/Cancelled.
- **Audit trail** — triggers on Hotels, Rooms, Bookings, and Guests write before/after
  JSON snapshots into `AuditLog`, tagged with the acting user via `SESSION_CONTEXT`.

## Reports

`GET /api/reports/{bookings|occupancy|guests|revenue|available-rooms}` — add
`?export_format=csv` or `?export_format=excel` to download instead of getting JSON.

## Known limitation of this deliverable

SQL Server was not available in the environment used to build this project, so the SQL
scripts and stored procedures were written and reviewed carefully but **not executed
against a live instance**. The FastAPI layer *was* run and verified end-to-end (imports
cleanly, serves all 24 routes, connects via pyodbc, and correctly translates a database
error into an HTTP response). Before relying on this in production or for grading, run the
SQL scripts against a real SQL Server instance and smoke-test each endpoint — see
`Hotel_Booking_Backend_Postman_Collection.json` for a ready-made request set to do that.
