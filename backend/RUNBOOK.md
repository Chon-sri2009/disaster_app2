# Backend runbook (this PC behind a Cloudflare Tunnel)

Testing setup. Not a public warning service.

## Before the first public start

- Give every station its own random key of at least 24 characters in `backend/stations.json` (and in the device). The script refuses to open a tunnel if a key is the one from `stations.example.json`, is shorter, or cannot be checked: such a key would let others send fake readings, including low-water ones. `-NoTunnel` still starts, with a warning. To make a key: `python -c "import secrets; print(secrets.token_hex(24))"`.
- `backend/.env` holds `GISTDA_API_KEY`. Never copy it anywhere else.
- Open question for the owner (roadmap 1.5): through the tunnel, Cloudflare can see the position sent to `/flood-recurrence`, and the backend sends it on to GISTDA (rounded to 4 decimals).

## Start

From the project folder, in a PowerShell window:

```powershell
powershell -ExecutionPolicy Bypass -File backend\start_public.ps1            # server + tunnel
powershell -ExecutionPolicy Bypass -File backend\start_public.ps1 -RunApp    # and the Windows app
powershell -ExecutionPolicy Bypass -File backend\start_public.ps1 -NoTunnel  # local check only
```

Station file: `backend\stations.json`, or `-Config <path>` for another one (quote a path with spaces; a relative path starts from the folder you are in). Port is 8081 (`-Port` to change). The script refuses a port that is already in use. It prints the public address and the `flutter run` / `flutter build apk` commands.

`/alerts` answers 503 until the first good TMD poll. Server log: `%TEMP%\disaster_server_8081.log`; it holds no query strings or client addresses.

## Stop (kill switch)

Press Enter or Ctrl+C, or quit the app when started with `-RunApp`. Server and tunnel both stop. The app then gets no new data. This is not instant on the phone: it keeps the last answer with its age. A sensor Safe turns into "no data" about 5 minutes after the last good answer, and alerts are marked stale after 30 minutes (a sensor Watch or Danger stays shown). A phone that never got an answer shows no data, never Safe.

If the processes survive (for example PowerShell was ended in Task Manager), find and stop them:

```powershell
Get-CimInstance Win32_Process | Where-Object { $_.CommandLine -match '(sensor_ingest\.py|cloudflared).*8081' } | Select-Object ProcessId, CommandLine
taskkill /PID <id> /T /F
Remove-Item $env:TEMP\disaster_tunnel_*.log
```

Use your port in place of 8081. Stop only what this script started: other backend servers and tunnels may be running on this PC, and the script itself never stops them. The tunnel log can contain request addresses (with positions); the script deletes it on a normal stop, but it may remain if the window is closed or PowerShell is killed.

## Quick Tunnel limits

- The address changes on every start, so the app must be rebuilt (or re-run) each time. An installed APK stops getting data after a restart.
- For testing only: Cloudflare gives no uptime guarantee and limits concurrent requests.
- It does not start while `%USERPROFILE%\.cloudflared\config.yaml` exists.

## A permanent address still needs (owner)

1. A Cloudflare account and a domain on it.
2. `cloudflared tunnel login`, `cloudflared tunnel create <name>`, `cloudflared tunnel route dns <name> <host>`, and a tunnel config pointing at `http://127.0.0.1:<port>`.
3. Running the tunnel and the Python server as services (installing needs administrator rights), so they come back after a reboot.
4. PC sleep and hibernate off, and a plan for power and internet cuts.

## Rules for a public host

- Never start with `--admin`.
- No Cloudflare cache rules for `/alerts` or `/snapshot`: a cached copy would look current when it is not.
- `/flood-recurrence` allows 30 GISTDA calls a minute in total and 10 per client; repeats of a point are cached for 24 hours. It also allows 1000 GISTDA calls in any 24 hours (`FLOOD_PER_DAY` in `sensor_ingest.py`). **Owner: set this number from the GISTDA key's real quota**; 1000 is a placeholder. The count is kept in memory, so a restart resets it. Over any limit it answers 429 and the app hides the card. Points outside Thailand (latitude 5 to 21, longitude 97 to 106) get 400 without a GISTDA call. IPv6 clients are counted per /64 block. Phones behind one mobile-network address share a client limit.
- The client address comes from `CF-Connecting-IP` only when the request arrives from this PC. Review this before putting any other proxy in front.

## Sensors

An ESP32 cannot reach a server that listens only on 127.0.0.1. It would have to post to the public HTTPS address; HTTPS uplink from the firmware is untested.
