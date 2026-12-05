-- Settings. Change @truck to test another truck. The crash time defaults to the truck's last tracking entry.
SET @truck = 1721;
SET @crash = (SELECT MAX(t.EventTime) FROM TrackingLog t JOIN Carrier k ON k.DriverID = t.DriverID WHERE k.VehicleID = @truck);
SET @month_start = DATE_FORMAT(CURDATE() - INTERVAL 1 MONTH, '%Y-%m-01');
SET @month_end = DATE_FORMAT(CURDATE(), '%Y-%m-01');

-- Row counts
SELECT 'Customer' AS TableName, COUNT(*) AS RowCount FROM Customer
UNION ALL SELECT 'PackageFacility', COUNT(*) FROM PackageFacility
UNION ALL SELECT 'Carrier', COUNT(*) FROM Carrier
UNION ALL SELECT 'Shipment', COUNT(*) FROM Shipment
UNION ALL SELECT 'Package', COUNT(*) FROM Package
UNION ALL SELECT 'TrackingLog', COUNT(*) FROM TrackingLog;

-- Q1a Customers (senders) who had a package on the truck at the crash
SELECT DISTINCT c.CustomerID, c.CustomerName
FROM TrackingLog t
JOIN Carrier k  ON k.DriverID   = t.DriverID
JOIN Package p  ON p.PackageID  = t.PackageID
JOIN Shipment s ON s.ShipmentID = p.ShipmentID
JOIN Customer c ON c.CustomerID = s.SenderID
WHERE k.VehicleID = @truck
  AND t.EventType <> 'DELIVERED'
  AND t.EventTime = (SELECT MAX(EventTime) FROM TrackingLog WHERE PackageID = t.PackageID AND EventTime <= @crash);

-- Q1b Recipients who had a package on the truck at the crash
SELECT DISTINCT c.CustomerID, c.CustomerName, c.StreetNumber, c.StreetName, c.City
FROM TrackingLog t
JOIN Carrier k  ON k.DriverID   = t.DriverID
JOIN Package p  ON p.PackageID  = t.PackageID
JOIN Shipment s ON s.ShipmentID = p.ShipmentID
JOIN Customer c ON c.CustomerID = s.ReceiverID
WHERE k.VehicleID = @truck
  AND t.EventType <> 'DELIVERED'
  AND t.EventTime = (SELECT MAX(EventTime) FROM TrackingLog WHERE PackageID = t.PackageID AND EventTime <= @crash);

-- Q1c Last successful delivery by the truck before the crash
SELECT t.PackageID, t.EventTime AS DeliveredAt, t.SignedBy
FROM TrackingLog t
JOIN Carrier k ON k.DriverID = t.DriverID
WHERE k.VehicleID = @truck AND t.EventType = 'DELIVERED' AND t.EventTime <= @crash
ORDER BY t.EventTime DESC
LIMIT 1;

-- Q2 Customer who shipped the most packages in the past year
SELECT c.CustomerID, c.CustomerName, COUNT(*) AS Packages
FROM Customer c
JOIN Shipment s ON s.SenderID   = c.CustomerID
JOIN Package p  ON p.ShipmentID = s.ShipmentID
WHERE s.ShipDate >= CURDATE() - INTERVAL 1 YEAR
GROUP BY c.CustomerID, c.CustomerName
ORDER BY Packages DESC
LIMIT 1;

-- Q3 Customer who spent the most on shipping in the past year (prepaid shipments have no payer)
SELECT c.CustomerID, c.CustomerName, SUM(p.Charge) AS TotalSpent
FROM Customer c
JOIN Shipment s ON s.PayerID    = c.CustomerID
JOIN Package p  ON p.ShipmentID = s.ShipmentID
WHERE s.ShipDate >= CURDATE() - INTERVAL 1 YEAR
GROUP BY c.CustomerID, c.CustomerName
ORDER BY TotalSpent DESC
LIMIT 1;

-- Q4 Street with the most customers
SELECT StreetName, City, COUNT(*) AS Customers
FROM Customer
GROUP BY StreetName, City
ORDER BY Customers DESC
LIMIT 1;

-- Q5 Packages not delivered within the promised time (empty DeliveredAt means not delivered yet)
SELECT p.PackageID, s.PromisedTime, d.EventTime AS DeliveredAt
FROM Package p
JOIN Shipment s ON s.ShipmentID = p.ShipmentID
LEFT JOIN TrackingLog d ON d.PackageID = p.PackageID AND d.EventType = 'DELIVERED'
WHERE d.EventTime > s.PromisedTime
   OR (d.EventTime IS NULL AND s.PromisedTime < NOW())
ORDER BY s.PromisedTime;

-- Q6a Simple bill for last month: customer, address, amount owed
SELECT c.CustomerName,
       CONCAT_WS(', ', CONCAT_WS(' ', c.StreetNumber, c.StreetName), c.City) AS Address,
       SUM(p.Charge) AS AmountOwed
FROM Customer c
JOIN Shipment s ON s.PayerID    = c.CustomerID
JOIN Package p  ON p.ShipmentID = s.ShipmentID
WHERE s.PaymentType = 'ACCOUNT' AND s.ShipDate >= @month_start AND s.ShipDate < @month_end
GROUP BY c.CustomerID, c.CustomerName, c.StreetNumber, c.StreetName, c.City;

-- Q6b Bill for last month by type of service
SELECT c.CustomerName, s.ServiceLevel, COUNT(*) AS Packages, SUM(p.Charge) AS Charges
FROM Customer c
JOIN Shipment s ON s.PayerID    = c.CustomerID
JOIN Package p  ON p.ShipmentID = s.ShipmentID
WHERE s.PaymentType = 'ACCOUNT' AND s.ShipDate >= @month_start AND s.ShipDate < @month_end
GROUP BY c.CustomerID, c.CustomerName, s.ServiceLevel
ORDER BY c.CustomerName, s.ServiceLevel;

-- Q6c Itemized bill for last month
SELECT c.CustomerID, c.CustomerName,
       CONCAT_WS(', ', CONCAT_WS(' ', c.StreetNumber, c.StreetName), c.City) AS Address,
       c.AccountNumber, s.ShipDate, s.ShipmentID, p.PackageID, s.ServiceLevel,
       r.CustomerName AS Recipient, p.Charge
FROM Shipment s
JOIN Customer c ON c.CustomerID = s.PayerID
JOIN Customer r ON r.CustomerID = s.ReceiverID
JOIN Package p  ON p.ShipmentID = s.ShipmentID
WHERE s.PaymentType = 'ACCOUNT' AND s.ShipDate >= @month_start AND s.ShipDate < @month_end
ORDER BY c.CustomerID, s.ShipDate, p.PackageID;