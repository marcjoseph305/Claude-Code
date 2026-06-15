import datetime
import json

import garminconnect


class GarminClient:
    def __init__(self, email: str, password: str):
        self.email = email
        self.password = password
        self.client = None

    def connect(self):
        self.client = garminconnect.Garmin(self.email, self.password)
        self.client.login()

    def _today(self) -> str:
        return datetime.date.today().isoformat()

    def _yesterday(self) -> str:
        return (datetime.date.today() - datetime.timedelta(days=1)).isoformat()

    def get_steps(self, date: str = None) -> dict:
        date = date or self._today()
        try:
            data = self.client.get_steps_data(date)
            total_steps = sum(d.get("steps", 0) for d in data) if data else 0
            total_distance_m = sum(d.get("pushes", 0) for d in data) if data else 0
            stats = self.client.get_stats(date)
            total_steps = stats.get("totalSteps", total_steps)
            total_distance_m = stats.get("totalDistanceMeters", total_distance_m)
            daily_goal = stats.get("dailyStepGoal", None)
            return {
                "date": date,
                "total_steps": total_steps,
                "total_distance_meters": total_distance_m,
                "daily_step_goal": daily_goal,
            }
        except Exception as e:
            return {"error": str(e), "date": date}

    def get_sleep(self, date: str = None) -> dict:
        # Garmin sleep data uses the morning date (day you woke up); default to today
        date = date or self._today()
        try:
            data = self.client.get_sleep_data(date)
            daily = data.get("dailySleepDTO", {})
            return {
                "date": date,
                "sleep_start": daily.get("sleepStartTimestampLocal"),
                "sleep_end": daily.get("sleepEndTimestampLocal"),
                "duration_seconds": daily.get("sleepTimeSeconds"),
                "deep_sleep_seconds": daily.get("deepSleepSeconds"),
                "light_sleep_seconds": daily.get("lightSleepSeconds"),
                "rem_sleep_seconds": daily.get("remSleepSeconds"),
                "awake_seconds": daily.get("awakeSleepSeconds"),
                "average_stress": daily.get("averageSpO2Value"),
                "sleep_score": daily.get("sleepScores", {}).get("overall", {}).get("value") if daily.get("sleepScores") else None,
            }
        except Exception as e:
            return {"error": str(e), "date": date}

    def get_heart_rate(self, date: str = None) -> dict:
        date = date or self._today()
        try:
            data = self.client.get_heart_rates(date)
            return {
                "date": date,
                "resting_heart_rate": data.get("restingHeartRate"),
                "max_heart_rate": data.get("maxHeartRate"),
                "min_heart_rate": data.get("minHeartRate"),
                "heart_rate_zones": data.get("heartRateValueDescriptors"),
            }
        except Exception as e:
            return {"error": str(e), "date": date}

    def get_hrv(self, date: str = None) -> dict:
        date = date or self._today()
        try:
            data = self.client.get_hrv_data(date)
            summary = data.get("hrvSummary", {})
            readings = data.get("hrvReadings", [])
            return {
                "date": date,
                "last_night_avg_ms": summary.get("lastNight"),
                "last_night_5min_high_ms": summary.get("lastNight5MinHigh"),
                "weekly_avg_ms": summary.get("weeklyAvg"),
                "status": summary.get("status"),
                "baseline_low_ms": summary.get("baseline", {}).get("balancedLow"),
                "baseline_high_ms": summary.get("baseline", {}).get("balancedUpper"),
                "start_time_local": summary.get("startTimestampLocal"),
                "end_time_local": summary.get("endTimestampLocal"),
                "readings": [
                    {"time": r.get("readingTime"), "hrv_ms": r.get("hrvValue")}
                    for r in readings
                ],
            }
        except Exception as e:
            return {"error": str(e), "date": date}

    def get_activities(self, limit: int = 5) -> list:
        try:
            activities = self.client.get_activities(0, limit)
            result = []
            for a in activities:
                result.append({
                    "activity_name": a.get("activityName"),
                    "activity_type": a.get("activityType", {}).get("typeKey"),
                    "start_time": a.get("startTimeLocal"),
                    "duration_seconds": a.get("duration"),
                    "distance_meters": a.get("distance"),
                    "average_heart_rate": a.get("averageHR"),
                    "max_heart_rate": a.get("maxHR"),
                    "calories": a.get("calories"),
                    "average_speed": a.get("averageSpeed"),
                })
            return result
        except Exception as e:
            return [{"error": str(e)}]
