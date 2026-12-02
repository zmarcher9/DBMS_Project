import mysql.connector

# Edit these to match your MySQL server. Install the driver with: pip install mysql-connector-python
SETTINGS = {
    "host": "localhost",
    "user": "root",
    "password": "your_password",
    "database": "deliveries",
}


def connect():
    return mysql.connector.connect(**SETTINGS)