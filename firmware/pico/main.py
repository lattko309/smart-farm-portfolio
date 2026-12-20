# main.py

import time
import ntptime
import config
import watering
watering.stop_pump()
import firebase
import sensors
import light_manager
from machine import Pin

status_led = Pin("LED", Pin.OUT)
status_led.off()


# Test mode safety

if not config.TEST_MODE:
    raise RuntimeError(
        "Real hardware is not configured"
    )


# System settings

COOLDOWN = 1800
TIME_SYNC_INTERVAL = 3600
JST_OFFSET = 9 * 60 * 60


# Interval management

def is_due(now, previous, interval):

    return (
        previous is None
        or time.ticks_diff(now, previous)
        >= interval * 1000
    )


# Japan Standard Time

def sync_time():

    firebase.connect_wifi()

    ntptime.timeout = 5

    for host in ("ntp.nict.jp", "time.google.com"):

        try:

            ntptime.host = host
            ntptime.settime()

            print("Time Sync Success!")
            print("NTP Server:", host)

            print(
                "Japan Time:",
                time.localtime(
                    time.time() + JST_OFFSET
                )
            )

            return

        except OSError as error:

            print("NTP Error:", host, error)

    raise RuntimeError("All NTP Servers Failed")


# Restore daily light data

def restore_daily_light():

    saved = firebase.restore_light_data()

    today = light_manager.get_japan_date()

    saved_date = saved["lightDate"]
    saved_light = saved["dailyLight"]

    saved_is_real = saved.get(
        "dailyLightIsReal", False
    )

    if (
        saved_date == today
        and saved_light >= 0
        and saved_is_real
    ):

        light_manager.daily_light = saved_light

        print(
            "Real Daily Light Restored:",
            saved_light,
            "lx.h"
        )

    else:

        light_manager.reset_daily_light()

        print("New Real Daily Light Calculation")

    light_manager.light_date = today

    light_manager.last_time = None
    light_manager.last_lux = None


# Daily light management

def update_daily_light(data, settings):

    lux = data["light"]

    if (
        not data["lightIsReal"]
        or lux is None
        or not 0 <= lux <= 100000
    ):

        light_manager.last_time = None
        light_manager.last_lux = None

        raise ValueError("Valid real light data required")

    target = settings["targetLight"]
    lamp_lux = settings["lampLux"]

    # Daily light calculation

    light_manager.update_light(lux)

    result = light_manager.get_light_data(
        target,
        lamp_lux
    )

    result["dailyLightIsReal"] = True

    print("--------------------------")
    print("Light Management")
    print("--------------------------")

    print(
        "Date:",
        result["lightDate"]
    )

    print(
        "Current Light:",
        lux,
        "lx"
    )

    print(
        "Daily Light:",
        result["dailyLight"],
        "lx.h"
    )

    print(
        "Target Light:",
        target,
        "lx.h"
    )

    print(
        "Light Progress:",
        result["lightProgress"],
        "%"
    )

    print(
        "Remaining Light:",
        result["remainingLight"],
        "lx.h"
    )

    hours = result["requiredLightHours"]
    timer = result["recommendedTimer"]

    if hours is None:

        print(
            "Required Hours: "
            "Lamp calibration required"
        )

    else:

        print(
            "Required Hours:",
            hours,
            "hours"
        )

    if timer is None:

        print(
            "Recommended Timer: "
            "Not available"
        )

    elif timer == 0:

        print(
            "Recommended Timer: "
            "Not required"
        )

    elif timer == -1:

        print(
            "Recommended Timer: "
            "More than 12 hours required"
        )

    else:

        print(
            "Recommended Timer:",
            timer,
            "H"
        )

    print("--------------------------")

    # Upload light data

    firebase.upload_light_data(result)

    return result

# Manual pump command expiration

MANUAL_PUMP_EXPIRATION = 60



def timestamp_to_seconds(timestamp):

    if not isinstance(timestamp, str):
        raise ValueError("Invalid timestamp type")

    if len(timestamp) < 20 or not timestamp.endswith("Z"):
        raise ValueError("Invalid UTC timestamp")

    if (
        timestamp[4] != "-" or
        timestamp[7] != "-" or
        timestamp[10] != "T" or
        timestamp[13] != ":" or
        timestamp[16] != ":"
    ):
        raise ValueError("Invalid timestamp format")

    parts = (
        timestamp[0:4],
        timestamp[5:7],
        timestamp[8:10],
        timestamp[11:13],
        timestamp[14:16],
        timestamp[17:19]
    )

    for part in parts:
        if not part.isdigit():
            raise ValueError("Invalid timestamp number")

    # Optional fractional seconds
    fraction = timestamp[19:-1]

    if fraction:
        if (
            fraction[0] != "." or
            not 1 <= len(fraction[1:]) <= 9 or
            not fraction[1:].isdigit()
        ):
            raise ValueError("Invalid fractional seconds")

    year, month, day, hour, minute, second = (
        int(part) for part in parts
    )

    if not 1 <= month <= 12:
        raise ValueError("Invalid month")

    if not 1 <= day <= 31:
        raise ValueError("Invalid day")

    if not 0 <= hour <= 23:
        raise ValueError("Invalid hour")

    if not 0 <= minute <= 59:
        raise ValueError("Invalid minute")

    if not 0 <= second <= 59:
        raise ValueError("Invalid second")

    requested = time.mktime((
        year,
        month,
        day,
        hour,
        minute,
        second,
        0,
        0
    ))

    # Reject invalid calendar dates
    if time.gmtime(requested)[:6] != (
        year, month, day, hour, minute, second
    ):
        raise ValueError("Invalid calendar date")

    return requested



def is_manual_command_valid(settings):

    try:
        requested_at = timestamp_to_seconds(
            settings["manualPumpRequestedAt"]
        )

        current_time = time.time()
        command_age = current_time - requested_at

        print("Manual Command Age:", command_age, "sec")

        if command_age < 0:
            print("Rejected: Future timestamp")
            return False

        if command_age >= MANUAL_PUMP_EXPIRATION:
            print("Rejected: Command expired")
            return False

        return True

    except Exception as error:
        print("Rejected: Invalid timestamp", error)
        return False





# Manual START / STOP - LED only
PUMP_POLL_INTERVAL = 5

def valid_id(value):
    return isinstance(value, str) and value != "idle" and 1 <= len(value) <= 128

def stop_matches(control, request_id):
    # Even an acknowledged STOP must not allow the same START to run again.
    return (valid_id(request_id) and
            valid_id(control["manualStopRequestId"]) and
            control["manualStopTargetId"] == request_id)

def stop_pending(control):
    return (valid_id(control["manualStopRequestId"]) and
            control["manualStopRequestId"] != control["manualStopHandledId"])

def report_event(title, desc):
    # History failure must never cause a second activation.
    try:
        firebase.upload_event("水やり", title, desc)
    except Exception as error:
        print("History upload failed:", error)

def settle_idle(control):
    # Always local OFF before writes. Recover a stale cloud ON after reboot or
    # a failed/uncertain commit response. Assumes only one Pico uses this UID.
    watering.stop_pump()
    if control["pumpStatus"]:
        firebase.upload_pump_status(False)
        return
    request_id = control["manualPumpRequestId"]
    pending = valid_id(request_id) and request_id != control["manualPumpHandledId"]
    if stop_pending(control):
        if pending and stop_matches(control, request_id):
            # Consume cancelled START before acknowledging STOP.
            firebase.acknowledge_manual_pump(request_id)
        firebase.acknowledge_manual_stop(control["manualStopRequestId"])
        print("STOP acknowledged while idle")
        return
    if not pending:
        return
    duration = control["manualPumpDuration"]
    if (stop_matches(control, request_id) or
            type(duration) is not int or not 1 <= duration <= 10 or
            not is_manual_command_valid(control)):
        firebase.acknowledge_manual_pump(request_id)
        report_event("手動水やり要求拒否", "Cancelled, expired or invalid LED START")
        print("START rejected")
        return

    # If claim fails or its response is uncertain, never activate.
    if not firebase.claim_manual_pump(request_id, control["updateTime"]):
        return

    reason = "Timer completed"
    stop_id = None
    try:
        # Check for STOP arriving during the claim, then recheck command age.
        latest = firebase.read_pump_control()
        if (latest["manualPumpRequestId"] != request_id or
                latest["manualPumpHandledId"] != request_id or
                latest["pumpStatus"] is not True):
            reason = "Claim no longer current"
        elif stop_matches(latest, request_id):
            reason = "STOP before activation"
            if stop_pending(latest):
                stop_id = latest["manualStopRequestId"]
        elif not is_manual_command_valid(latest):
            reason = "START expired before activation"
        else:
            if not watering.start_watering_async(duration):
                raise RuntimeError("LED timer did not start")
            print("LED START:", request_id)
            # Keep other network calls out of the active phase.
            # The previously tested hard timer cuts GPIO locally.
            while watering.is_watering():
                state = firebase.read_pump_control()
                if stop_matches(state, request_id):
                    reason = "Manual STOP"
                    if stop_pending(state):
                        stop_id = state["manualStopRequestId"]
                    break
                if (state["manualPumpRequestId"] != request_id or
                    state["manualPumpHandledId"] != request_id or
                    state["pumpStatus"] is not True):
                    reason = "Control state changed"
                    break
                watering.update_watering()
                time.sleep_ms(150)
    except Exception:
        reason = "Control/network error"
        raise
    finally:
        # Do not perform network calls until the output is physically commanded OFF.
        watering.stop_pump()
        # ACK STOP only after the local output has been switched off.
        # If ACK fails, leave cloud STOP pending and recover on the next poll.
        firebase.upload_pump_status(False)
        if stop_id is not None:
            firebase.acknowledge_manual_stop(stop_id)
        print("LED OFF:", reason)
    report_event("手動水やりLEDテスト終了", reason)

def run():
    print("==========================")
    print("Smart Farm System - START / STOP")
    print("TEST MODE:", config.TEST_MODE)
    print("==========================")
    settings = None
    data = None
    light_data = None
    history_target = None
    last_upload = None
    last_history = None
    last_settings = None
    last_time_sync = None
    last_pump_poll = None
    last_watering = None
    started = False

    try:
        while True:
            try:
                if not started:
                    watering.stop_pump()
                    firebase.connect_wifi()
                    firebase.get_token()
                    sync_time()
                    last_time_sync = time.ticks_ms()
                    restore_daily_light()
                    firebase.upload_pump_status(False)
                    firebase.upload_event("センサー", "システム起動",
                                          "実センサー稼働・LEDテストモード")
                    started = True
                    status_led.on()

                now = time.ticks_ms()
                if is_due(now, last_time_sync, TIME_SYNC_INTERVAL):
                    sync_time()
                    last_time_sync = time.ticks_ms()
                    light_manager.last_time = None
                    light_manager.last_lux = None
                    data = None
                    light_data = None
                    history_target = None
                    last_upload = None

                if is_due(time.ticks_ms(), last_pump_poll, PUMP_POLL_INTERVAL):
                    settle_idle(firebase.read_pump_control())
                    last_pump_poll = time.ticks_ms()

                if is_due(time.ticks_ms(), last_settings, config.SETTINGS_INTERVAL):
                    settings = firebase.read_settings()
                    last_settings = time.ticks_ms()
                    print("Settings Read Success!")

                if is_due(time.ticks_ms(), last_upload, config.UPLOAD_INTERVAL):
                    data = sensors.read_sensors()
                    light_data = None
                    history_target = None
                    print("Sensor Data:", data)
                    if settings is not None:
                        light_data = update_daily_light(data, settings)
                        history_target = settings["targetLight"]
                    firebase.upload_sensor(
                        data["temperature"], data["humidity"],
                        data["soilMoisture"], data["light"], source=data
                    )
                    last_upload = time.ticks_ms()
                    # Automatic conditions are retained as dry-run only until
                    # real hardware and an automatic STOP policy are ready.
                    if (settings is not None and
                        data.get("soilMoistureIsReal") is True and
                        is_due(time.ticks_ms(), last_watering, COOLDOWN) and
                        watering.should_water(data["soilMoisture"], settings)):
                        print("Automatic watering condition met (simulation only)")
                        last_watering = time.ticks_ms()
                        report_event("自動水やり条件成立", "シミュレーションのみ・ポンプOFF")

                if (data is not None and light_data is not None and
                    history_target is not None and
                    light_data["lightDate"] == light_manager.get_japan_date() and
                    is_due(time.ticks_ms(), last_history, config.HISTORY_INTERVAL)):
                    firebase.upload_sensor_history(
                        data["temperature"], data["humidity"],
                        data["soilMoisture"], data["light"], light_data,
                        history_target, source=data
                    )
                    last_history = time.ticks_ms()
                    print("Daily Light History Saved!")

                time.sleep_ms(250)

            except Exception as error:
                watering.stop_pump()
                status_led.off()
                print("Safety Protection: Pump OFF")
                print("System Error:", error)
                try:
                    firebase.upload_pump_status(False)
                except Exception as sync_error:
                    print("Cloud OFF not yet confirmed:", sync_error)
                settings = None
                data = None
                light_data = None
                history_target = None
                last_settings = None
                last_upload = None
                last_pump_poll = None
                light_manager.last_time = None
                light_manager.last_lux = None
                started = False
                print("Retry after 10 seconds")
                time.sleep(10)
    finally:
        watering.stop_pump()
        status_led.off()

run()
