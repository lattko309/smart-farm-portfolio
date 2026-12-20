
# watering.py

import time
import config
from machine import Pin


# MOSFET Control Pin
PUMP_PIN = 16

pump = Pin(PUMP_PIN, Pin.OUT, value=0)
# Non-blocking watering state

watering_active = False
watering_started_at = None
watering_duration_ms = 0


# Pump OFF

def stop_pump():

    global watering_active
    global watering_started_at
    global watering_duration_ms

    pump.value(0)

    watering_active = False
    watering_started_at = None
    watering_duration_ms = 0


# Check Watering Condition

def should_water(soil, settings):

    if not settings["autoWatering"]:
        return False

    threshold = settings["soilThreshold"]

    if not 0 <= soil <= 100:
        return False

    if not 10 <= threshold <= 60:
        return False

    return soil < threshold


# Watering Test

def start_watering(duration):

    stop_pump()

    if not isinstance(duration, int):
        raise ValueError("Invalid duration type")

    if not 1 <= duration <= 10:
        raise ValueError("Invalid watering duration")

    if not config.TEST_MODE:
        raise RuntimeError(
            "Real pump is not configured"
        )

    print("TEST MODE: MOSFET ON")

    try:

        pump.value(1)

        for i in range(duration):

            print("Watering Test:", i + 1, "sec")

            time.sleep(1)

    finally:

        stop_pump()

        print("TEST MODE: MOSFET OFF")

    return True


# Manual Watering Test

def manual_watering(duration=5):

    print("Manual Watering Test")

    return start_watering(duration)


# Automatic Watering Control

def check_watering(soil, settings):

    if should_water(soil, settings):

        print("Soil moisture is low")

        return start_watering(
            settings["wateringDuration"]
        )

    print("Watering not required")

    return False


# Non-blocking watering control

def start_watering_async(duration):

    global watering_active
    global watering_started_at
    global watering_duration_ms

    if watering_active:
        return False

    stop_pump()

    if type(duration) is not int:
        raise ValueError("Invalid duration type")

    if not 1 <= duration <= 10:
        raise ValueError("Invalid watering duration")

    if not config.TEST_MODE:
        raise RuntimeError(
            "Real pump is not configured"
        )

    watering_duration_ms = duration * 1000
    watering_started_at = time.ticks_ms()
    watering_active = True

    try:
        pump.value(1)

        print("NON-BLOCKING: MOSFET ON")
        print("Duration:", duration, "sec")

        return True

    except BaseException:
        stop_pump()
        raise


# Check current watering state

def is_watering():

    return watering_active


# Check watering timer

def update_watering():

    if not watering_active:
        return False

    elapsed = time.ticks_diff(
        time.ticks_ms(),
        watering_started_at
    )

    if elapsed >= watering_duration_ms:

        stop_pump()

        print("NON-BLOCKING: MOSFET OFF")
        print("Watering timer completed")

        return True

    return False


# Remaining watering time

def get_remaining_seconds():

    if not watering_active:
        return 0

    elapsed = time.ticks_diff(
        time.ticks_ms(),
        watering_started_at
    )

    remaining = max(
        0,
        watering_duration_ms - elapsed
    )

    return (remaining + 999) // 1000
