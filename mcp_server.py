import datetime
import json
import os

from dotenv import load_dotenv
from mcp.server.fastmcp import FastMCP

from apple_health_export import hrv_to_apple_health_xml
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


@mcp.tool()
def get_garmin_hrv(date: str = None) -> str:
    """Get nightly HRV (Heart Rate Variability) from Garmin Connect.
    Returns last-night average ms, weekly avg, status (BALANCED/UNBALANCED/LOW/POOR),
    baseline range, and individual 5-min readings captured during sleep.
    date: YYYY-MM-DD format (morning woken up), defaults to today.
    """
    return json.dumps(_get_garmin().get_hrv(date=date), default=str)


@mcp.tool()
def export_hrv_to_apple_health(days: int = None, dates: list[str] = None, output_filename: str = "garmin_hrv.xml") -> str:
    """Fetch Garmin HRV and write an Apple Health XML import file.
    days: number of past days to export (e.g. 730 for ~2 years). Preferred for ranges.
    dates: explicit list of YYYY-MM-DD strings. Used when days is not set; defaults to today.
    output_filename: name of the output .xml file (default: garmin_hrv.xml).
    Import on macOS: `open garmin_hrv.xml`. iPhone: AirDrop or iCloud Drive the file.
    """
    if days:
        today = datetime.date.today()
        dates = [(today - datetime.timedelta(days=i)).isoformat() for i in range(days)]
    else:
        dates = dates or [datetime.date.today().isoformat()]
    garmin = _get_garmin()
    hrv_records = [garmin.get_hrv(date=d) for d in dates]
    hrv_records = [r for r in hrv_records if not r.get("error")]
    if not hrv_records:
        return json.dumps({"error": "No HRV data available for the requested dates."})
    path, count = hrv_to_apple_health_xml(hrv_records, output_filename)
    return json.dumps({
        "output_file": path,
        "records_written": count,
        "import_instructions": (
            f"macOS: run `open {path}` and Health app will open the file. "
            "iPhone/iPad: AirDrop or save to iCloud Drive, then tap to open in Health."
        ),
    })


if __name__ == "__main__":
    mcp.run()
