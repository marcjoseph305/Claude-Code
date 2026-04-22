import json
import os

from dotenv import load_dotenv
from mcp.server.fastmcp import FastMCP

from garmin_client import GarminClient

load_dotenv()

mcp = FastMCP("Garmin Health")

_garmin: GarminClient | None = None


def _get_garmin() -> GarminClient:
    global _garmin
    if _garmin is None:
        email = os.environ["GARMIN_EMAIL"]
        password = os.environ["GARMIN_PASSWORD"]
        _garmin = GarminClient(email, password)
        _garmin.connect()
    return _garmin


@mcp.tool()
def get_garmin_steps(date: str = None) -> str:
    """Get daily step count, distance walked, and step goal from Garmin Connect.
    date: YYYY-MM-DD format, defaults to today.
    """
    return json.dumps(_get_garmin().get_steps(date=date), default=str)


@mcp.tool()
def get_garmin_sleep(date: str = None) -> str:
    """Get sleep data from Garmin Connect: total duration, deep/light/REM stages, and sleep score.
    date: YYYY-MM-DD format (morning woken up), defaults to today.
    """
    return json.dumps(_get_garmin().get_sleep(date=date), default=str)


@mcp.tool()
def get_garmin_heart_rate(date: str = None) -> str:
    """Get heart rate data from Garmin Connect: resting HR, max HR, and HR zones.
    date: YYYY-MM-DD format, defaults to today.
    """
    return json.dumps(_get_garmin().get_heart_rate(date=date), default=str)


@mcp.tool()
def get_garmin_workouts(limit: int = 5) -> str:
    """Get recent workout activities from Garmin Connect: type, duration, distance, heart rate, calories.
    limit: number of recent activities to return, defaults to 5.
    """
    return json.dumps(_get_garmin().get_activities(limit=limit), default=str)


if __name__ == "__main__":
    mcp.run()
