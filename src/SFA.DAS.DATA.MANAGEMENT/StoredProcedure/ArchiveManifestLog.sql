CREATE PROCEDURE [Mgmt].[ArchiveManifestLog]
(
      @RunId             INT
    , @RuleId            VARCHAR(100)
    , @RowsExpected      BIGINT = NULL
    , @RowsArchived      BIGINT = NULL
    , @MinBusinessDate   DATETIME = NULL
    , @MaxBusinessDate   DATETIME = NULL
    , @ArchiveLocation   VARCHAR(1000) = NULL
    , @ArchiveStatus     VARCHAR(50) = NULL
    , @ValidationStatus  VARCHAR(50) = NULL
    , @ApprovalStatus    VARCHAR(50) = NULL
    , @DeleteStatus      VARCHAR(50) = NULL
    , @DeleteGate        VARCHAR(50) = NULL
    , @ADFRunId          VARCHAR(100) = NULL
    , @ErrorDetails      NVARCHAR(MAX) = NULL
)
AS

-- =======================================================
-- Author: Harish
-- Create Date: 01/12/2026
-- Description: Insert/Update Archive Manifest
-- =======================================================

BEGIN TRY

    SET NOCOUNT ON;

    IF @@TRANCOUNT = 0
        BEGIN TRANSACTION;

    IF EXISTS
    (
        SELECT 1
        FROM Mgmt.ArchiveManifest
        WHERE RunId = @RunId
          AND RuleId = @RuleId
    )
    BEGIN

        UPDATE Mgmt.ArchiveManifest
        SET
              RowsExpected     = COALESCE(@RowsExpected, RowsExpected)
            , RowsArchived     = COALESCE(@RowsArchived, RowsArchived)
            , MinBusinessDate  = COALESCE(@MinBusinessDate, MinBusinessDate)
            , MaxBusinessDate  = COALESCE(@MaxBusinessDate, MaxBusinessDate)
            , ArchiveLocation  = COALESCE(@ArchiveLocation, ArchiveLocation)
            , ArchiveStatus    = COALESCE(@ArchiveStatus, ArchiveStatus)
            , ValidationStatus = COALESCE(@ValidationStatus, ValidationStatus)
            , ApprovalStatus   = COALESCE(@ApprovalStatus, ApprovalStatus)
            , DeleteStatus     = COALESCE(@DeleteStatus, DeleteStatus)
            , DeleteGate       = COALESCE(@DeleteGate,DeleteGate)
            , ADFRunId         = COALESCE(@ADFRunId, ADFRunId)
            , ErrorDetails     = COALESCE(@ErrorDetails, ErrorDetails)
            , ModifiedDate     = GETDATE()

            , ArchiveStarted =
                CASE
                    WHEN @ArchiveStatus = 'Started'
                         AND ArchiveStarted IS NULL
                    THEN GETDATE()
                    ELSE ArchiveStarted
                END

            , ArchiveCompleted =
                CASE
                    WHEN @ArchiveStatus = 'Completed'
                    THEN GETDATE()
                    ELSE ArchiveCompleted
                END

            , DeleteStarted =
                CASE
                    WHEN @DeleteStatus = 'Started'
                         AND DeleteStarted IS NULL
                    THEN GETDATE()
                    ELSE DeleteStarted
                END

            , DeleteCompleted =
                CASE
                    WHEN @DeleteStatus = 'Completed'
                    THEN GETDATE()
                    ELSE DeleteCompleted
                END

        WHERE RunId = @RunId
          AND RuleId = @RuleId;

    END
    ELSE
    BEGIN

        INSERT INTO Mgmt.ArchiveManifest
        (
              RunId
            , RuleId
            , DatabaseName
            , SchemaName
            , TableName
            , ArchiveColumn
            , ArchiveBeforeDate
            , ArchiveFormat
            , ArchiveLocation
            , RowsExpected
            , RowsArchived
            , MinBusinessDate
            , MaxBusinessDate
            , ArchiveStatus
            , ValidationStatus
            , ApprovalStatus
            , DeleteStatus
            , ADFRunId
            , ErrorDetails
            , ArchiveStarted
            , CreatedDate
        )
        SELECT
              @RunId
            , ar.RuleId
            , ar.DatabaseName
            , ar.SchemaName
            , ar.TableName
            , ar.ArchiveColumn
            , ar.ArchiveBeforeDate
            , ar.ArchiveFormat
            , COALESCE(@ArchiveLocation, ar.ArchiveTarget)
            , @RowsExpected
            , @RowsArchived
            , @MinBusinessDate
            , @MaxBusinessDate
            , COALESCE(@ArchiveStatus,'Created')
            , @ValidationStatus
            , @ApprovalStatus
            , COALESCE(@DeleteStatus,'Pending')
            , @ADFRunId
            , @ErrorDetails
            , CASE
                  WHEN @ArchiveStatus = 'Started'
                  THEN GETDATE()
              END
            , GETDATE()
        FROM Mgmt.ArchiveRule ar
        WHERE ar.RuleId = @RuleId;

    END

    IF @@TRANCOUNT > 0
        COMMIT TRANSACTION;

END TRY

BEGIN CATCH

    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION;

    DECLARE @LoggedErrorId INT;

    INSERT INTO Mgmt.Log_Error_Details
    (
          UserName
        , ErrorNumber
        , ErrorState
        , ErrorSeverity
        , ErrorLine
        , ErrorProcedure
        , ErrorMessage
        , ErrorDateTime
        , RunId
    )
    SELECT
          SUSER_SNAME()
        , ERROR_NUMBER()
        , ERROR_STATE()
        , ERROR_SEVERITY()
        , ERROR_LINE()
        , 'ArchiveManifestLog'
        , ERROR_MESSAGE()
        , GETDATE()
        , @RunId;

    SELECT @LoggedErrorId = SCOPE_IDENTITY();

    UPDATE Mgmt.ArchiveManifest
    SET
          ArchiveStatus = 'Failed'
        , ErrorDetails =
            CONCAT
            (
                'ErrorId: ',
                @LoggedErrorId,
                ' | ',
                ERROR_MESSAGE()
            )
        , ModifiedDate = GETDATE()
    WHERE RunId = @RunId
      AND RuleId = @RuleId;

    THROW;

END CATCH;
GO