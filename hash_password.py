"""
Generates a bcrypt hash for a password so it can be inserted into
sql/05_seed_data.sql (or used with sp_User_Insert directly).

Usage:
    python scripts/hash_password.py "Admin@123"
"""
import sys

from passlib.context import CryptContext

pwd_context = CryptContext(schemes=["bcrypt"], deprecated="auto")

if __name__ == "__main__":
    if len(sys.argv) != 2:
        print("Usage: python scripts/hash_password.py <password>")
        sys.exit(1)
    print(pwd_context.hash(sys.argv[1]))
