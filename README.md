# SQL Optimisation Scripts

Practical SQL Server (T-SQL) scripts for finding slow queries, adding useful indexes and avoiding common performance traps.

> Original sample scripts with generic table names — no confidential or client data. Always test in a non-production environment first and check the actual execution plan.

## Contents

- [`optimisation.sql`](./optimisation.sql) — runnable sample scripts
- Find top slow queries from the plan cache
- Missing-index suggestions (review before applying)
- Sargable `WHERE` clauses (avoid functions on indexed columns)
- Pagination with `OFFSET / FETCH`
- Index fragmentation check

## Key principles

1. Select only the columns you need — avoid `SELECT *` in production code.
2. Keep predicates sargable: `WHERE CreatedAt >= @From` beats `WHERE YEAR(CreatedAt) = 2026`.
3. Index foreign keys and frequent filter/sort columns; use covering indexes (`INCLUDE`) for hot queries.
4. Measure first: `SET STATISTICS IO, TIME ON;` and compare execution plans before/after.
5. Keep transactions short and avoid row-by-row cursors where a set-based query works.

## Example

```sql
-- Slow: function on the indexed column prevents an index seek
SELECT Id, Name, CreatedAt
FROM dbo.Products
WHERE YEAR(CreatedAt) = 2026;

-- Faster: sargable range predicate
SELECT Id, Name, CreatedAt
FROM dbo.Products
WHERE CreatedAt >= '2026-01-01'
  AND CreatedAt <  '2027-01-01';

-- Supporting covering index
CREATE NONCLUSTERED INDEX IX_Products_CreatedAt
ON dbo.Products (CreatedAt)
INCLUDE (Name);
```

## Author

Ashish Kumar Singh — .NET & React Developer, Greater Noida.
