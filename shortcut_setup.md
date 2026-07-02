# iOS Shortcut: Garmin HRV → Apple Health

Once the API server is deployed and running, use these steps to build an iPhone Shortcut
that polls it daily and writes your HRV into Apple Health automatically.

## Prerequisites

- API server deployed (see Dockerfile / Render setup below)
- Your server URL (e.g. `https://your-app.onrender.com`)
- Your `API_KEY` value from `.env`

---

## Build the Shortcut (step by step)

Open the **Shortcuts** app on your iPhone and tap **+** to create a new Shortcut.

### Step 1 — Set the API URL
- Add action: **URL**
- Value: `https://YOUR-SERVER-URL/hrv`

### Step 2 — Call the API
- Add action: **Get Contents of URL**
- Expand options:
  - Method: **GET**
  - Headers: tap **+** → Name: `X-API-Key`, Value: `YOUR_API_KEY`

### Step 3 — Parse the response
- Add action: **Get Dictionary from Input**
  - Input: **Contents of URL** (from Step 2)

### Step 4 — Extract the HRV value
- Add action: **Get Dictionary Value**
  - Key: `last_night_avg_ms`
  - Dictionary: **Dictionary** (from Step 3)

### Step 5 — Write to Apple Health
- Add action: **Log Health Sample**
  - Health Category: **Heart Rate Variability**
  - Value: **Dictionary Value** (from Step 4)
  - Unit: **ms** (milliseconds)
  - Date: **Current Date**

### Step 6 — Grant permission
The first time you run the shortcut, iOS will ask Shortcuts to write
**Heart Rate Variability** data to the Health app. Tap **Allow**.

You can also pre-grant it: **Settings → Health → Data Access & Devices →
Shortcuts → turn on Heart Rate Variability (Write)**.

---

## Schedule it to run daily

1. In the Shortcuts app, tap the **Automation** tab → **+** → **Personal Automation**
2. Trigger: **Time of Day** → set to **9:00 AM** → **Daily**
3. Action: **Run Shortcut** → select the shortcut you just built
4. Turn off **Ask Before Running** so it runs silently

---

## Deploying the API server to Render (free tier)

1. Push this repo to GitHub (or it's already there)
2. Go to [render.com](https://render.com) → **New** → **Web Service**
3. Connect your GitHub repo
4. Settings:
   - **Runtime**: Docker
   - **Region**: pick closest to you
5. Add environment variables under **Environment**:
   - `GARMIN_EMAIL` = your Garmin email
   - `GARMIN_PASSWORD` = your Garmin password
   - `API_KEY` = a random secret (generate: `python -c "import secrets; print(secrets.token_urlsafe(32))"`)
6. Deploy — Render gives you an `https://` URL automatically
7. Test: `curl -H "X-API-Key: YOUR_KEY" https://your-app.onrender.com/hrv`

---

## Verify it worked

Open the **Health** app → **Browse** → **Heart** → **Heart Rate Variability** — you should
see a new data point logged from **Shortcuts**.
