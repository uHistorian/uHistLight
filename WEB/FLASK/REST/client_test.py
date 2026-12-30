#!/usr/bin/env python3
#################################################################################
#
#   UHistorian REST client test script
#
#   Title:      client_test.py
#   By:         M.Daigle
#   Date:       May 3, 2026
#
#   Sample Python client to test the secured UHistorian REST service.
#
#   Demonstrates:
#     1. Login (POST /login) -> JWT retrieval
#     2. Calling a protected endpoint with the Authorization header
#
#   Usage:
#       python3 client_test.py
#
#   If you use a self-signed certificate, you have three options:
#     A) Install uhistorian.crt in the client system trust store (recommended)
#     B) Point requests to the .crt file with verify="/path/to/uhistorian.crt"
#     C) [DEV ONLY] verify=False to skip TLS verification
#
#################################################################################

import requests
import urllib3
import sys

# ============================================================================
# Client configuration
# ============================================================================
# Base URL: LAN or Internet depending on where you connect from
# BASE_URL = "https://192.168.1.100"      # LAN access
# BASE_URL = "https://203.0.113.50"       # Internet access (public IP)
BASE_URL = "https://192.168.1.100"

# SQL Server credentials (same as the ones previously used with /authenticate/)
USERNAME = "<put your uHistorian account>"
PASSWORD = "<put your uHistorian password>"

# TLS verification:
#   - path to uhistorian.crt if you copied the certificate locally
#   - True  if the certificate is installed in the system trust store
#   - False to skip verification (DEV ONLY — also disables the warning below)
VERIFY_SSL = "/etc/ssl/uhistorian/uhistorian.crt"  # or True, or False
# ============================================================================


def login(base_url, username, password, verify=True):
    """Authenticate against the service and return the JWT."""
    resp = requests.post(
        f"{base_url}/login",
        json={"username": username, "password": password},
        verify=verify,
        timeout=10
    )
    resp.raise_for_status()
    data = resp.json()
    return data["token"]


def call_endpoint(base_url, path, token, verify=True):
    """Call a protected endpoint with the JWT token."""
    headers = {"Authorization": f"Bearer {token}"}
    resp = requests.get(
        f"{base_url}{path}",
        headers=headers,
        verify=verify,
        timeout=10
    )
    resp.raise_for_status()
    return resp.json()


def main():
    # If verify=False, suppress the InsecureRequestWarning from requests
    if VERIFY_SSL is False:
        urllib3.disable_warnings(urllib3.exceptions.InsecureRequestWarning)
        print("WARNING: TLS verification disabled (dev mode)")

    try:
        # 1. Login
        print(f"Logging in to {BASE_URL}...")
        token = login(BASE_URL, USERNAME, PASSWORD, verify=VERIFY_SSL)
        print(f"  Token received: {token[:40]}...")

        # 2. Call a protected endpoint: list of tag groups
        print("\nCalling /taggroup/ ...")
        result = call_endpoint(BASE_URL, "/taggroup/", token, verify=VERIFY_SSL)
        print(f"  Result: {result}")

        # 3. Another example: value of a specific tag (put your tag)
        print("\nCalling /tagvalue/<My Tag>/ ...")
        result = call_endpoint(BASE_URL, "/tagvalue/<My Tag>/", token, verify=VERIFY_SSL)
        print(f"  Result: {result}")

    except requests.exceptions.SSLError as e:
        print(f"\nTLS error: {e}")
        print("If you are using a self-signed certificate, copy uhistorian.crt")
        print("locally and set VERIFY_SSL to point to it.")
        sys.exit(1)
    except requests.exceptions.HTTPError as e:
        print(f"\nHTTP error: {e}")
        print(f"Response: {e.response.text}")
        sys.exit(1)
    except Exception as e:
        print(f"\nError: {e}")
        sys.exit(1)


if __name__ == "__main__":
    main()
