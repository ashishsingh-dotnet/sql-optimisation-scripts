-- duplicates-and-window-functions.sql
-- SQL Server examples using a generic Employees / Orders sample schema.
-- Assumes tables shaped roughly like:
--   Employees (EmployeeId, FullName, Email, DepartmentId, Salary, HireDate)
--   Orders    (OrderId, CustomerId, OrderDate, TotalAmount)
-- These are read-only queries: they report problems and rankings without
-- changing any data. Adapt the table and column names to your own schema.

-- 1) Find duplicate email addresses.
-- GROUP BY collapses rows that share an email; HAVING keeps only the
-- groups with more than one row, which are the duplicates to investigate.
SELECT
    Email,
    COUNT(*) AS RowCount
FROM dbo.Employees
WHERE Email IS NOT NULL
GROUP BY Email
HAVING COUNT(*) > 1
ORDER BY RowCount DESC, Email;

-- 2) Show every row involved in a duplicate, newest first.
-- ROW_NUMBER() numbers the rows inside each email group, so rn = 1 is the
-- most recently hired record and rn > 1 marks the older copies. Review
-- these rows before deciding which one to keep; do not delete blindly,
-- because other tables may reference the older EmployeeId values.
WITH RankedEmployees AS (
    SELECT
        EmployeeId,
        FullName,
        Email,
        HireDate,
        ROW_NUMBER() OVER (
            PARTITION BY Email
            ORDER BY HireDate DESC, EmployeeId DESC
        ) AS rn
    FROM dbo.Employees
    WHERE Email IS NOT NULL
)
SELECT EmployeeId, FullName, Email, HireDate, rn
FROM RankedEmployees
WHERE Email IN (
    SELECT Email
    FROM RankedEmployees
    GROUP BY Email
    HAVING COUNT(*) > 1
)
ORDER BY Email, rn;

-- 3) Rank employees by salary within each department.
-- RANK() gives tied salaries the same rank and then skips numbers,
-- while DENSE_RANK() gives ties the same rank without skipping.
SELECT
    DepartmentId,
    EmployeeId,
    FullName,
    Salary,
    RANK()       OVER (PARTITION BY DepartmentId ORDER BY Salary DESC) AS SalaryRank,
    DENSE_RANK() OVER (PARTITION BY DepartmentId ORDER BY Salary DESC) AS SalaryDenseRank
FROM dbo.Employees
ORDER BY DepartmentId, SalaryRank, FullName;

-- 4) Top 3 earners per department.
-- Window functions cannot be filtered in the same WHERE clause, so the
-- ranking is computed in a CTE first and filtered in the outer query.
WITH Ranked AS (
    SELECT
        DepartmentId,
        EmployeeId,
        FullName,
        Salary,
        ROW_NUMBER() OVER (
            PARTITION BY DepartmentId
            ORDER BY Salary DESC, EmployeeId
        ) AS rn
    FROM dbo.Employees
)
SELECT DepartmentId, EmployeeId, FullName, Salary
FROM Ranked
WHERE rn <= 3
ORDER BY DepartmentId, Salary DESC;

-- 5) Running total of order amounts per customer.
-- SUM() OVER (...) accumulates within each customer in date order.
-- The explicit ROWS frame makes the result deterministic even when two
-- orders share the same OrderDate; OrderId breaks the tie.
SELECT
    CustomerId,
    OrderId,
    OrderDate,
    TotalAmount,
    SUM(TotalAmount) OVER (
        PARTITION BY CustomerId
        ORDER BY OrderDate, OrderId
        ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
    ) AS RunningTotal
FROM dbo.Orders
ORDER BY CustomerId, OrderDate, OrderId;

-- Tip: for queries 1 and 2, an index on Employees (Email) that includes
-- HireDate helps SQL Server find the duplicate groups without scanning
-- and sorting the whole table. Check the actual execution plan before
-- adding indexes, and weigh the benefit against the cost on writes.
