/* =========================================================================
   04_sp_bookings_reports.sql - Booking lifecycle + reporting procedures
   ========================================================================= */
USE HotelBookingDB;
GO

/* -------------------------------------------------------------------------
   TYPE for passing a list of rooms into sp_Booking_Create
   ------------------------------------------------------------------------- */
IF TYPE_ID('dbo.RoomSelectionTVP') IS NOT NULL
    DROP TYPE dbo.RoomSelectionTVP;
GO
CREATE TYPE dbo.RoomSelectionTVP AS TABLE
(
    RoomId       INT NOT NULL,
    RatePerNight DECIMAL(10,2) NOT NULL,
    GuestsCount  INT NOT NULL DEFAULT (1)
);
GO

/* -------------------------------------------------------------------------
   sp_Booking_Create
   - Validates dates
   - Validates each room belongs to the hotel and isn't already booked
     for an overlapping date range (row-level locking via UPDLOCK/HOLDLOCK
     to prevent race conditions between concurrent bookings)
   - Validates room capacity vs guests count
   - Auto-generates a booking number: BKG-YYYYMMDD-#####
   - Inserts Booking + BookingDetails rows in a transaction
   ------------------------------------------------------------------------- */
CREATE OR ALTER PROCEDURE dbo.sp_Booking_Create
    @GuestId        INT,
    @HotelId        INT,
    @CheckInDate    DATE,
    @CheckOutDate   DATE,
    @CreatedBy      INT = NULL,
    @Notes          NVARCHAR(500) = NULL,
    @Rooms          dbo.RoomSelectionTVP READONLY
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF @CheckOutDate <= @CheckInDate
    BEGIN
        RAISERROR('CheckOutDate must be after CheckInDate.', 16, 1);
        RETURN;
    END

    IF NOT EXISTS (SELECT 1 FROM @Rooms)
    BEGIN
        RAISERROR('At least one room must be selected.', 16, 1);
        RETURN;
    END

    IF NOT EXISTS (SELECT 1 FROM dbo.Guests WHERE GuestId = @GuestId)
    BEGIN
        RAISERROR('Guest not found.', 16, 1);
        RETURN;
    END

    IF NOT EXISTS (SELECT 1 FROM dbo.Hotels WHERE HotelId = @HotelId)
    BEGIN
        RAISERROR('Hotel not found.', 16, 1);
        RETURN;
    END

    DECLARE @Nights INT = DATEDIFF(DAY, @CheckInDate, @CheckOutDate);

    BEGIN TRANSACTION;

    BEGIN TRY
        -- Lock candidate rooms to prevent concurrent double-booking
        DECLARE @LockedRooms TABLE (RoomId INT PRIMARY KEY);
        INSERT INTO @LockedRooms (RoomId)
        SELECT r.RoomId
        FROM dbo.Rooms r WITH (UPDLOCK, HOLDLOCK)
        JOIN @Rooms sel ON sel.RoomId = r.RoomId
        WHERE r.HotelId = @HotelId;

        IF (SELECT COUNT(*) FROM @LockedRooms) <> (SELECT COUNT(*) FROM @Rooms)
        BEGIN
            RAISERROR('One or more selected rooms do not belong to this hotel.', 16, 1);
            ROLLBACK TRANSACTION;
            RETURN;
        END

        -- Capacity check
        IF EXISTS (
            SELECT 1
            FROM @Rooms sel
            JOIN dbo.Rooms r ON r.RoomId = sel.RoomId
            JOIN dbo.RoomTypes rt ON rt.RoomTypeId = r.RoomTypeId
            WHERE sel.GuestsCount > rt.MaxOccupancy
        )
        BEGIN
            RAISERROR('Guest count exceeds room capacity for one or more selected rooms.', 16, 1);
            ROLLBACK TRANSACTION;
            RETURN;
        END

        -- Overlap check (business rule: no overlapping bookings for a room)
        IF EXISTS (
            SELECT 1
            FROM @Rooms sel
            JOIN dbo.BookingDetails bd ON bd.RoomId = sel.RoomId
            JOIN dbo.Bookings b ON b.BookingId = bd.BookingId
            WHERE b.Status IN ('Pending','Confirmed','CheckedIn')
              AND b.CheckInDate < @CheckOutDate
              AND b.CheckOutDate > @CheckInDate
        )
        BEGIN
            RAISERROR('One or more selected rooms are already booked for the requested dates.', 16, 1);
            ROLLBACK TRANSACTION;
            RETURN;
        END

        -- Auto-generate booking number: BKG-YYYYMMDD-#####
        DECLARE @DatePart NVARCHAR(8) = FORMAT(SYSUTCDATETIME(), 'yyyyMMdd');
        DECLARE @NextSeq INT;
        SELECT @NextSeq = ISNULL(MAX(TRY_CAST(RIGHT(BookingNumber, 5) AS INT)), 0) + 1
        FROM dbo.Bookings
        WHERE BookingNumber LIKE 'BKG-' + @DatePart + '-%';
        DECLARE @BookingNumber NVARCHAR(30) = 'BKG-' + @DatePart + '-' + RIGHT('00000' + CAST(@NextSeq AS VARCHAR(5)), 5);

        DECLARE @TotalAmount DECIMAL(12,2) = (SELECT SUM(RatePerNight * @Nights) FROM @Rooms);

        DECLARE @BookingIdTable TABLE (BookingId INT);
        INSERT INTO dbo.Bookings (BookingNumber, GuestId, HotelId, CheckInDate, CheckOutDate,
                                   Status, TotalAmount, Notes, CreatedBy)
        OUTPUT inserted.BookingId INTO @BookingIdTable
        VALUES (@BookingNumber, @GuestId, @HotelId, @CheckInDate, @CheckOutDate,
                'Confirmed', @TotalAmount, @Notes, @CreatedBy);

        DECLARE @BookingId INT = (SELECT TOP 1 BookingId FROM @BookingIdTable);

        INSERT INTO dbo.BookingDetails (BookingId, RoomId, RatePerNight, Nights, GuestsCount)
        SELECT @BookingId, RoomId, RatePerNight, @Nights, GuestsCount
        FROM @Rooms;

        UPDATE r
        SET r.Status = 'Occupied', r.UpdatedAt = SYSUTCDATETIME()
        FROM dbo.Rooms r
        JOIN @Rooms sel ON sel.RoomId = r.RoomId
        WHERE @CheckInDate <= CAST(SYSUTCDATETIME() AS DATE);

        COMMIT TRANSACTION;

        SELECT @BookingId AS BookingId, @BookingNumber AS BookingNumber, @TotalAmount AS TotalAmount;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END
GO

/* -------------------------------------------------------------------------
   sp_Booking_Cancel
   ------------------------------------------------------------------------- */
CREATE OR ALTER PROCEDURE dbo.sp_Booking_Cancel
    @BookingId INT,
    @CancelledBy INT = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Status NVARCHAR(20) = (SELECT Status FROM dbo.Bookings WHERE BookingId = @BookingId);
    IF @Status IS NULL
    BEGIN
        RAISERROR('Booking not found.', 16, 1);
        RETURN;
    END
    IF @Status IN ('CheckedOut','Cancelled')
    BEGIN
        RAISERROR('Booking cannot be cancelled from its current status.', 16, 1);
        RETURN;
    END

    BEGIN TRANSACTION;
    BEGIN TRY
        UPDATE dbo.Bookings
        SET Status = 'Cancelled', UpdatedAt = SYSUTCDATETIME()
        WHERE BookingId = @BookingId;

        UPDATE r
        SET r.Status = 'Available', r.UpdatedAt = SYSUTCDATETIME()
        FROM dbo.Rooms r
        JOIN dbo.BookingDetails bd ON bd.RoomId = r.RoomId
        WHERE bd.BookingId = @BookingId AND r.Status = 'Occupied';

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END
GO

/* -------------------------------------------------------------------------
   sp_Booking_CheckIn
   ------------------------------------------------------------------------- */
CREATE OR ALTER PROCEDURE dbo.sp_Booking_CheckIn
    @BookingId INT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Status NVARCHAR(20) = (SELECT Status FROM dbo.Bookings WHERE BookingId = @BookingId);
    IF @Status IS NULL
    BEGIN
        RAISERROR('Booking not found.', 16, 1);
        RETURN;
    END
    IF @Status NOT IN ('Confirmed','Pending')
    BEGIN
        RAISERROR('Only a confirmed or pending booking can be checked in.', 16, 1);
        RETURN;
    END

    BEGIN TRANSACTION;
    BEGIN TRY
        UPDATE dbo.Bookings
        SET Status = 'CheckedIn', ActualCheckIn = SYSUTCDATETIME(), UpdatedAt = SYSUTCDATETIME()
        WHERE BookingId = @BookingId;

        UPDATE r
        SET r.Status = 'Occupied', r.UpdatedAt = SYSUTCDATETIME()
        FROM dbo.Rooms r
        JOIN dbo.BookingDetails bd ON bd.RoomId = r.RoomId
        WHERE bd.BookingId = @BookingId;

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END
GO

/* -------------------------------------------------------------------------
   sp_Booking_CheckOut
   ------------------------------------------------------------------------- */
CREATE OR ALTER PROCEDURE dbo.sp_Booking_CheckOut
    @BookingId INT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Status NVARCHAR(20) = (SELECT Status FROM dbo.Bookings WHERE BookingId = @BookingId);
    IF @Status IS NULL
    BEGIN
        RAISERROR('Booking not found.', 16, 1);
        RETURN;
    END
    IF @Status <> 'CheckedIn'
    BEGIN
        RAISERROR('Only a checked-in booking can be checked out.', 16, 1);
        RETURN;
    END

    BEGIN TRANSACTION;
    BEGIN TRY
        UPDATE dbo.Bookings
        SET Status = 'CheckedOut', ActualCheckOut = SYSUTCDATETIME(), UpdatedAt = SYSUTCDATETIME()
        WHERE BookingId = @BookingId;

        UPDATE r
        SET r.Status = 'Available', r.UpdatedAt = SYSUTCDATETIME()
        FROM dbo.Rooms r
        JOIN dbo.BookingDetails bd ON bd.RoomId = r.RoomId
        WHERE bd.BookingId = @BookingId;

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END
GO

/* -------------------------------------------------------------------------
   sp_Booking_GetById  (header + room lines)
   ------------------------------------------------------------------------- */
CREATE OR ALTER PROCEDURE dbo.sp_Booking_GetById
    @BookingId INT
AS
BEGIN
    SET NOCOUNT ON;
    SELECT b.*, g.FirstName, g.LastName, g.Email AS GuestEmail, g.Phone AS GuestPhone,
           h.HotelName
    FROM dbo.Bookings b
    JOIN dbo.Guests g ON g.GuestId = b.GuestId
    JOIN dbo.Hotels h ON h.HotelId = b.HotelId
    WHERE b.BookingId = @BookingId;

    SELECT bd.BookingDetailId, bd.RoomId, r.RoomNumber, rt.TypeName,
           bd.RatePerNight, bd.Nights, bd.Amount, bd.GuestsCount
    FROM dbo.BookingDetails bd
    JOIN dbo.Rooms r ON r.RoomId = bd.RoomId
    JOIN dbo.RoomTypes rt ON rt.RoomTypeId = r.RoomTypeId
    WHERE bd.BookingId = @BookingId;
END
GO

/* -------------------------------------------------------------------------
   sp_Booking_List  (filters + pagination)
   ------------------------------------------------------------------------- */
CREATE OR ALTER PROCEDURE dbo.sp_Booking_List
    @HotelId       INT = NULL,
    @GuestId       INT = NULL,
    @Status        NVARCHAR(20) = NULL,
    @FromDate      DATE = NULL,
    @ToDate        DATE = NULL,
    @PageNumber    INT = 1,
    @PageSize      INT = 20
AS
BEGIN
    SET NOCOUNT ON;
    SELECT b.*, g.FirstName, g.LastName, h.HotelName, COUNT(*) OVER() AS TotalCount
    FROM dbo.Bookings b
    JOIN dbo.Guests g ON g.GuestId = b.GuestId
    JOIN dbo.Hotels h ON h.HotelId = b.HotelId
    WHERE (@HotelId IS NULL OR b.HotelId = @HotelId)
      AND (@GuestId IS NULL OR b.GuestId = @GuestId)
      AND (@Status IS NULL OR b.Status = @Status)
      AND (@FromDate IS NULL OR b.CheckInDate >= @FromDate)
      AND (@ToDate IS NULL OR b.CheckOutDate <= @ToDate)
    ORDER BY b.CreatedAt DESC
    OFFSET (@PageNumber - 1) * @PageSize ROWS FETCH NEXT @PageSize ROWS ONLY;
END
GO

/* -------------------------------------------------------------------------
   sp_Booking_History  (per guest)
   ------------------------------------------------------------------------- */
CREATE OR ALTER PROCEDURE dbo.sp_Booking_History
    @GuestId INT
AS
BEGIN
    SET NOCOUNT ON;
    SELECT b.BookingId, b.BookingNumber, b.CheckInDate, b.CheckOutDate,
           b.ActualCheckIn, b.ActualCheckOut, b.Status, b.TotalAmount,
           h.HotelName
    FROM dbo.Bookings b
    JOIN dbo.Hotels h ON h.HotelId = b.HotelId
    WHERE b.GuestId = @GuestId
    ORDER BY b.CheckInDate DESC;
END
GO

/* =========================================================================
   REPORTS
   ========================================================================= */

/* Booking report: bookings within a date range, optionally by hotel/status */
CREATE OR ALTER PROCEDURE dbo.sp_Report_Bookings
    @FromDate  DATE,
    @ToDate    DATE,
    @HotelId   INT = NULL,
    @Status    NVARCHAR(20) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SELECT b.BookingId, b.BookingNumber, h.HotelName, g.FirstName, g.LastName,
           b.CheckInDate, b.CheckOutDate, b.Status, b.TotalAmount, b.CreatedAt
    FROM dbo.Bookings b
    JOIN dbo.Hotels h ON h.HotelId = b.HotelId
    JOIN dbo.Guests g ON g.GuestId = b.GuestId
    WHERE b.CheckInDate >= @FromDate AND b.CheckInDate <= @ToDate
      AND (@HotelId IS NULL OR b.HotelId = @HotelId)
      AND (@Status IS NULL OR b.Status = @Status)
    ORDER BY b.CheckInDate;
END
GO

/* Occupancy report: % of rooms occupied per hotel for a given date */
CREATE OR ALTER PROCEDURE dbo.sp_Report_Occupancy
    @AsOfDate  DATE,
    @HotelId   INT = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SELECT h.HotelId, h.HotelName,
           COUNT(r.RoomId) AS TotalRooms,
           SUM(CASE WHEN EXISTS (
                SELECT 1 FROM dbo.BookingDetails bd
                JOIN dbo.Bookings b ON b.BookingId = bd.BookingId
                WHERE bd.RoomId = r.RoomId
                  AND b.Status IN ('Confirmed','CheckedIn')
                  AND b.CheckInDate <= @AsOfDate AND b.CheckOutDate > @AsOfDate
           ) THEN 1 ELSE 0 END) AS OccupiedRooms,
           CAST(100.0 * SUM(CASE WHEN EXISTS (
                SELECT 1 FROM dbo.BookingDetails bd
                JOIN dbo.Bookings b ON b.BookingId = bd.BookingId
                WHERE bd.RoomId = r.RoomId
                  AND b.Status IN ('Confirmed','CheckedIn')
                  AND b.CheckInDate <= @AsOfDate AND b.CheckOutDate > @AsOfDate
           ) THEN 1 ELSE 0 END) / NULLIF(COUNT(r.RoomId), 0) AS DECIMAL(5,2)) AS OccupancyPercent
    FROM dbo.Hotels h
    JOIN dbo.Rooms r ON r.HotelId = h.HotelId AND r.IsActive = 1
    WHERE (@HotelId IS NULL OR h.HotelId = @HotelId)
    GROUP BY h.HotelId, h.HotelName;
END
GO

/* Guest report: guest activity summary */
CREATE OR ALTER PROCEDURE dbo.sp_Report_Guests
    @FromDate DATE = NULL,
    @ToDate   DATE = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SELECT g.GuestId, g.FirstName, g.LastName, g.Email, g.Phone,
           COUNT(b.BookingId) AS TotalBookings,
           SUM(CASE WHEN b.Status = 'Cancelled' THEN 1 ELSE 0 END) AS CancelledBookings,
           SUM(CASE WHEN b.Status <> 'Cancelled' THEN b.TotalAmount ELSE 0 END) AS TotalSpend,
           MAX(b.CheckInDate) AS LastCheckInDate
    FROM dbo.Guests g
    LEFT JOIN dbo.Bookings b ON b.GuestId = g.GuestId
        AND (@FromDate IS NULL OR b.CheckInDate >= @FromDate)
        AND (@ToDate IS NULL OR b.CheckInDate <= @ToDate)
    GROUP BY g.GuestId, g.FirstName, g.LastName, g.Email, g.Phone
    ORDER BY TotalSpend DESC;
END
GO

/* Revenue report: revenue by hotel within a date range */
CREATE OR ALTER PROCEDURE dbo.sp_Report_Revenue
    @FromDate  DATE,
    @ToDate    DATE,
    @HotelId   INT = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SELECT h.HotelId, h.HotelName,
           COUNT(DISTINCT b.BookingId) AS TotalBookings,
           SUM(b.TotalAmount) AS TotalRevenue,
           AVG(b.TotalAmount) AS AvgBookingValue
    FROM dbo.Bookings b
    JOIN dbo.Hotels h ON h.HotelId = b.HotelId
    WHERE b.Status IN ('Confirmed','CheckedIn','CheckedOut')
      AND b.CheckInDate >= @FromDate AND b.CheckInDate <= @ToDate
      AND (@HotelId IS NULL OR b.HotelId = @HotelId)
    GROUP BY h.HotelId, h.HotelName
    ORDER BY TotalRevenue DESC;
END
GO

/* Available rooms report - reuses sp_Room_GetAvailable logic across all hotels */
CREATE OR ALTER PROCEDURE dbo.sp_Report_AvailableRooms
    @CheckInDate   DATE,
    @CheckOutDate  DATE,
    @HotelId       INT = NULL
AS
BEGIN
    SET NOCOUNT ON;
    IF @CheckOutDate <= @CheckInDate
    BEGIN
        RAISERROR('CheckOutDate must be after CheckInDate.', 16, 1);
        RETURN;
    END

    SELECT h.HotelName, rt.TypeName, r.RoomNumber, rt.BaseRate, rt.MaxOccupancy
    FROM dbo.Rooms r
    JOIN dbo.RoomTypes rt ON rt.RoomTypeId = r.RoomTypeId
    JOIN dbo.Hotels h ON h.HotelId = r.HotelId
    WHERE r.IsActive = 1
      AND r.Status <> 'Maintenance'
      AND (@HotelId IS NULL OR r.HotelId = @HotelId)
      AND NOT EXISTS (
            SELECT 1
            FROM dbo.BookingDetails bd
            JOIN dbo.Bookings b ON b.BookingId = bd.BookingId
            WHERE bd.RoomId = r.RoomId
              AND b.Status IN ('Pending','Confirmed','CheckedIn')
              AND b.CheckInDate < @CheckOutDate
              AND b.CheckOutDate > @CheckInDate
      )
    ORDER BY h.HotelName, rt.TypeName, r.RoomNumber;
END
GO
