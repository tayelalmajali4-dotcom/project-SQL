SELECT
    p.PatientID,
    p.FirstName,
    p.LastName,
    COUNT(DISTINCT a.DoctorID) AS DoctorCount
FROM Patients p
JOIN Appointments a
    ON p.PatientID = a.PatientID
GROUP BY
    p.PatientID,
    p.FirstName,
    p.LastName
HAVING COUNT(DISTINCT a.DoctorID) > 1;
SELECT TOP 1
    d.DoctorID,
    d.FirstName,
    d.LastName,
    AVG(t.Cost) AS AverageCost
FROM Doctors d
JOIN Appointments a
    ON d.DoctorID = a.DoctorID
JOIN Treatments t
    ON a.AppointmentID = t.AppointmentID
GROUP BY
    d.DoctorID,
    d.FirstName,
    d.LastName
ORDER BY AverageCost DESC;

SELECT
    p.PatientID,
    p.FirstName,
    p.LastName,
    SUM(t.Cost) AS TotalCost
FROM Patients p
JOIN Appointments a
    ON p.PatientID = a.PatientID
JOIN Treatments t
    ON a.AppointmentID = t.AppointmentID
GROUP BY
    p.PatientID,
    p.FirstName,
    p.LastName
HAVING SUM(t.Cost) >
(
    SELECT AVG(PatientTotal)
    FROM
    (
        SELECT
            SUM(t2.Cost) AS PatientTotal
        FROM Appointments a2
        JOIN Treatments t2
            ON a2.AppointmentID = t2.AppointmentID
        GROUP BY a2.PatientID
    ) AS PatientSpending
);


WITH DoctorCounts AS
(
    SELECT
        d.DoctorID,
        d.FirstName,
        d.LastName,
        COUNT(a.AppointmentID) AS AppointmentCount
    FROM Doctors d
    LEFT JOIN Appointments a
        ON d.DoctorID = a.DoctorID
    GROUP BY
        d.DoctorID,
        d.FirstName,
        d.LastName
)
SELECT *
FROM DoctorCounts
WHERE AppointmentCount >
(
    SELECT AVG(CAST(AppointmentCount AS FLOAT))
    FROM DoctorCounts
);

WITH MonthlyAppointments AS
(
    SELECT
        YEAR(AppointmentDate) AS AppointmentYear,
        MONTH(AppointmentDate) AS AppointmentMonth,
        COUNT(*) AS TotalAppointments
    FROM Appointments
    GROUP BY
        YEAR(AppointmentDate),
        MONTH(AppointmentDate)
)
SELECT TOP 1 *
FROM MonthlyAppointments
ORDER BY TotalAppointments DESC;

SELECT
    a.PatientID,
    t.TreatmentID,
    t.TreatmentName,
    t.Cost AS TreatmentCost,
    AVG(t.Cost) OVER (
        PARTITION BY a.PatientID
    ) AS AverageTreatmentCost
FROM Appointments a
JOIN Treatments t
    ON a.AppointmentID = t.AppointmentID;

    SELECT
    PatientID,
    AppointmentDate,
    LAG(AppointmentDate) OVER (
        PARTITION BY PatientID
        ORDER BY AppointmentDate
    ) AS PreviousAppointmentDate
FROM Appointments;

SELECT
    PatientID,
    AppointmentDate,
    LEAD(AppointmentDate) OVER (
        PARTITION BY PatientID
        ORDER BY AppointmentDate
    ) AS NextAppointmentDate
FROM Appointments;

WITH FirstAppointments AS
(
    SELECT
        *,
        ROW_NUMBER() OVER (
            PARTITION BY PatientID
            ORDER BY AppointmentDate
        ) AS RowNum
    FROM Appointments
)
SELECT *
FROM FirstAppointments
WHERE RowNum = 1;

WITH PatientSpending AS
(
    SELECT
        p.PatientID,
        p.FirstName,
        p.LastName,
        COALESCE(SUM(t.Cost), 0) AS TotalSpending
    FROM Patients p
    LEFT JOIN Appointments a
        ON p.PatientID = a.PatientID
    LEFT JOIN Treatments t
        ON a.AppointmentID = t.AppointmentID
    GROUP BY
        p.PatientID,
        p.FirstName,
        p.LastName
)
SELECT
    PatientID,
    FirstName,
    LastName,
    TotalSpending,
    CAST(
        TotalSpending * 100.0 /
        NULLIF(SUM(TotalSpending) OVER(), 0)
        AS DECIMAL(10,2)
    ) AS SpendingPercentage
FROM PatientSpending;

WITH PatientSpending AS
(
    SELECT
        p.PatientID,
        p.FirstName,
        p.LastName,
        COALESCE(SUM(t.Cost), 0) AS TotalSpending
    FROM Patients p
    LEFT JOIN Appointments a
        ON p.PatientID = a.PatientID
    LEFT JOIN Treatments t
        ON a.AppointmentID = t.AppointmentID
    GROUP BY
        p.PatientID,
        p.FirstName,
        p.LastName
)
SELECT
    DENSE_RANK() OVER (
        ORDER BY TotalSpending DESC
    ) AS SpendingRank,
    FirstName,
    LastName,
    TotalSpending,
    CAST(
        TotalSpending * 100.0 /
        NULLIF(SUM(TotalSpending) OVER(), 0)
        AS DECIMAL(10,2)
    ) AS RevenuePercentage
FROM PatientSpending
ORDER BY SpendingRank;

WITH PatientStats AS
(
    SELECT
        p.PatientID,
        p.FirstName,
        p.LastName,
        COUNT(DISTINCT a.AppointmentID) AS TotalVisits,
        COALESCE(SUM(t.Cost), 0) AS TotalSpending
    FROM Patients p
    LEFT JOIN Appointments a
        ON p.PatientID = a.PatientID
    LEFT JOIN Treatments t
        ON a.AppointmentID = t.AppointmentID
    GROUP BY
        p.PatientID,
        p.FirstName,
        p.LastName
)
SELECT *
FROM PatientStats
WHERE TotalVisits >= 3
AND TotalSpending >
(
    SELECT AVG(CAST(TotalSpending AS FLOAT))
    FROM PatientStats
);

WITH DoctorActivity AS
(
    SELECT
        DoctorID,
        COUNT(DISTINCT PatientID) AS NumberOfPatients,
        COUNT(AppointmentID) AS NumberOfAppointments
    FROM Appointments
    GROUP BY DoctorID
),
DoctorRevenue AS
(
    SELECT
        a.DoctorID,
        SUM(t.Cost) AS RevenueGenerated
    FROM Appointments a
    JOIN Treatments t
        ON a.AppointmentID = t.AppointmentID
    GROUP BY a.DoctorID
),
DoctorReport AS
(
    SELECT
        d.DoctorID,
        d.FirstName,
        d.LastName,
        COALESCE(da.NumberOfPatients, 0) AS NumberOfPatients,
        COALESCE(da.NumberOfAppointments, 0) AS NumberOfAppointments,
        COALESCE(dr.RevenueGenerated, 0) AS RevenueGenerated
    FROM Doctors d
    LEFT JOIN DoctorActivity da
        ON d.DoctorID = da.DoctorID
    LEFT JOIN DoctorRevenue dr
        ON d.DoctorID = dr.DoctorID
)
SELECT
    *,
    DENSE_RANK() OVER (
        ORDER BY RevenueGenerated DESC
    ) AS RevenueRank
FROM DoctorReport
ORDER BY RevenueRank;

WITH DoctorRevenue AS
(
    SELECT
        dep.DepartmentID,
        dep.DepartmentName,
        d.DoctorID,
        d.FirstName,
        d.LastName,
        SUM(t.Cost) AS Revenue
    FROM Departments dep
    JOIN Doctors d
        ON dep.DepartmentID = d.DepartmentID
    JOIN Appointments a
        ON d.DoctorID = a.DoctorID
    JOIN Treatments t
        ON a.AppointmentID = t.AppointmentID
    GROUP BY
        dep.DepartmentID,
        dep.DepartmentName,
        d.DoctorID,
        d.FirstName,
        d.LastName
),
RankedDoctors AS
(
    SELECT
        *,
        ROW_NUMBER() OVER (
            PARTITION BY DepartmentID
            ORDER BY Revenue DESC
        ) AS RowNum
    FROM DoctorRevenue
)
SELECT
    DepartmentName,
    FirstName,
    LastName,
    Revenue
FROM RankedDoctors
WHERE RowNum = 1;

WITH PatientVisits AS
(
    SELECT
        PatientID,
        COUNT(*) AS TotalVisits
    FROM Appointments
    GROUP BY PatientID
),
PatientTreatments AS
(
    SELECT
        a.PatientID,
        COUNT(t.TreatmentID) AS TotalTreatments,
        SUM(t.Cost) AS TotalSpending
    FROM Appointments a
    JOIN Treatments t
        ON a.AppointmentID = t.AppointmentID
    GROUP BY a.PatientID
),
PatientPrescriptions AS
(
    SELECT
        a.PatientID,
        COUNT(pr.PrescriptionID) AS TotalPrescriptions
    FROM Appointments a
    JOIN Prescriptions pr
        ON a.AppointmentID = pr.AppointmentID
    GROUP BY a.PatientID
)
SELECT
    p.PatientID,
    p.FirstName,
    p.LastName,
    COALESCE(v.TotalVisits, 0) AS TotalVisits,
    COALESCE(t.TotalTreatments, 0) AS TotalTreatments,
    COALESCE(pr.TotalPrescriptions, 0) AS TotalPrescriptions,
    COALESCE(t.TotalSpending, 0) AS TotalSpending
FROM Patients p
LEFT JOIN PatientVisits v
    ON p.PatientID = v.PatientID
LEFT JOIN PatientTreatments t
    ON p.PatientID = t.PatientID
LEFT JOIN PatientPrescriptions pr
    ON p.PatientID = pr.PatientID;

    SELECT
    (SELECT COUNT(*)
     FROM Patients) AS TotalPatients,

    (SELECT COUNT(*)
     FROM Doctors) AS TotalDoctors,

    (SELECT COUNT(*)
     FROM Appointments) AS TotalAppointments,

    (SELECT COUNT(*)
     FROM Treatments) AS TotalTreatments,

    (SELECT COALESCE(SUM(Cost), 0)
     FROM Treatments) AS TotalRevenue,

    CAST(
        (SELECT COALESCE(SUM(Cost), 0)
         FROM Treatments) * 1.0 /
        NULLIF(
            (SELECT COUNT(*) FROM Patients), 0
        )
        AS DECIMAL(10,2)
    ) AS AverageRevenuePerPatient;

    --tayel almajali