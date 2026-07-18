/* =========================================================================
   03_sp_crud.sql - CRUD stored procedures for Hotels, RoomTypes, Rooms,
   Guests and Users. Every one follows the same Insert/Update/Delete/
   GetById/List shape so the API layer can call them uniformly.
   ========================================================================= */
USE HotelBookingDB;
GO

/* ============================== HOTELS ================================= */

CREATE OR ALTER PROCEDURE dbo.sp_Hotel_Insert
    @HotelName    NVARCHAR(150),
    @Address      NVARCHAR(250) = NULL,
    @City         NVARCHAR(100) = NULL,
    @State        NVARCHAR(100) = NULL,
    @Country      NVARCHAR(100) = NULL,
    @PhoneNumber  NVARCHAR(30)  = NULL,
    @Email        NVARCHAR(150) = NULL,
    @StarRating   TINYINT       = NULL
AS
BEGIN
    SET NOCOUNT ON;
    INSERT INTO dbo.Hotels (HotelName, Address, City, State, Country, PhoneNumber, Email, StarRating)
    VALUES (@HotelName, @Address, @City, @State, @Country, @PhoneNumber, @Email, @StarRating);
    SELECT SCOPE_IDENTITY() AS HotelId;
END
GO

CREATE OR ALTER PROCEDURE dbo.sp_Hotel_Update
    @HotelId      INT,
    @HotelName    NVARCHAR(150),
    @Address      NVARCHAR(250) = NULL,
    @City         NVARCHAR(100) = NULL,
    @State        NVARCHAR(100) = NULL,
    @Country      NVARCHAR(100) = NULL,
    @PhoneNumber  NVARCHAR(30)  = NULL,
    @Email        NVARCHAR(150) = NULL,
    @StarRating   TINYINT       = NULL,
    @IsActive     BIT           = NULL
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT EXISTS (SELECT 1 FROM dbo.Hotels WHERE HotelId = @HotelId)
    BEGIN
        RAISERROR('Hotel not found.', 16, 1);
        RETURN;
    END

    UPDATE dbo.Hotels
    SET HotelName = @HotelName,
        Address = @Address,
        City = @City,
        State = @State,
        Country = @Country,
        PhoneNumber = @PhoneNumber,
        Email = @Email,
        StarRating = @StarRating,
        IsActive = COALESCE(@IsActive, IsActive),
        UpdatedAt = SYSUTCDATETIME()
    WHERE HotelId = @HotelId;
END
GO

CREATE OR ALTER PROCEDURE dbo.sp_Hotel_Delete
    @HotelId INT
AS
BEGIN
    SET NOCOUNT ON;
    IF EXISTS (SELECT 1 FROM dbo.RoomTypes WHERE HotelId = @HotelId)
       OR EXISTS (SELECT 1 FROM dbo.Rooms WHERE HotelId = @HotelId)
       OR EXISTS (SELECT 1 FROM dbo.Bookings WHERE HotelId = @HotelId)
    BEGIN
        RAISERROR('Cannot delete hotel: it has related room types, rooms, or bookings. Deactivate it instead.', 16, 1);
        RETURN;
    END
    DELETE FROM dbo.Hotels WHERE HotelId = @HotelId;
END
GO

CREATE OR ALTER PROCEDURE dbo.sp_Hotel_GetById
    @HotelId INT
AS
BEGIN
    SET NOCOUNT ON;
    SELECT * FROM dbo.Hotels WHERE HotelId = @HotelId;
END
GO

CREATE OR ALTER PROCEDURE dbo.sp_Hotel_List
    @SearchTerm  NVARCHAR(150) = NULL,
    @IsActive    BIT = NULL,
    @PageNumber  INT = 1,
    @PageSize    INT = 20
AS
BEGIN
    SET NOCOUNT ON;
    SELECT *, COUNT(*) OVER() AS TotalCount
    FROM dbo.Hotels
    WHERE (@SearchTerm IS NULL OR HotelName LIKE '%' + @SearchTerm + '%' OR City LIKE '%' + @SearchTerm + '%')
      AND (@IsActive IS NULL OR IsActive = @IsActive)
    ORDER BY HotelName
    OFFSET (@PageNumber - 1) * @PageSize ROWS FETCH NEXT @PageSize ROWS ONLY;
END
GO

/* ============================= ROOM TYPES =============================== */

CREATE OR ALTER PROCEDURE dbo.sp_RoomType_Insert
    @HotelId       INT,
    @TypeName      NVARCHAR(100),
    @Description   NVARCHAR(500) = NULL,
    @BaseRate      DECIMAL(10,2),
    @MaxOccupancy  INT
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT EXISTS (SELECT 1 FROM dbo.Hotels WHERE HotelId = @HotelId)
    BEGIN
        RAISERROR('Hotel not found.', 16, 1);
        RETURN;
    END
    INSERT INTO dbo.RoomTypes (HotelId, TypeName, Description, BaseRate, MaxOccupancy)
    VALUES (@HotelId, @TypeName, @Description, @BaseRate, @MaxOccupancy);
    SELECT SCOPE_IDENTITY() AS RoomTypeId;
END
GO

CREATE OR ALTER PROCEDURE dbo.sp_RoomType_Update
    @RoomTypeId    INT,
    @TypeName      NVARCHAR(100),
    @Description   NVARCHAR(500) = NULL,
    @BaseRate      DECIMAL(10,2),
    @MaxOccupancy  INT,
    @IsActive      BIT = NULL
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT EXISTS (SELECT 1 FROM dbo.RoomTypes WHERE RoomTypeId = @RoomTypeId)
    BEGIN
        RAISERROR('Room type not found.', 16, 1);
        RETURN;
    END
    UPDATE dbo.RoomTypes
    SET TypeName = @TypeName,
        Description = @Description,
        BaseRate = @BaseRate,
        MaxOccupancy = @MaxOccupancy,
        IsActive = COALESCE(@IsActive, IsActive),
        UpdatedAt = SYSUTCDATETIME()
    WHERE RoomTypeId = @RoomTypeId;
END
GO

CREATE OR ALTER PROCEDURE dbo.sp_RoomType_Delete
    @RoomTypeId INT
AS
BEGIN
    SET NOCOUNT ON;
    IF EXISTS (SELECT 1 FROM dbo.Rooms WHERE RoomTypeId = @RoomTypeId)
    BEGIN
        RAISERROR('Cannot delete room type: rooms are assigned to it. Deactivate it instead.', 16, 1);
        RETURN;
    END
    DELETE FROM dbo.RoomTypes WHERE RoomTypeId = @RoomTypeId;
END
GO

CREATE OR ALTER PROCEDURE dbo.sp_RoomType_GetById
    @RoomTypeId INT
AS
BEGIN
    SET NOCOUNT ON;
    SELECT * FROM dbo.RoomTypes WHERE RoomTypeId = @RoomTypeId;
END
GO

CREATE OR ALTER PROCEDURE dbo.sp_RoomType_List
    @HotelId     INT = NULL,
    @IsActive    BIT = NULL,
    @PageNumber  INT = 1,
    @PageSize    INT = 20
AS
BEGIN
    SET NOCOUNT ON;
    SELECT *, COUNT(*) OVER() AS TotalCount
    FROM dbo.RoomTypes
    WHERE (@HotelId IS NULL OR HotelId = @HotelId)
      AND (@IsActive IS NULL OR IsActive = @IsActive)
    ORDER BY TypeName
    OFFSET (@PageNumber - 1) * @PageSize ROWS FETCH NEXT @PageSize ROWS ONLY;
END
GO

/* =============================== ROOMS =================================== */

CREATE OR ALTER PROCEDURE dbo.sp_Room_Insert
    @HotelId      INT,
    @RoomTypeId   INT,
    @RoomNumber   NVARCHAR(20),
    @Floor        INT = NULL
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT EXISTS (SELECT 1 FROM dbo.Hotels WHERE HotelId = @HotelId)
    BEGIN
        RAISERROR('Hotel not found.', 16, 1);
        RETURN;
    END
    IF NOT EXISTS (SELECT 1 FROM dbo.RoomTypes WHERE RoomTypeId = @RoomTypeId AND HotelId = @HotelId)
    BEGIN
        RAISERROR('Room type not found for this hotel.', 16, 1);
        RETURN;
    END
    IF EXISTS (SELECT 1 FROM dbo.Rooms WHERE HotelId = @HotelId AND RoomNumber = @RoomNumber)
    BEGIN
        RAISERROR('Room number already exists in this hotel.', 16, 1);
        RETURN;
    END
    INSERT INTO dbo.Rooms (HotelId, RoomTypeId, RoomNumber, Floor)
    VALUES (@HotelId, @RoomTypeId, @RoomNumber, @Floor);
    SELECT SCOPE_IDENTITY() AS RoomId;
END
GO

CREATE OR ALTER PROCEDURE dbo.sp_Room_Update
    @RoomId       INT,
    @RoomTypeId   INT,
    @RoomNumber   NVARCHAR(20),
    @Floor        INT = NULL,
    @Status       NVARCHAR(20) = NULL,
    @IsActive     BIT = NULL
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT EXISTS (SELECT 1 FROM dbo.Rooms WHERE RoomId = @RoomId)
    BEGIN
        RAISERROR('Room not found.', 16, 1);
        RETURN;
    END
    UPDATE dbo.Rooms
    SET RoomTypeId = @RoomTypeId,
        RoomNumber = @RoomNumber,
        Floor = @Floor,
        Status = COALESCE(@Status, Status),
        IsActive = COALESCE(@IsActive, IsActive),
        UpdatedAt = SYSUTCDATETIME()
    WHERE RoomId = @RoomId;
END
GO

CREATE OR ALTER PROCEDURE dbo.sp_Room_Delete
    @RoomId INT
AS
BEGIN
    SET NOCOUNT ON;
    IF EXISTS (SELECT 1 FROM dbo.BookingDetails WHERE RoomId = @RoomId)
    BEGIN
        RAISERROR('Cannot delete room: it has booking history. Set it to Inactive instead.', 16, 1);
        RETURN;
    END
    DELETE FROM dbo.Rooms WHERE RoomId = @RoomId;
END
GO

CREATE OR ALTER PROCEDURE dbo.sp_Room_GetById
    @RoomId INT
AS
BEGIN
    SET NOCOUNT ON;
    SELECT r.*, rt.TypeName, rt.BaseRate, rt.MaxOccupancy, h.HotelName
    FROM dbo.Rooms r
    JOIN dbo.RoomTypes rt ON rt.RoomTypeId = r.RoomTypeId
    JOIN dbo.Hotels h ON h.HotelId = r.HotelId
    WHERE r.RoomId = @RoomId;
END
GO

CREATE OR ALTER PROCEDURE dbo.sp_Room_List
    @HotelId      INT = NULL,
    @RoomTypeId   INT = NULL,
    @Status       NVARCHAR(20) = NULL,
    @IsActive     BIT = NULL,
    @PageNumber   INT = 1,
    @PageSize     INT = 20
AS
BEGIN
    SET NOCOUNT ON;
    SELECT r.*, rt.TypeName, rt.BaseRate, h.HotelName, COUNT(*) OVER() AS TotalCount
    FROM dbo.Rooms r
    JOIN dbo.RoomTypes rt ON rt.RoomTypeId = r.RoomTypeId
    JOIN dbo.Hotels h ON h.HotelId = r.HotelId
    WHERE (@HotelId IS NULL OR r.HotelId = @HotelId)
      AND (@RoomTypeId IS NULL OR r.RoomTypeId = @RoomTypeId)
      AND (@Status IS NULL OR r.Status = @Status)
      AND (@IsActive IS NULL OR r.IsActive = @IsActive)
    ORDER BY r.HotelId, r.RoomNumber
    OFFSET (@PageNumber - 1) * @PageSize ROWS FETCH NEXT @PageSize ROWS ONLY;
END
GO

/* Available rooms for a date range - excludes rooms with an overlapping,
   non-cancelled booking */
CREATE OR ALTER PROCEDURE dbo.sp_Room_GetAvailable
    @HotelId       INT,
    @CheckInDate   DATE,
    @CheckOutDate  DATE,
    @RoomTypeId    INT = NULL
AS
BEGIN
    SET NOCOUNT ON;
    IF @CheckOutDate <= @CheckInDate
    BEGIN
        RAISERROR('CheckOutDate must be after CheckInDate.', 16, 1);
        RETURN;
    END

    SELECT r.RoomId, r.RoomNumber, r.Floor, r.Status, rt.RoomTypeId, rt.TypeName,
           rt.BaseRate, rt.MaxOccupancy, h.HotelName
    FROM dbo.Rooms r
    JOIN dbo.RoomTypes rt ON rt.RoomTypeId = r.RoomTypeId
    JOIN dbo.Hotels h ON h.HotelId = r.HotelId
    WHERE r.HotelId = @HotelId
      AND r.IsActive = 1
      AND r.Status <> 'Maintenance'
      AND (@RoomTypeId IS NULL OR r.RoomTypeId = @RoomTypeId)
      AND NOT EXISTS (
            SELECT 1
            FROM dbo.BookingDetails bd
            JOIN dbo.Bookings b ON b.BookingId = bd.BookingId
            WHERE bd.RoomId = r.RoomId
              AND b.Status IN ('Pending','Confirmed','CheckedIn')
              AND b.CheckInDate < @CheckOutDate
              AND b.CheckOutDate > @CheckInDate
      )
    ORDER BY rt.TypeName, r.RoomNumber;
END
GO

/* ============================== GUESTS ==================================== */

CREATE OR ALTER PROCEDURE dbo.sp_Guest_Insert
    @FirstName      NVARCHAR(100),
    @LastName       NVARCHAR(100),
    @Email          NVARCHAR(150) = NULL,
    @Phone          NVARCHAR(30)  = NULL,
    @IdProofType    NVARCHAR(50)  = NULL,
    @IdProofNumber  NVARCHAR(50)  = NULL,
    @Address        NVARCHAR(250) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    INSERT INTO dbo.Guests (FirstName, LastName, Email, Phone, IdProofType, IdProofNumber, Address)
    VALUES (@FirstName, @LastName, @Email, @Phone, @IdProofType, @IdProofNumber, @Address);
    SELECT SCOPE_IDENTITY() AS GuestId;
END
GO

CREATE OR ALTER PROCEDURE dbo.sp_Guest_Update
    @GuestId        INT,
    @FirstName      NVARCHAR(100),
    @LastName       NVARCHAR(100),
    @Email          NVARCHAR(150) = NULL,
    @Phone          NVARCHAR(30)  = NULL,
    @IdProofType    NVARCHAR(50)  = NULL,
    @IdProofNumber  NVARCHAR(50)  = NULL,
    @Address        NVARCHAR(250) = NULL,
    @IsActive       BIT = NULL
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT EXISTS (SELECT 1 FROM dbo.Guests WHERE GuestId = @GuestId)
    BEGIN
        RAISERROR('Guest not found.', 16, 1);
        RETURN;
    END
    UPDATE dbo.Guests
    SET FirstName = @FirstName,
        LastName = @LastName,
        Email = @Email,
        Phone = @Phone,
        IdProofType = @IdProofType,
        IdProofNumber = @IdProofNumber,
        Address = @Address,
        IsActive = COALESCE(@IsActive, IsActive),
        UpdatedAt = SYSUTCDATETIME()
    WHERE GuestId = @GuestId;
END
GO

CREATE OR ALTER PROCEDURE dbo.sp_Guest_Delete
    @GuestId INT
AS
BEGIN
    SET NOCOUNT ON;
    IF EXISTS (SELECT 1 FROM dbo.Bookings WHERE GuestId = @GuestId)
    BEGIN
        RAISERROR('Cannot delete guest: booking history exists. Deactivate instead.', 16, 1);
        RETURN;
    END
    DELETE FROM dbo.Guests WHERE GuestId = @GuestId;
END
GO

CREATE OR ALTER PROCEDURE dbo.sp_Guest_GetById
    @GuestId INT
AS
BEGIN
    SET NOCOUNT ON;
    SELECT * FROM dbo.Guests WHERE GuestId = @GuestId;
END
GO

CREATE OR ALTER PROCEDURE dbo.sp_Guest_List
    @SearchTerm  NVARCHAR(150) = NULL,
    @IsActive    BIT = NULL,
    @PageNumber  INT = 1,
    @PageSize    INT = 20
AS
BEGIN
    SET NOCOUNT ON;
    SELECT *, COUNT(*) OVER() AS TotalCount
    FROM dbo.Guests
    WHERE (@SearchTerm IS NULL OR FirstName LIKE '%' + @SearchTerm + '%'
                               OR LastName LIKE '%' + @SearchTerm + '%'
                               OR Email LIKE '%' + @SearchTerm + '%'
                               OR Phone LIKE '%' + @SearchTerm + '%')
      AND (@IsActive IS NULL OR IsActive = @IsActive)
    ORDER BY LastName, FirstName
    OFFSET (@PageNumber - 1) * @PageSize ROWS FETCH NEXT @PageSize ROWS ONLY;
END
GO

/* ============================== USERS (AUTH) =============================== */

CREATE OR ALTER PROCEDURE dbo.sp_User_Insert
    @Username      NVARCHAR(50),
    @PasswordHash  NVARCHAR(256),
    @FullName      NVARCHAR(150),
    @Email         NVARCHAR(150) = NULL,
    @RoleName      NVARCHAR(50)
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @RoleId INT = (SELECT RoleId FROM dbo.Roles WHERE RoleName = @RoleName);
    IF @RoleId IS NULL
    BEGIN
        RAISERROR('Invalid role.', 16, 1);
        RETURN;
    END
    IF EXISTS (SELECT 1 FROM dbo.Users WHERE Username = @Username)
    BEGIN
        RAISERROR('Username already exists.', 16, 1);
        RETURN;
    END
    INSERT INTO dbo.Users (Username, PasswordHash, FullName, Email, RoleId)
    VALUES (@Username, @PasswordHash, @FullName, @Email, @RoleId);
    SELECT SCOPE_IDENTITY() AS UserId;
END
GO

CREATE OR ALTER PROCEDURE dbo.sp_User_GetByUsername
    @Username NVARCHAR(50)
AS
BEGIN
    SET NOCOUNT ON;
    SELECT u.UserId, u.Username, u.PasswordHash, u.FullName, u.Email, u.IsActive,
           r.RoleId, r.RoleName
    FROM dbo.Users u
    JOIN dbo.Roles r ON r.RoleId = u.RoleId
    WHERE u.Username = @Username;
END
GO

CREATE OR ALTER PROCEDURE dbo.sp_User_List
    @PageNumber INT = 1,
    @PageSize   INT = 20
AS
BEGIN
    SET NOCOUNT ON;
    SELECT u.UserId, u.Username, u.FullName, u.Email, u.IsActive, u.CreatedAt,
           r.RoleName, COUNT(*) OVER() AS TotalCount
    FROM dbo.Users u
    JOIN dbo.Roles r ON r.RoleId = u.RoleId
    ORDER BY u.Username
    OFFSET (@PageNumber - 1) * @PageSize ROWS FETCH NEXT @PageSize ROWS ONLY;
END
GO
