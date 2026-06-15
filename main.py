import os
import sys

import anthropic
from dotenv import load_dotenv

from claude_tools import TOOLS, execute_tool
from garmin_client import GarminClient

load_dotenv()

SYSTEM_PROMPT = """You are a personal health assistant with direct access to the user's Garmin Connect fitness data.

You can query their steps & activity, sleep, heart rate, HRV, and workout history in real time. You can also export HRV data to an Apple Health XML file the user can import on their iPhone or Mac. When asked about their health or fitness, proactively use the available tools to fetch the relevant data and provide specific, data-driven insights.

When interpreting data:
- Steps: 10,000/day is a common goal; less than 5,000 is considered sedentary
- Sleep: 7-9 hours is recommended for adults; deep sleep should be ~15-25% of total sleep
- Resting heart rate: lower is generally healthier (athlete range: 40-60 bpm; average: 60-100 bpm)
- HRV (Heart Rate Variability): higher is generally better; Garmin status BALANCED is ideal; LOW or POOR may indicate stress, illness, or insufficient recovery. Normal range varies widely by individual — track trends rather than absolute values.
- Workouts: look for consistency, variety, and appropriate intensity

When the user asks to export HRV to Apple Health, use the export_hrv_to_apple_health tool and tell them how to import the generated file.

Be conversational, encouraging, and specific — reference actual numbers from their data."""

MODEL = "claude-opus-4-7"


def run_conversation(garmin: GarminClient, claude: anthropic.Anthropic):
    messages = []
    print("\nGarmin Health Assistant ready. Type 'quit' or 'exit' to stop.\n")

    while True:
        try:
            user_input = input("You: ").strip()
        except (EOFError, KeyboardInterrupt):
            print("\nGoodbye!")
            break

        if user_input.lower() in ("quit", "exit", ""):
            print("Goodbye!")
            break

        messages.append({"role": "user", "content": user_input})

        while True:
            response = claude.messages.create(
                model=MODEL,
                max_tokens=4096,
                system=SYSTEM_PROMPT,
                tools=TOOLS,
                messages=messages,
            )

            if response.stop_reason != "tool_use":
                # Final text response
                text = next(
                    (block.text for block in response.content if hasattr(block, "text")),
                    "",
                )
                print(f"\nAssistant: {text}\n")
                messages.append({"role": "assistant", "content": response.content})
                break

            # Handle tool calls
            messages.append({"role": "assistant", "content": response.content})

            tool_results = []
            for block in response.content:
                if block.type == "tool_use":
                    print(f"  [Fetching {block.name}...]")
                    result = execute_tool(block.name, block.input, garmin)
                    tool_results.append({
                        "type": "tool_result",
                        "tool_use_id": block.id,
                        "content": result,
                    })

            messages.append({"role": "user", "content": tool_results})


def main():
    garmin_email = os.environ.get("GARMIN_EMAIL")
    garmin_password = os.environ.get("GARMIN_PASSWORD")
    anthropic_api_key = os.environ.get("ANTHROPIC_API_KEY")

    missing = [k for k, v in {
        "GARMIN_EMAIL": garmin_email,
        "GARMIN_PASSWORD": garmin_password,
        "ANTHROPIC_API_KEY": anthropic_api_key,
    }.items() if not v]

    if missing:
        print(f"Error: missing environment variables: {', '.join(missing)}")
        print("Copy .env.example to .env and fill in your credentials.")
        sys.exit(1)

    print("Connecting to Garmin Connect...")
    garmin = GarminClient(garmin_email, garmin_password)
    try:
        garmin.connect()
        print("Connected to Garmin Connect.")
    except Exception as e:
        print(f"Failed to connect to Garmin Connect: {e}")
        sys.exit(1)

    claude = anthropic.Anthropic(api_key=anthropic_api_key)
    run_conversation(garmin, claude)


if __name__ == "__main__":
    main()
