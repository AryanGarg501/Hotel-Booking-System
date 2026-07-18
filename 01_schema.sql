/* =========================================================================
   Hotel Booking Management System
   01_schema.sql - Database, Tables, Constraints, Indexes
   Target: SQL Server 2019+
   ========================================================================= */

IF DB_ID('HotelBookingDB') IS NULL
BEGIN
    CREATE DATABASE HotelBookingDB;
END
GO

USE HotelBookingDB;
GO

/* -------------------------------------------------------------------------
   Roles
   ------------------------------------------------------------------------- */
IF OBJECT_ID('dbo.Roles', 'U') IS NOT NULL DROP TABLE dbo.Roles;
GO
CREATE TABLE dbo.Roles (
    RoleId      INT IDENTITY(1,1) PRIMARY KEY,
    RoleName    NVARCHAR(50) NOT NULL UNIQUE
);
GO

/* -------------------------------------------------------------------------
   Users
   ------------------------------------------------------------------------- */
IF OBJECT_ID('dbo.Users', 'U') IS NOT NULL DROP TABLE dbo.Users;
GO
CREATE TABLE dbo.Users (
    UserId          INT IDENTITY(1,1) PRIMARY KEY,
    Username        NVARCHAR(50)  NOT NULL UNIQUE,
    PasswordHash    NVARCHAR(256) NOT NULL,
    FullName        NVARCHAR(150) NOT NULL,
    Email           NVARCHAR(150) NULL,
    RoleId          INT NOT NULL,
    IsActive        BIT NOT NULL DEFAULT (1),
    CreatedAt       DATETIME2 NOT NULL DEFAULT (SYSUTCDATETIME()),
    UpdatedAt       DATETIME2 NULL,
    CONSTRAINT FK_Users_Roles FOREIGN KEY (RoleId) REFERENCES dbo.Roles(RoleId)
);
GO
CREATE INDEX IX_Users_RoleId ON dbo.Users(RoleId);
GO

/* -------------------------------------------------------------------------
   Hotels
   ------------------------------------------------------------------------- */
IF OBJECT_ID('dbo.Hotels', 'U') IS NOT NULL DROP TABLE dbo.Hotels;
GO
CREATE TABLE dbo.Hotels (
    HotelId       INT IDENTITY(1,1) PRIMARY KEY,
    HotelName     NVARCHAR(150) NOT NULL,
    Address       NVARCHAR(250) NULL,
    City          NVARCHAR(100) NULL,
    State         NVARCHAR(100) NULL,
    Country       NVARCHAR(100) NULL,
    PhoneNumber   NVARCHAR(30)  NULL,
    Email         NVARCHAR(150) NULL,
    StarRating    TINYINT NULL CHECK (StarRating BETWEEN 1 AND 5),
    IsActive      BIT NOT NULL DEFAULT (1),
    CreatedAt     DATETIME2 NOT NULL DEFAULT (SYSUTCDATETIME()),
    UpdatedAt     DATETIME2 NULL
);
GO
CREATE INDEX IX_Hotels_City ON dbo.Hotels(City);
GO

/* -------------------------------------------------------------------------
   RoomTypes
   ------------------------------------------------------------------------- */
IF OBJECT_ID('dbo.RoomTypes', 'U') IS NOT NULL DROP TABLE dbo.RoomTypes;
GO
CREATE TABLE dbo.RoomTypes (
    RoomTypeId    INT IDENTITY(1,1) PRIMARY KEY,
    HotelId       INT NOT NULL,
    TypeName      NVARCHAR(100) NOT NULL,
    Description   NVARCHAR(500) NULL,
    BaseRate      DECIMAL(10,2) NOT NULL CHECK (BaseRate >= 0),
    MaxOccupancy  INT NOT NULL CHECK (MaxOccupancy > 0),
    IsActive      BIT NOT NULL DEFAULT (1),
    CreatedAt     DATETIME2 NOT NULL DEFAULT (SYSUTCDATETIME()),
    UpdatedAt     DATETIME2 NULL,
    CONSTRAINT FK_RoomTypes_Hotels FOREIGN KEY (HotelId) REFERENCES dbo.Hotels(HotelId),
    CONSTRAINT UQ_RoomTypes_Hotel_Name UNIQUE (HotelId, TypeName)
);
GO
CREATE INDEX IX_RoomTypes_HotelId ON dbo.RoomTypes(HotelId);
GO

/* -------------------------------------------------------------------------
   Rooms
   ------------------------------------------------------------------------- */
IF OBJECT_ID('dbo.Rooms', 'U') IS NOT NULL DROP TABLE dbo.Rooms;
GO
CREATE TABLE dbo.Rooms (
    RoomId       INT IDENTITY(1,1) PRIMARY KEY,
    HotelId      INT NOT NULL,
    RoomTypeId   INT NOT NULL,
    RoomNumber   NVARCHAR(20) NOT NULL,
    Floor        INT NULL,
    Status       NVARCHAR(20) NOT NULL DEFAULT ('Available')
                 CHECK (Status IN ('Available','Occupied','Maintenance','Inactive')),
    IsActive     BIT NOT NULL DEFAULT (1),
    CreatedAt    DATETIME2 NOT NULL DEFAULT (SYSUTCDATETIME()),
    UpdatedAt    DATETIME2 NULL,
    CONSTRAINT FK_Rooms_Hotels FOREIGN KEY (HotelId) REFERENCES dbo.Hotels(HotelId),
    CONSTRAINT FK_Rooms_RoomTypes FOREIGN KEY (RoomTypeId) REFERENCES dbo.RoomTypes(RoomTypeId),
    CONSTRAINT UQ_Rooms_Hotel_RoomNumber UNIQUE (HotelId, RoomNumber)
);
GO
CREATE INDEX IX_Rooms_HotelId ON dbo.Rooms(HotelId);
CREATE INDEX IX_Rooms_RoomTypeId ON dbo.Rooms(RoomTypeId);
CREATE INDEX IX_Rooms_Status ON dbo.Rooms(Status);
GO

/* -------------------------------------------------------------------------
   Guests
   ------------------------------------------------------------------------- */
IF OBJECT_ID('dbo.Guests', 'U') IS NOT NULL DROP TABLE dbo.Guests;
GO
CREATE TABLE dbo.Guests (
    GuestId        INT IDENTITY(1,1) PRIMARY KEY,
    FirstName      NVARCHAR(100) NOT NULL,
    LastName       NVARCHAR(100) NOT NULL,
    Email          NVARCHAR(150) NULL,
    Phone          NVARCHAR(30)  NULL,
    IdProofType    NVARCHAR(50)  NULL,
    IdProofNumber  NVARCHAR(50)  NULL,
    Address        NVARCHAR(250) NULL,
    IsActive       BIT NOT NULL DEFAULT (1),
    CreatedAt      DATETIME2 NOT NULL DEFAULT (SYSUTCDATETIME()),
    UpdatedAt      DATETIME2 NULL
);
GO
CREATE INDEX IX_Guests_Email ON dbo.Guests(Email);
CREATE INDEX IX_Guests_Phone ON dbo.Guests(Phone);
GO

/* -------------------------------------------------------------------------
   Bookings
   ------------------------------------------------------------------------- */
IF OBJECT_ID('dbo.Bookings', 'U') IS NOT NULL DROP TABLE dbo.Bookings;
GO
CREATE TABLE dbo.Bookings (
    BookingId       INT IDENTITY(1,1) PRIMARY KEY,
    BookingNumber   NVARCHAR(30) NOT NULL UNIQUE,
    GuestId         INT NOT NULL,
    HotelId         INT NOT NULL,
    CheckInDate     DATE NOT NULL,
    CheckOutDate    DATE NOT NULL,
    ActualCheckIn   DATETIME2 NULL,
    ActualCheckOut  DATETIME2 NULL,
    Status          NVARCHAR(20) NOT NULL DEFAULT ('Confirmed')
                    CHECK (Status IN ('Pending','Confirmed','CheckedIn','CheckedOut','Cancelled')),
    TotalAmount     DECIMAL(12,2) NOT NULL DEFAULT (0),
    Notes           NVARCHAR(500) NULL,
    CreatedBy       INT NULL,
    CreatedAt       DATETIME2 NOT NULL DEFAULT (SYSUTCDATETIME()),
    UpdatedAt       DATETIME2 NULL,
    CONSTRAINT FK_Bookings_Guests FOREIGN KEY (GuestId) REFERENCES dbo.Guests(GuestId),
    CONSTRAINT FK_Bookings_Hotels FOREIGN KEY (HotelId) REFERENCES dbo.Hotels(HotelId),
    CONSTRAINT FK_Bookings_Users FOREIGN KEY (CreatedBy) REFERENCES dbo.Users(UserId),
    CONSTRAINT CK_Bookings_Dates CHECK (CheckOutDate > CheckInDate)
);
GO
CREATE INDEX IX_Bookings_GuestId ON dbo.Bookings(GuestId);
CREATE INDEX IX_Bookings_HotelId ON dbo.Bookings(HotelId);
CREATE INDEX IX_Bookings_Status ON dbo.Bookings(Status);
CREATE INDEX IX_Bookings_Dates ON dbo.Bookings(CheckInDate, CheckOutDate);
GO

/* -------------------------------------------------------------------------
   BookingDetails (one row per room in a booking)
   ------------------------------------------------------------------------- */
IF OBJECT_ID('dbo.BookingDetails', 'U') IS NOT NULL DROP TABLE dbo.BookingDetails;
GO
CREATE TABLE dbo.BookingDetails (
    BookingDetailId  INT IDENTITY(1,1) PRIMARY KEY,
    BookingId        INT NOT NULL,
    RoomId           INT NOT NULL,
    RatePerNight     DECIMAL(10,2) NOT NULL CHECK (RatePerNight >= 0),
    Nights           INT NOT NULL CHECK (Nights > 0),
    Amount           AS (RatePerNight * Nights) PERSISTED,
    GuestsCount      INT NOT NULL DEFAULT (1) CHECK (GuestsCount > 0),
    CONSTRAINT FK_BookingDetails_Bookings FOREIGN KEY (BookingId) REFERENCES dbo.Bookings(BookingId),
    CONSTRAINT FK_BookingDetails_Rooms FOREIGN KEY (RoomId) REFERENCES dbo.Rooms(RoomId)
);
GO
CREATE INDEX IX_BookingDetails_BookingId ON dbo.BookingDetails(BookingId);
CREATE INDEX IX_BookingDetails_RoomId ON dbo.BookingDetails(RoomId);
GO

/* -------------------------------------------------------------------------
   AuditLog
   ------------------------------------------------------------------------- */
IF OBJECT_ID('dbo.AuditLog', 'U') IS NOT NULL DROP TABLE dbo.AuditLog;
GO
CREATE TABLE dbo.AuditLog (
    AuditId     INT IDENTITY(1,1) PRIMARY KEY,
    TableName   NVARCHAR(100) NOT NULL,
    RecordId    INT NOT NULL,
    Action      NVARCHAR(20) NOT NULL CHECK (Action IN ('INSERT','UPDATE','DELETE')),
    OldValues   NVARCHAR(MAX) NULL,
    NewValues   NVARCHAR(MAX) NULL,
    ChangedBy   INT NULL,
    ChangedAt   DATETIME2 NOT NULL DEFAULT (SYSUTCDATETIME())
);
GO
CREATE INDEX IX_AuditLog_Table_Record ON dbo.AuditLog(TableName, RecordId);
GO
