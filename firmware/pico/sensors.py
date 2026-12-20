
# sensors.py

import config
import time
import dht

from machine import Pin, ADC, I2C


# =================================
# DHT22 Initialization
# =================================

dht_sensor = None

if config.DHT22_ENABLED:

    dht_sensor = dht.DHT22(
        Pin(config.DHT22_PIN)
    )

    time.sleep(2)


# =================================
# Soil Sensor Initialization
# =================================

soil_sensor = None

if config.SOIL_SENSOR_ENABLED:

    soil_sensor = ADC(
        Pin(config.SOIL_SENSOR_PIN)
    )


# =================================
# BH1750 Initialization
# =================================

i2c = None

if config.BH1750_ENABLED:

    i2c = I2C(
        config.BH1750_I2C_ID,
        sda=Pin(config.BH1750_SDA_PIN),
        scl=Pin(config.BH1750_SCL_PIN),
        freq=100000
    )


# =================================
# Read DHT22
# =================================

def read_dht22():

    dht_sensor.measure()

    temperature = round(
        dht_sensor.temperature(), 1
    )

    humidity = round(
        dht_sensor.humidity(), 1
    )

    if not -40 <= temperature <= 80:
        raise ValueError("Invalid temperature")

    if not 0 <= humidity <= 100:
        raise ValueError("Invalid humidity")

    return temperature, humidity


# =================================
# Read Soil Moisture
# =================================

def read_soil():

    total = 0

    for i in range(10):

        total += soil_sensor.read_u16()

        time.sleep_ms(20)

    raw = total / 10

    dry = config.SOIL_DRY
    wet = config.SOIL_WET

    if dry <= wet:
        raise ValueError("Invalid soil calibration")

    moisture = (
        (dry - raw) / (dry - wet)
    ) * 100

    moisture = max(
        0, min(100, moisture)
    )

    moisture = round(moisture, 1)

    print("Soil Raw:", raw)

    return moisture


# =================================
# Read BH1750 Light
# =================================

def read_bh1750():

    address = config.BH1750_ADDRESS

    if address not in i2c.scan():

        raise RuntimeError(
            "BH1750 not found"
        )

    # Power ON
    i2c.writeto(address, b'\x01')

    # One-time High Resolution Mode
    i2c.writeto(address, b'\x20')

    time.sleep_ms(180)

    result = i2c.readfrom(address, 2)

    raw = (result[0] << 8) | result[1]

    lux = raw / 1.2

    return round(lux, 2)


# =================================
# Read All Real Sensors
# =================================

def read_real_sensors():

    temperature, humidity = read_dht22()

    soil = read_soil()

    light = read_bh1750()

    return {

        "temperature": temperature,
        "humidity": humidity,
        "soilMoisture": soil,
        "light": light,

        "temperatureIsReal": True,
        "humidityIsReal": True,
        "soilMoistureIsReal": True,
        "lightIsReal": True
    }


# =================================
# Main Sensor Function
# =================================

def read_sensors():

    return read_real_sensors()
