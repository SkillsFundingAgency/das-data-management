CREATE PROCEDURE [Mgmt].[GenerateArchiveQueries]
(
      @RunId INT
    , @RuleId VARCHAR(100)
)
AS

-- =======================================================
-- Author: Harish
-- Create Date: 30/11/2026
-- Description: Generate Archive and Count Queries
-- =======================================================

BEGIN TRY

    SET NOCOUNT ON;

    DECLARE @LogID INT;

    /* Start Logging Execution */

    INSERT INTO Mgmt.Log_Execution_Results
    (
          RunId
        , StepNo
        , StoredProcedureName
        , StartDateTime
        , Execution_Status
    )
    SELECT
          @RunId
        , 'Step-1'
        , 'GenerateArchiveQueries'
        , GETDATE()
        , 0;

    SELECT @LogID = MAX(LogId)
    FROM Mgmt.Log_Execution_Results
    WHERE StoredProcedureName = 'GenerateArchiveQueries'
      AND RunId = @RunId;

    DECLARE
          @SchemaName VARCHAR(128)
        , @TableName VARCHAR(128)
        , @ArchiveColumn VARCHAR(128)
        , @ArchiveBeforeDate DATETIME
        , @ArchiveQuery NVARCHAR(MAX)
        , @CountQuery NVARCHAR(MAX)
        , @DeleteQuery NVARCHAR(MAX)

    SELECT
          @SchemaName = SchemaName
        , @TableName = TableName
        , @ArchiveColumn = ArchiveColumn
        , @ArchiveBeforeDate = ArchiveBeforeDate
    FROM Mgmt.ArchiveRule
    WHERE RuleId = @RuleId;

    SET @ArchiveQuery =
        'SELECT * FROM '
        + QUOTENAME(@SchemaName) + '.'
        + QUOTENAME(@TableName)
        + ' WHERE '
        + QUOTENAME(@ArchiveColumn)
        + ' < '''
        + CONVERT(VARCHAR(23), @ArchiveBeforeDate, 121)
        + '''';

    SET @CountQuery =
        'SELECT
    COUNT(*) AS [RowCount],
    MIN(' + QUOTENAME(@ArchiveColumn) + ') AS [MinArchiveDate],
    MAX(' + QUOTENAME(@ArchiveColumn) + ') AS [MaxArchiveDate]
    FROM '
        + QUOTENAME(@SchemaName) + '.'
        + QUOTENAME(@TableName)
        + ' WHERE '
        + QUOTENAME(@ArchiveColumn)
        + ' < '''
        + CONVERT(VARCHAR(23), @ArchiveBeforeDate, 121)
        + '''';
    SET @DeleteQuery =
    'DELETE FROM '
    + QUOTENAME(@SchemaName) + '.'
    + QUOTENAME(@TableName)
    + ' WHERE '
    + QUOTENAME(@ArchiveColumn)
    + ' < '''
    + CONVERT(VARCHAR(23), @ArchiveBeforeDate, 121)
    + '''';

    SELECT

         @ArchiveQuery AS ArchiveQuery
        , @CountQuery AS CountQuery
        , @DeleteQuery AS DeleteQuery;
    /* Update Log Execution Results as Success */

    UPDATE Mgmt.Log_Execution_Results
    SET
          Execution_Status = 1
        , EndDateTime = GETDATE()
        , FullJobStatus = 'Pending'
    WHERE LogId = @LogID
      AND RunId = @RunId;

END TRY

BEGIN CATCH

    DECLARE @ErrorId INT;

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
        , 'GenerateArchiveQueries'
        , ERROR_MESSAGE()
        , GETDATE()
        , @RunId;

    SELECT @ErrorId = MAX(ErrorId)
    FROM Mgmt.Log_Error_Details;

    UPDATE Mgmt.Log_Execution_Results
    SET
          Execution_Status = 0
        , EndDateTime = GETDATE()
        , ErrorId = @ErrorId
    WHERE LogId = @LogID
      AND RunId = @RunId;

    THROW;

END CATCH;
GO