-- SQL Server optimisation sample scripts
-- Original demo code with generic table names. No confidential data.
-- Test in non-production and check the actual execution plan first.

/* 1) Top slow queries by average elapsed time (plan cache) */
SELECT TOP (20)
    qs.execution_count,
    qs.total_elapsed_time / qs.execution_count / 1000 AS avg_elapsed_ms,
    qs.total_logical_reads / qs.execution_count AS avg_logical_reads,
    SUBSTRING(st.text, (qs.statement_start_offset / 2) + 1,
        ((CASE qs.statement_end_offset WHEN -1 THEN DATALENGTH(st.text)
          ELSE qs.statement_end_offset END - qs.statement_start_offset) / 2) + 1) AS query_text
FROM sys.dm_exec_query_stats AS qs
CROSS APPLY sys.dm_exec_sql_text(qs.sql_handle) AS st
ORDER BY avg_elapsed_ms DESC;

/* 2) Missing-index suggestions — review, do not apply blindly */
SELECT TOP (20)
    migs.avg_total_user_cost * migs.avg_user_impact * (migs.user_seeks + migs.user_scans) AS improvement_measure,
    mid.statement AS table_name,
    mid.equality_columns,
    mid.inequality_columns,
    mid.included_columns
FROM sys.dm_db_missing_index_groups AS mig
JOIN sys.dm_db_missing_index_group_stats AS migs
  ON migs.group_handle = mig.index_group_handle
JOIN sys.dm_db_missing_index_details AS mid
  ON mid.index_handle = mig.index_handle
ORDER BY improvement_measure DESC;

/* 3) Sargable predicate: range instead of YEAR(column) */
-- Slow:  WHERE YEAR(CreatedAt) = 2026
SELECT Id, Name, CreatedAt
FROM dbo.Products
WHERE CreatedAt >= '2026-01-01'
  AND CreatedAt <  '2027-01-01';

/* 4) Covering index for the query above */
CREATE NONCLUSTERED INDEX IX_Products_CreatedAt
ON dbo.Products (CreatedAt)
INCLUDE (Name);

/* 5) Efficient pagination */
DECLARE @Page int = 1, @PageSize int = 20;
SELECT Id, Name, Price
FROM dbo.Products
ORDER BY CreatedAt DESC, Id DESC
OFFSET (@Page - 1) * @PageSize ROWS
FETCH NEXT @PageSize ROWS ONLY;

/* 6) Index fragmentation (current database) */
SELECT OBJECT_NAME(ips.object_id) AS table_name,
       i.name AS index_name,
       ips.avg_fragmentation_in_percent,
       ips.page_count
FROM sys.dm_db_index_physical_stats(DB_ID(), NULL, NULL, NULL, 'LIMITED') AS ips
JOIN sys.indexes AS i
  ON i.object_id = ips.object_id AND i.index_id = ips.index_id
WHERE ips.page_count > 1000
ORDER BY ips.avg_fragmentation_in_percent DESC;
