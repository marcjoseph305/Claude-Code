import json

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
    else:
        result = {"error": f"Unknown tool: {tool_name}"}

    return json.dumps(result, default=str)
