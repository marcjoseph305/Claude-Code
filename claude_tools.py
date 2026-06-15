import json

from apple_health_export import hrv_to_apple_health_xml
from garmin_client import GarminClient

TOOLS = [
    {
        "name": "get_garmin_steps",
        "description": (
            "Retrieve the user's daily step count and distance walked from Garmin Connect. "
            "Returns total steps, distance in meters, and daily step goal."
        ),
        "input_schema": {
            "type": "object",
            "properties": {
                "date": {
                    "type": "string",
                    "description": "Date in YYYY-MM-DD format. Defaults to today if not provided.",
                }
            },
            "required": [],
        },
    },
    {
        "name": "get_garmin_sleep",
        "description": (
            "Retrieve the user's sleep data from Garmin Connect for a given date (the morning they woke up). "
            "Returns total sleep duration, breakdown by sleep stage (deep, light, REM, awake), and sleep score."
        ),
        "input_schema": {
            "type": "object",
            "properties": {
                "date": {
                    "type": "string",
                    "description": "Date in YYYY-MM-DD format (the morning woken up). Defaults to today if not provided.",
                }
            },
            "required": [],
        },
    },
    {
        "name": "get_garmin_heart_rate",
        "description": (
            "Retrieve the user's heart rate data from Garmin Connect for a given date. "
            "Returns resting heart rate, max heart rate, and min heart rate."
        ),
        "input_schema": {
            "type": "object",
            "properties": {
                "date": {
                    "type": "string",
                    "description": "Date in YYYY-MM-DD format. Defaults to today if not provided.",
                }
            },
            "required": [],
        },
    },
    {
        "name": "get_garmin_workouts",
        "description": (
            "Retrieve the user's recent workout activities from Garmin Connect. "
            "Returns activity name, type, start time, duration, distance, heart rate, and calories for each workout."
        ),
        "input_schema": {
            "type": "object",
            "properties": {
                "limit": {
                    "type": "integer",
                    "description": "Number of recent activities to retrieve. Defaults to 5.",
                }
            },
            "required": [],
        },
    },
    {
        "name": "get_garmin_hrv",
        "description": (
            "Retrieve the user's nightly HRV (Heart Rate Variability) data from Garmin Connect for a given date. "
            "Returns last-night average HRV in ms, weekly average, HRV status (BALANCED/UNBALANCED/LOW/POOR), "
            "baseline range, and individual 5-minute readings captured during sleep."
        ),
        "input_schema": {
            "type": "object",
            "properties": {
                "date": {
                    "type": "string",
                    "description": "Date in YYYY-MM-DD format (the morning woken up). Defaults to today if not provided.",
                }
            },
            "required": [],
        },
    },
    {
        "name": "export_hrv_to_apple_health",
        "description": (
            "Fetch Garmin HRV data and export it as an Apple Health XML file "
            "that can be imported into the iOS/macOS Health app. "
            "Specify either 'days' (e.g. 730 for 2 years) or an explicit 'dates' list. "
            "Returns the output filename and the number of records written."
        ),
        "input_schema": {
            "type": "object",
            "properties": {
                "days": {
                    "type": "integer",
                    "description": "Number of past days to export (e.g. 730 for ~2 years). Use this instead of 'dates' for ranges.",
                },
                "dates": {
                    "type": "array",
                    "items": {"type": "string"},
                    "description": "Explicit list of dates in YYYY-MM-DD format. Use for specific dates; prefer 'days' for ranges.",
                },
                "output_filename": {
                    "type": "string",
                    "description": "Name of the output XML file. Defaults to 'garmin_hrv.xml'.",
                },
            },
            "required": [],
        },
    },
]


def execute_tool(tool_name: str, tool_input: dict, garmin: GarminClient) -> str:
    if tool_name == "get_garmin_steps":
        result = garmin.get_steps(date=tool_input.get("date"))
    elif tool_name == "get_garmin_sleep":
        result = garmin.get_sleep(date=tool_input.get("date"))
    elif tool_name == "get_garmin_heart_rate":
        result = garmin.get_heart_rate(date=tool_input.get("date"))
    elif tool_name == "get_garmin_workouts":
        result = garmin.get_activities(limit=tool_input.get("limit", 5))
    elif tool_name == "get_garmin_hrv":
        result = garmin.get_hrv(date=tool_input.get("date"))
    elif tool_name == "export_hrv_to_apple_health":
        import datetime
        if tool_input.get("days"):
            today = datetime.date.today()
            dates = [(today - datetime.timedelta(days=i)).isoformat() for i in range(tool_input["days"])]
        else:
            dates = tool_input.get("dates") or [datetime.date.today().isoformat()]
        output = tool_input.get("output_filename", "garmin_hrv.xml")
        hrv_records = [garmin.get_hrv(date=d) for d in dates]
        hrv_records = [r for r in hrv_records if not r.get("error")]
        if not hrv_records:
            result = {"error": "No HRV data available for the requested dates."}
        else:
            path, count = hrv_to_apple_health_xml(hrv_records, output)
            result = {
                "output_file": path,
                "records_written": count,
                "import_instructions": (
                    "macOS: run `open " + path + "` and the Health app will open the file. "
                    "iPhone/iPad: AirDrop or save to iCloud Drive, then tap the file to open in Health."
                ),
            }
    else:
        result = {"error": f"Unknown tool: {tool_name}"}

    return json.dumps(result, default=str)
