import os
import sys

from dotenv import load_dotenv
from flask import Flask, jsonify, request

from garmin_client import GarminClient

load_dotenv()

app = Flask(__name__)

_API_KEY = os.environ.get("API_KEY", "")
_garmin: GarminClient | None = None


def _get_garmin() -> GarminClient:
    """Return an authenticated GarminClient, reconnecting if the session expired."""
    global _garmin
    if _garmin is None:
        email = os.environ["GARMIN_EMAIL"]
        password = os.environ["GARMIN_PASSWORD"]
        _garmin = GarminClient(email, password)
        _garmin.connect()
    return _garmin


def _require_api_key():
    key = request.headers.get("X-API-Key", "")
    if not _API_KEY or key != _API_KEY:
        return jsonify({"error": "Unauthorized"}), 401
    return None


@app.get("/hrv")
def get_hrv():
    err = _require_api_key()
    if err:
        return err

    date = request.args.get("date")  # optional YYYY-MM-DD

    try:
        garmin = _get_garmin()
        data = garmin.get_hrv(date=date)
    except Exception:
        # Session may have expired — reconnect once and retry
        global _garmin
        _garmin = None
        try:
            garmin = _get_garmin()
            data = garmin.get_hrv(date=date)
        except Exception as e:
            return jsonify({"error": str(e)}), 502

    if data.get("error"):
        return jsonify(data), 502

    return jsonify(data)


@app.get("/health")
def health():
    return jsonify({"status": "ok"})


if __name__ == "__main__":
    required = ["GARMIN_EMAIL", "GARMIN_PASSWORD", "API_KEY"]
    missing = [k for k in required if not os.environ.get(k)]
    if missing:
        print(f"Error: missing env vars: {', '.join(missing)}")
        print("Copy .env.example to .env and fill in your values.")
        sys.exit(1)

    port = int(os.environ.get("PORT", 5000))
    print(f"Starting Garmin HRV API server on port {port}...")
    # Pre-connect so startup failures are visible immediately
    _get_garmin()
    print("Garmin Connect authenticated.")
    app.run(host="0.0.0.0", port=port, threaded=True)
