/* =========================================================================
   02_triggers.sql - Audit triggers
   Captures INSERT / UPDATE / DELETE on core tables into dbo.AuditLog.
   ChangedBy is read from SESSION_CONTEXT('UserId'), set by the app layer
   at the start of each request (see app/database.py).
   ========================================================================= */
USE HotelBookingDB;
GO

CREATE OR ALTER TRIGGER trg_Hotels_Audit ON dbo.Hotels
AFTER INSERT, UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @UserId INT = TRY_CAST(SESSION_CONTEXT(N'UserId') AS INT);

    IF EXISTS (SELECT 1 FROM inserted) AND EXISTS (SELECT 1 FROM deleted)
        INSERT INTO dbo.AuditLog (TableName, RecordId, Action, OldValues, NewValues, ChangedBy)
        SELECT 'Hotels', i.HotelId, 'UPDATE',
               (SELECT d.* FOR JSON PATH, WITHOUT_ARRAY_WRAPPER),
               (SELECT i.* FOR JSON PATH, WITHOUT_ARRAY_WRAPPER),
               @UserId
        FROM inserted i JOIN deleted d ON i.HotelId = d.HotelId;
    ELSE IF EXISTS (SELECT 1 FROM inserted)
        INSERT INTO dbo.AuditLog (TableName, RecordId, Action, NewValues, ChangedBy)
        SELECT 'Hotels', i.HotelId, 'INSERT', (SELECT i.* FOR JSON PATH, WITHOUT_ARRAY_WRAPPER), @UserId
        FROM inserted i;
    ELSE
        INSERT INTO dbo.AuditLog (TableName, RecordId, Action, OldValues, ChangedBy)
        SELECT 'Hotels', d.HotelId, 'DELETE', (SELECT d.* FOR JSON PATH, WITHOUT_ARRAY_WRAPPER), @UserId
        FROM deleted d;
END
GO

CREATE OR ALTER TRIGGER trg_Rooms_Audit ON dbo.Rooms
AFTER INSERT, UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @UserId INT = TRY_CAST(SESSION_CONTEXT(N'UserId') AS INT);

    IF EXISTS (SELECT 1 FROM inserted) AND EXISTS (SELECT 1 FROM deleted)
        INSERT INTO dbo.AuditLog (TableName, RecordId, Action, OldValues, NewValues, ChangedBy)
        SELECT 'Rooms', i.RoomId, 'UPDATE',
               (SELECT d.* FOR JSON PATH, WITHOUT_ARRAY_WRAPPER),
               (SELECT i.* FOR JSON PATH, WITHOUT_ARRAY_WRAPPER),
               @UserId
        FROM inserted i JOIN deleted d ON i.RoomId = d.RoomId;
    ELSE IF EXISTS (SELECT 1 FROM inserted)
        INSERT INTO dbo.AuditLog (TableName, RecordId, Action, NewValues, ChangedBy)
        SELECT 'Rooms', i.RoomId, 'INSERT', (SELECT i.* FOR JSON PATH, WITHOUT_ARRAY_WRAPPER), @UserId
        FROM inserted i;
    ELSE
        INSERT INTO dbo.AuditLog (TableName, RecordId, Action, OldValues, ChangedBy)
        SELECT 'Rooms', d.RoomId, 'DELETE', (SELECT d.* FOR JSON PATH, WITHOUT_ARRAY_WRAPPER), @UserId
        FROM deleted d;
END
GO

CREATE OR ALTER TRIGGER trg_Bookings_Audit ON dbo.Bookings
AFTER INSERT, UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @UserId INT = TRY_CAST(SESSION_CONTEXT(N'UserId') AS INT);

    IF EXISTS (SELECT 1 FROM inserted) AND EXISTS (SELECT 1 FROM deleted)
        INSERT INTO dbo.AuditLog (TableName, RecordId, Action, OldValues, NewValues, ChangedBy)
        SELECT 'Bookings', i.BookingId, 'UPDATE',
               (SELECT d.* FOR JSON PATH, WITHOUT_ARRAY_WRAPPER),
               (SELECT i.* FOR JSON PATH, WITHOUT_ARRAY_WRAPPER),
               @UserId
        FROM inserted i JOIN deleted d ON i.BookingId = d.BookingId;
    ELSE IF EXISTS (SELECT 1 FROM inserted)
        INSERT INTO dbo.AuditLog (TableName, RecordId, Action, NewValues, ChangedBy)
        SELECT 'Bookings', i.BookingId, 'INSERT', (SELECT i.* FOR JSON PATH, WITHOUT_ARRAY_WRAPPER), @UserId
        FROM inserted i;
    ELSE
        INSERT INTO dbo.AuditLog (TableName, RecordId, Action, OldValues, ChangedBy)
        SELECT 'Bookings', d.BookingId, 'DELETE', (SELECT d.* FOR JSON PATH, WITHOUT_ARRAY_WRAPPER), @UserId
        FROM deleted d;
END
GO

CREATE OR ALTER TRIGGER trg_Guests_Audit ON dbo.Guests
AFTER INSERT, UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @UserId INT = TRY_CAST(SESSION_CONTEXT(N'UserId') AS INT);

    IF EXISTS (SELECT 1 FROM inserted) AND EXISTS (SELECT 1 FROM deleted)
        INSERT INTO dbo.AuditLog (TableName, RecordId, Action, OldValues, NewValues, ChangedBy)
        SELECT 'Guests', i.GuestId, 'UPDATE',
               (SELECT d.* FOR JSON PATH, WITHOUT_ARRAY_WRAPPER),
               (SELECT i.* FOR JSON PATH, WITHOUT_ARRAY_WRAPPER),
               @UserId
        FROM inserted i JOIN deleted d ON i.GuestId = d.GuestId;
    ELSE IF EXISTS (SELECT 1 FROM inserted)
        INSERT INTO dbo.AuditLog (TableName, RecordId, Action, NewValues, ChangedBy)
        SELECT 'Guests', i.GuestId, 'INSERT', (SELECT i.* FOR JSON PATH, WITHOUT_ARRAY_WRAPPER), @UserId
        FROM inserted i;
    ELSE
        INSERT INTO dbo.AuditLog (TableName, RecordId, Action, OldValues, ChangedBy)
        SELECT 'Guests', d.GuestId, 'DELETE', (SELECT d.* FOR JSON PATH, WITHOUT_ARRAY_WRAPPER), @UserId
        FROM deleted d;
END
GO
