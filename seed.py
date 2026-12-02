"""Create the tables and fill them with sample data. Usage: python seed.py"""
import os
import random
from datetime import datetime, timedelta

from db import connect

random.seed(1)
now = datetime.now().replace(microsecond=0)
crash = (now - timedelta(days=3)).replace(hour=14, minute=0, second=0)
hour = timedelta(hours=1)

facilities = [
    (1, "Atlanta Hub", "WAREHOUSE", "Atlanta", "USA"),
    (2, "Decatur Depot", "WAREHOUSE", "Decatur", "USA"),
    (3, "Athens Depot", "WAREHOUSE", "Athens", "USA"),
    (4, "ATL Airport Cargo", "AIRPORT", "Atlanta", "USA"),
]

# Carriers 1 to 10 drive trucks 1716 to 1725 (carrier 6 drives truck 1721). Carrier 11 flies plane 9001.
carriers = [(i, f"Carrier {i}", f"LIC{i}", 1715 + i, "TRUCK", 1 + i % 3) for i in range(1, 11)]
carriers.append((11, "Pilot 11", "LIC11", 9001, "PLANE", 4))
TRUCK_1721, PLANE = 6, 11

streets = [("Peachtree St", "Atlanta", "GA", "30303"), ("Marietta St", "Atlanta", "GA", "30313"),
           ("Main St", "Decatur", "GA", "30030"), ("Broad St", "Athens", "GA", "30601")]
names = ["Northside Apparel", "Delta Parts", "Bluebird Electronics", "Southern Tools", "Magnolia Books",
         "Summit Outfitters", "Ava Brooks", "Liam Carter", "Noah Diaz", "Maya Ellis", "Ethan Foster",
         "Zoe Grant", "Lucas Hayes", "Nina Ingram", "Owen Brooks", "Iris Carter", "Caleb Diaz",
         "Leah Ellis", "Jonah Foster", "Tessa Grant"]
customers = []
for i, name in enumerate(names, start=1):  # customers 1 to 6 have contracts
    street = streets[0] if i <= 8 else random.choice(streets[1:])
    contract = i <= 6
    customers.append((i, name, "CONTRACT" if contract else "OCCASIONAL", f"AC{5000 + i}" if contract else None,
                      str(random.randint(10, 999)), street[0], street[1], street[2], street[3], "USA"))
customers.append((21, "Maple Imports", "OCCASIONAL", None, "12", "Yonge St", "Toronto", "ON", "M5B2H1", "Canada"))
customers.append((22, "Rideau Crafts", "OCCASIONAL", None, "40", "Rideau St", "Ottawa", "ON", "K1N5X8", "Canada"))
customer_name = {c[0]: c[1] for c in customers}

rates = {"OVERNIGHT": (24, 25, 4), "TWO_DAY": (48, 14, 2.5), "GROUND": (120, 7, 1.25)}  # promised hours, base, per kg
shipments, packages, logs = [], [], []


def log(package, time, kind, facility=None, carrier=None, signed=None):
    if time <= now:
        logs.append((len(logs) + 1, package, time, kind, facility, carrier, signed))


def make_shipment(sender, receiver, service, payment, start, took, truck, delivered=True):
    """Add a shipment of one or two packages that takes `took` hours to deliver on `truck`."""
    promised, base, per_kg = rates[service]
    start = start.replace(microsecond=0)
    shipment_id = len(shipments) + 1
    payer = None if payment == "PREPAID" else sender
    shipments.append((shipment_id, sender, receiver, payer, service, payment, start, start + promised * hour))
    for _ in range(random.choice([1, 1, 2])):
        package_id = len(packages) + 1
        kind = random.choice(["ENVELOPE", "SMALL_BOX", "LARGE_BOX"])
        kg = round(random.uniform(0.2, 25), 2)
        hazmat = "CLASS 9 LITHIUM" if random.random() < 0.03 else None
        customs = ("Gifts", round(random.uniform(40, 900), 2)) if receiver > 20 else (None, None)
        charge = round(base + per_kg * kg + (15 if hazmat else 0), 2)
        packages.append((package_id, shipment_id, kind, kg, hazmat, charge) + customs)

        picked_up_by = random.choice([1, 2, 3, 4, 5, 7, 8, 9, 10])
        line_haul = PLANE if service != "GROUND" else picked_up_by
        log(package_id, start, "PICKED_UP", carrier=picked_up_by)
        log(package_id, start + 2 * hour, "AT_FACILITY", facility=random.randint(1, 3))
        log(package_id, start + took * 0.5 * hour, "LOADED", carrier=line_haul)
        log(package_id, start + took * 0.6 * hour, "AT_FACILITY", facility=random.randint(1, 3))
        log(package_id, start + took * 0.8 * hour, "LOADED", carrier=truck)
        if delivered:
            log(package_id, start + took * hour, "DELIVERED", carrier=truck, signed=customer_name[receiver])


# About 14 months of history. Roughly 1 in 8 shipments is late.
for _ in range(150):
    payment = random.choices(["ACCOUNT", "CREDIT_CARD", "PREPAID"], [5, 4, 1])[0]
    sender = random.randint(1, 6) if payment == "ACCOUNT" else random.randint(7, 20)
    receiver = random.randint(1, 6) if payment == "PREPAID" else random.choice([c for c in range(1, 23) if c != sender])
    service = random.choice(list(rates))
    promised = rates[service][0]
    took = promised * (random.uniform(1.05, 1.5) if random.random() < 0.12 else random.uniform(0.5, 0.95))
    start = (now - timedelta(days=random.randint(1, 425))).replace(hour=random.randint(8, 18), minute=random.randint(0, 59))
    truck = random.randint(1, 10)
    if truck == TRUCK_1721 and start + took * hour >= crash:
        truck = 7  # truck 1721 does not exist after the crash
    make_shipment(sender, receiver, service, payment, start, took, truck)

# Truck 1721 crash: four shipments are loaded on it and still aboard at the crash
for i in range(4):
    make_shipment(random.randint(1, 6), random.randint(7, 20), "TWO_DAY", "ACCOUNT",
                  crash - (40 + i) * hour, 45, TRUCK_1721, delivered=False)
# Three deliveries by truck 1721 earlier that day. The last one is at 12:40.
for hh, mm in [(8, 30), (10, 15), (12, 40)]:
    make_shipment(random.randint(1, 6), random.randint(7, 20), "TWO_DAY", "ACCOUNT",
                  crash.replace(hour=hh, minute=mm) - 40 * hour, 40, TRUCK_1721)

tables = [("Customer", customers), ("PackageFacility", facilities), ("Carrier", carriers),
          ("Shipment", shipments), ("Package", packages), ("TrackingLog", logs)]

conn = connect()
cur = conn.cursor()
cur.execute("SET FOREIGN_KEY_CHECKS = 0")
for table, _ in tables:
    cur.execute(f"DROP TABLE IF EXISTS {table}")
cur.execute("SET FOREIGN_KEY_CHECKS = 1")

schema = os.path.join(os.path.dirname(os.path.abspath(__file__)), "schema.sql")
for statement in open(schema).read().split(";"):
    if statement.strip():
        cur.execute(statement)

for table, rows in tables:
    marks = ", ".join(["%s"] * len(rows[0]))
    cur.executemany(f"INSERT INTO {table} VALUES ({marks})", rows)
    print(f"{table}: {len(rows)} rows")
conn.commit()
conn.close()