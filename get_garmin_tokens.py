#!/usr/bin/env python3
"""
Run this ONCE on your local machine to generate Garmin OAuth tokens.
The tokens are saved to ./garmin_tokens/ and can be uploaded to any environment.

Usage:
  python get_garmin_tokens.py
  # Enter your email and password when prompted
  # Then upload/copy the garmin_tokens/ folder to the cloud environment
"""

import getpass
import json
import os

import garth
import garminconnect


TOKEN_DIR = os.path.join(os.path.dirname(__file__), "garmin_tokens")


def main():
    print("Garmin OAuth Token Generator")
    print("Run this once locally to generate tokens usable from any machine.\n")

    email = input("Garmin email: ").strip()
    password = getpass.getpass("Garmin password: ")

    print("\nLogging in to Garmin Connect...")
    try:
        client = garminconnect.Garmin(email, password)
        client.login()
        client.garth.dump(TOKEN_DIR)
        print(f"\nTokens saved to: {TOKEN_DIR}/")
        print("\nFiles created:")
        for f in os.listdir(TOKEN_DIR):
            print(f"  {TOKEN_DIR}/{f}")
        print("\nNext steps:")
        print("  Upload the garmin_tokens/ folder to your cloud environment,")
        print("  then set GARMIN_TOKEN_DIR=garmin_tokens in your .env file.")
        print("  You won't need GARMIN_PASSWORD in the cloud anymore.")
    except Exception as e:
        print(f"\nLogin failed: {e}")
        raise


if __name__ == "__main__":
    main()
