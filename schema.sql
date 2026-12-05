-- Six tables: Customer, PackageFacility, Carrier, Shipment, Package, TrackingLog.
-- Works on MySQL 8 and MariaDB 10.5 or newer.

CREATE TABLE Customer (
  CustomerID     INT PRIMARY KEY,
  CustomerName   VARCHAR(100) NOT NULL,
  CustomerType   VARCHAR(10)  NOT NULL CHECK (CustomerType IN ('CONTRACT', 'OCCASIONAL')),
  AccountNumber  VARCHAR(20)  UNIQUE,
  StreetNumber   VARCHAR(10),
  StreetName     VARCHAR(100) NOT NULL,
  City           VARCHAR(100) NOT NULL,
  StateCode      VARCHAR(2),
  Zip            VARCHAR(10),
  Country        VARCHAR(50)  NOT NULL DEFAULT 'USA'
);

CREATE TABLE PackageFacility (
  FacilityID     INT PRIMARY KEY,
  FacilityName   VARCHAR(100) NOT NULL,
  LocationType   VARCHAR(20)  NOT NULL CHECK (LocationType IN ('WAREHOUSE', 'AIRPORT', 'STORE')),
  City           VARCHAR(100),
  Country        VARCHAR(100)
);

-- A carrier is a driver or pilot together with the truck or plane they operate.
-- The facility is the one that dispatches the carrier.
CREATE TABLE Carrier (
  DriverID       INT PRIMARY KEY,
  DriverName     VARCHAR(100) NOT NULL,
  LicenseID      VARCHAR(30)  NOT NULL UNIQUE,
  VehicleID      INT          NOT NULL,
  VehicleType    VARCHAR(10)  NOT NULL CHECK (VehicleType IN ('TRUCK', 'PLANE')),
  FacilityID     INT          NOT NULL,
  FOREIGN KEY (FacilityID) REFERENCES PackageFacility(FacilityID)
);

-- One shipment is one drop-off. PayerID is empty when the shipment is prepaid.
CREATE TABLE Shipment (
  ShipmentID     INT PRIMARY KEY,
  SenderID       INT         NOT NULL,
  ReceiverID     INT         NOT NULL,
  PayerID        INT,
  ServiceLevel   VARCHAR(10) NOT NULL CHECK (ServiceLevel IN ('OVERNIGHT', 'TWO_DAY', 'GROUND')),
  PaymentType    VARCHAR(12) NOT NULL CHECK (PaymentType IN ('ACCOUNT', 'CREDIT_CARD', 'PREPAID')),
  ShipDate       DATETIME    NOT NULL,
  PromisedTime   DATETIME    NOT NULL,
  FOREIGN KEY (SenderID)   REFERENCES Customer(CustomerID),
  FOREIGN KEY (ReceiverID) REFERENCES Customer(CustomerID),
  FOREIGN KEY (PayerID)    REFERENCES Customer(CustomerID)
);

-- Customs columns are filled only for international packages.
CREATE TABLE Package (
  PackageID       INT PRIMARY KEY,
  ShipmentID      INT          NOT NULL,
  PackageKind     VARCHAR(10)  NOT NULL CHECK (PackageKind IN ('ENVELOPE', 'SMALL_BOX', 'LARGE_BOX')),
  WeightKg        DECIMAL(7,2) NOT NULL CHECK (WeightKg > 0),
  HazmatClass     VARCHAR(20),
  Charge          DECIMAL(10,2) NOT NULL,
  CustomsContents VARCHAR(200),
  CustomsValue    DECIMAL(12,2),
  FOREIGN KEY (ShipmentID) REFERENCES Shipment(ShipmentID)
);

-- Each row says that from EventTime on, the package is at a facility or with a carrier.
-- DELIVERED rows are signed for. A package's position at a past time is its latest row before that time.
CREATE TABLE TrackingLog (
  TrackingID     INT PRIMARY KEY,
  PackageID      INT         NOT NULL,
  EventTime      DATETIME    NOT NULL,
  EventType      VARCHAR(12) NOT NULL CHECK (EventType IN ('PICKED_UP', 'AT_FACILITY', 'LOADED', 'DELIVERED')),
  FacilityID     INT,
  DriverID       INT,
  SignedBy       VARCHAR(100),
  FOREIGN KEY (PackageID)  REFERENCES Package(PackageID),
  FOREIGN KEY (FacilityID) REFERENCES PackageFacility(FacilityID),
  FOREIGN KEY (DriverID)   REFERENCES Carrier(DriverID)
);

CREATE INDEX ix_shipment_sender ON Shipment (SenderID, ShipDate);
CREATE INDEX ix_shipment_payer  ON Shipment (PayerID, ShipDate);
CREATE INDEX ix_log_package     ON TrackingLog (PackageID, EventTime);
CREATE INDEX ix_log_driver      ON TrackingLog (DriverID, EventTime);
CREATE INDEX ix_customer_street ON Customer (StreetName, City);