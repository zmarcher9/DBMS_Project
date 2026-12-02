"""Run every query in queries.sql and print the results. Usage: python queries.py"""
import os
from itertools import groupby

from db import connect


def show(columns, rows):
    text = [["" if v is None else str(v) for v in row] for row in rows]
    widths = [max([len(c)] + [len(r[i]) for r in text]) for i, c in enumerate(columns)]
    print("  ".join(c.ljust(w) for c, w in zip(columns, widths)))
    for r in text:
        print("  ".join(v.ljust(w) for v, w in zip(r, widths)))


def print_bills(rows):
    for _, group in groupby(rows, key=lambda r: r[0]):
        group = list(group)
        print(f"\nINVOICE for {group[0][1]} (account {group[0][3]})")
        print(group[0][2])
        total = 0
        for _, _, _, _, date, shipment, package, service, recipient, charge in group:
            print(f"{date:%Y-%m-%d}  shipment {shipment}  package {package}  {service:<10}  to {recipient:<18}  {charge:>8}")
            total += charge
        print(f"Amount due: {total}")


conn = connect()
cur = conn.cursor()
path = os.path.join(os.path.dirname(os.path.abspath(__file__)), "queries.sql")

for block in open(path).read().split(";"):
    block = block.strip()
    if not block:
        continue
    cur.execute(block)
    if cur.description is None:  # a SET statement, nothing to print
        continue
    title = block.splitlines()[0].lstrip("- ")
    rows = cur.fetchall()
    print("\n" + title)
    if title.startswith("Q6c"):
        print_bills(rows)
    else:
        show([d[0] for d in cur.description], rows)

conn.close()