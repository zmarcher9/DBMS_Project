import os

import mysql.connector

# Edit these to match your MySQL server. Install the driver with: pip install mysql-connector-python
# The password is read from the DB_PASSWORD environment variable so it never ends up in git.
SETTINGS = {
    "host": "localhost",
    "user": "root",
    "password": os.environ.get("DB_PASSWORD", ""),
    "database": "deliveries",
}


def connect():
    return mysql.connector.connect(**SETTINGS)