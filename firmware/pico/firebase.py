# firebase.py

import network
import time
import urequests
import ujson
import config
import os
import ubinascii

wlan = network.WLAN(network.STA_IF)

id_token = None
token_start = 0
token_lifetime = 3600


# Wi-Fi Connection

def connect_wifi():

    wlan.active(True)

    if wlan.isconnected():
        return True

    print("Connecting Wi-Fi...")

    wlan.connect(
        config.SSID,
        config.WIFI_PASSWORD
    )

    for i in range(30):

        if wlan.isconnected():
            print("Wi-Fi Connected!")
            return True

        time.sleep(1)

    raise RuntimeError("Wi-Fi Connection Failed")


# Firebase Authentication

def login():

    global id_token
    global token_start
    global token_lifetime

    connect_wifi()

    url = (
        "https://identitytoolkit.googleapis.com/v1/"
        "accounts:signInWithPassword?key="
        + config.API_KEY
    )

    data = {
        "email": config.EMAIL,
        "password": config.PASSWORD,
        "returnSecureToken": True
    }

    response = urequests.post(
        url,
        data=ujson.dumps(data),
        headers={
            "Content-Type": "application/json"
        },
        timeout=5
    )

    try:

        result = response.json()

        if response.status_code != 200:
            raise RuntimeError("Firebase Login Failed")

        id_token = result["idToken"]
        token_start = time.ticks_ms()

        token_lifetime = int(
            result.get("expiresIn", 3600)
        )

        print("Firebase Login Success!")

        return id_token

    finally:
        response.close()


# Token Management

def get_token():

    elapsed = time.ticks_diff(
        time.ticks_ms(),
        token_start
    )

    if (
        id_token is None
        or elapsed >= (token_lifetime - 300) * 1000
    ):
        login()

    return id_token


# Request Headers

def get_headers():

    connect_wifi()

    return {
        "Authorization": "Bearer " + get_token(),
        "Content-Type": "application/json"
    }


# Firestore URL

BASE_URL = (
    "https://firestore.googleapis.com/v1/projects/"
    + config.PROJECT_ID
    + "/databases/(default)/documents"
)

DEVICE_URL = BASE_URL + "/" + config.DEVICE_PATH


# Number Value Reader

def read_number(fields, name, default=0):

    field = fields.get(name, {})

    if "doubleValue" in field:
        return float(field["doubleValue"])

    if "integerValue" in field:
        return float(field["integerValue"])

    return default


# Sensor provenance: require explicit boolean values from each sample.
def sensor_source_fields(source):
    fields = {}
    for key in ("temperatureIsReal", "humidityIsReal",
                "soilMoistureIsReal", "lightIsReal"):
        value = source[key]
        if not isinstance(value, bool):
            raise ValueError("Invalid sensor source: " + key)
        fields[key] = {"booleanValue": value}
    return fields


# Sensor Data Upload

def upload_sensor(temperature, humidity, soil, light, source):

    document_path = (
        "projects/" + config.PROJECT_ID
        + "/databases/(default)/documents/"
        + config.DEVICE_PATH
    )

    fields = {
        "temperature": {
            "doubleValue": temperature
        },
        "humidity": {
            "doubleValue": humidity
        },
        "soilMoisture": {
            "doubleValue": soil
        },
        "light": {
            "doubleValue": light
        },
        "online": {
            "booleanValue": True
        }
    }

    fields.update(sensor_source_fields(source))

    data = {
        "writes": [
            {
                "update": {
                    "name": document_path,
                    "fields": fields
                },
                "updateMask": {
                    "fieldPaths": list(fields.keys())
                },
                "updateTransforms": [
                    {
                        "fieldPath": "lastUpdated",
                        "setToServerValue": "REQUEST_TIME"
                    }
                ],
                "currentDocument": {
                    "exists": True
                }
            }
        ]
    }

    response = urequests.post(
        BASE_URL + ":commit",
        data=ujson.dumps(data),
        headers=get_headers(),
        timeout=5
    )

    try:

        if response.status_code != 200:
            raise RuntimeError(response.text)

        print("Sensor Upload Success!")
        print("Heartbeat Updated!")

        return True

    finally:
        response.close()



# Read Settings

def read_settings():

    response = urequests.get(
        DEVICE_URL,
        headers=get_headers(),
        timeout=5
    )

    try:

        if response.status_code != 200:
            raise RuntimeError(response.text)

        fields = response.json()["fields"]

        settings = {
            "autoWatering":
                fields["autoWatering"]["booleanValue"],

            "soilThreshold":
                int(fields["soilThreshold"]["integerValue"]),

            "wateringDuration":
                int(fields["wateringDuration"]["integerValue"]),

            "notificationEnabled":
                fields["notificationEnabled"]["booleanValue"],

            "autoLighting":
                fields.get("autoLighting", {}).get(
                    "booleanValue", False
                ),

            "targetLight":
                read_number(
                    fields, "targetLight", 100000.0
                ),

            "lampLux":
                read_number(
                    fields, "lampLux", 0.0
                ),

            # Manual Pump Control

            "manualPumpRequestId":
                fields["manualPumpRequestId"]["stringValue"],

            "manualPumpDuration":
                int(fields["manualPumpDuration"]["integerValue"]),

            "manualPumpHandledId":
                fields["manualPumpHandledId"]["stringValue"],
            "manualPumpRequestedAt":
                fields.get(
                   "manualPumpRequestedAt", {}
                ).get("timestampValue"),
                        # Manual STOP Control

            "manualStopRequestId":
                fields["manualStopRequestId"]["stringValue"],

            "manualStopHandledId":
                fields["manualStopHandledId"]["stringValue"],

            "manualStopTargetId":
                fields["manualStopTargetId"]["stringValue"],

            "manualStopRequestedAt":
                fields.get(
                    "manualStopRequestedAt", {}
                ).get("timestampValue"),

        }

        print("Settings Read Success!")

        return settings

    finally:
        response.close()



# History Management

def create_history(collection, fields):

    record_id = ubinascii.hexlify(
        os.urandom(12)
    ).decode()

    document_path = (
        "projects/"
        + config.PROJECT_ID
        + "/databases/(default)/documents/"
        + config.DEVICE_PATH
        + "/"
        + collection
        + "/"
        + record_id
    )

    url = BASE_URL + ":commit"

    data = {
        "writes": [
            {
                "update": {
                    "name": document_path,
                    "fields": fields
                },
                "updateTransforms": [
                    {
                        "fieldPath": "timestamp",
                        "setToServerValue": "REQUEST_TIME"
                    }
                ],
                "currentDocument": {
                    "exists": False
                }
            }
        ]
    }

    response = urequests.post(
        url,
        data=ujson.dumps(data).encode("utf-8"),
        headers=get_headers(),
        timeout=5
    )

    try:

        if response.status_code != 200:
            raise RuntimeError(response.text)

        print(collection + " Upload Success!")

        return True

    finally:
        response.close()


# Sensor History

def upload_sensor_history(
    temperature,
    humidity,
    soil,
    light,
    light_data=None,
    target_light=None,
    source=None
):

    fields = {
        "temperature": {
            "doubleValue": temperature
        },
        "humidity": {
            "doubleValue": humidity
        },
        "soilMoisture": {
            "doubleValue": soil
        },
        "light": {
            "doubleValue": light
        },
        "testMode": {
            "booleanValue": config.TEST_MODE
        }
    }

    if source is None:
        raise ValueError("Sensor source is required")

    fields.update(sensor_source_fields(source))

    # Daily Light History

    if light_data is not None and target_light is not None:

        fields["dailyLight"] = {
            "doubleValue": float(
                light_data["dailyLight"]
            )
        }

        fields["targetLight"] = {
            "doubleValue": float(
                target_light
            )
        }

        fields["lightDate"] = {
            "stringValue": light_data["lightDate"]
        }
        fields["dailyLightIsReal"] = {
            "booleanValue": light_data.get("dailyLightIsReal") is True
        }

    return create_history(
        "sensorHistory",
        fields
    )


# Event History

def upload_event(category, title, description):

    fields = {
        "category": {
            "stringValue": category
        },
        "title": {
            "stringValue": title
        },
        "description": {
            "stringValue": description
        }
    }

    return create_history(
        "eventHistory",
        fields
    )


# Grow Light Status
# Legacy function

def upload_light_status(status):

    if not isinstance(status, bool):
        raise ValueError("Invalid light status")

    url = (
        DEVICE_URL
        + "?updateMask.fieldPaths=lightStatus"
    )

    data = {
        "fields": {
            "lightStatus": {
                "booleanValue": status
            }
        }
    }

    response = urequests.request(
        "PATCH",
        url,
        data=ujson.dumps(data),
        headers=get_headers(),
        timeout=5
    )

    try:

        if response.status_code != 200:
            raise RuntimeError(response.text)

        print("Light Status Upload Success!")

        return True

    finally:
        response.close()


# ====================================
# Light Management
# ====================================


# Light Data Upload


# Light Data Upload

def upload_light_data(light_data):

    required_hours = light_data.get(
        "requiredLightHours"
    )

    recommended_timer = light_data.get(
        "recommendedTimer"
    )

    if required_hours is None:
        hours_field = {
            "nullValue": None
        }
    else:
        hours_field = {
            "doubleValue": float(required_hours)
        }

    if recommended_timer is None:
        timer_field = {
            "nullValue": None
        }
    else:
        timer_field = {
            "integerValue": str(
                int(recommended_timer)
            )
        }

    fields = {
        "dailyLight": {
            "doubleValue": float(
                light_data["dailyLight"]
            )
        },

        "lightProgress": {
            "doubleValue": float(
                light_data["lightProgress"]
            )
        },

        "requiredLightHours": hours_field,

        "recommendedTimer": timer_field,

        "lightDate": {
            "stringValue": light_data["lightDate"]
        },

        "dailyLightIsReal": {
            "booleanValue": light_data["dailyLightIsReal"]
        }
    }

    url = (
        DEVICE_URL
        + "?updateMask.fieldPaths=dailyLight"
        + "&updateMask.fieldPaths=lightProgress"
        + "&updateMask.fieldPaths=requiredLightHours"
        + "&updateMask.fieldPaths=recommendedTimer"
        + "&updateMask.fieldPaths=lightDate"
        + "&updateMask.fieldPaths=dailyLightIsReal"
    )

    data = {
        "fields": fields
    }

    response = urequests.request(
        "PATCH",
        url,
        data=ujson.dumps(data),
        headers=get_headers(),
        timeout=5
    )

    try:

        if response.status_code != 200:
            raise RuntimeError(response.text)

        print("Light Data Upload Success!")

        return True

    finally:
        response.close()



# ====================================
# Restore Saved Light Data
# ====================================

def restore_light_data():

    response = urequests.get(
        DEVICE_URL,
        headers=get_headers(),
        timeout=5
    )

    try:

        if response.status_code != 200:
            raise RuntimeError(response.text)

        fields = response.json()["fields"]

        result = {
            "dailyLight": read_number(
                fields,
                "dailyLight",
                0.0
            ),

            "lightDate": fields.get(
                "lightDate", {}
            ).get(
                "stringValue", ""
            ),

            "dailyLightIsReal": fields.get(
                "dailyLightIsReal", {}
            ).get(
                "booleanValue", False
            )
        }

        print("Light Data Restore Success!")

        return result

    finally:
        response.close()


# ====================================
# Manual Pump Control
# ====================================

# Acknowledge Manual Pump Request

def acknowledge_manual_pump(request_id):

    if not isinstance(request_id, str):
        raise ValueError("Invalid request ID")

    if not 1 <= len(request_id) <= 128:
        raise ValueError("Invalid request ID length")

    if request_id == "idle":
        raise ValueError("Idle request")

    url = (
        DEVICE_URL
        + "?updateMask.fieldPaths=manualPumpHandledId"
    )

    data = {
        "fields": {
            "manualPumpHandledId": {
                "stringValue": request_id
            }
        }
    }

    response = urequests.request(
        "PATCH",
        url,
        data=ujson.dumps(data),
        headers=get_headers(),
        timeout=3
    )

    try:

        if response.status_code != 200:
            raise RuntimeError(response.text)

        print("Manual Pump Request Acknowledged!")

        return True

    finally:
        response.close()


# Upload Pump Status

def upload_pump_status(status):

    if not isinstance(status, bool):
        raise ValueError("Invalid pump status")

    url = (
        DEVICE_URL
        + "?updateMask.fieldPaths=pumpStatus"
    )

    data = {
        "fields": {
            "pumpStatus": {
                "booleanValue": status
            }
        }
    }

    response = urequests.request(
        "PATCH",
        url,
        data=ujson.dumps(data),
        headers=get_headers(),
        timeout=3
    )

    try:

        if response.status_code != 200:
            raise RuntimeError(response.text)

        print("Pump Status Updated:", status)

        return True

    finally:
        response.close()

        # ====================================
# Manual STOP Control
# ====================================

def read_stop_request():

    url = (
        DEVICE_URL
        + "?mask.fieldPaths=manualStopRequestId"
        + "&mask.fieldPaths=manualStopHandledId"
        + "&mask.fieldPaths=manualStopTargetId"
        + "&mask.fieldPaths=manualStopRequestedAt"
        + "&mask.fieldPaths=manualPumpRequestId"
        + "&mask.fieldPaths=manualPumpHandledId"
    )

    response = urequests.get(
        url,
        headers=get_headers(),
        timeout=3
    )

    try:

        if response.status_code != 200:
            raise RuntimeError(
                "STOP Read Failed: "
                + str(response.status_code)
            )

        fields = response.json()["fields"]

        return {
            "manualStopRequestId":
                fields["manualStopRequestId"]["stringValue"],

            "manualStopHandledId":
                fields["manualStopHandledId"]["stringValue"],

            "manualStopTargetId":
                fields["manualStopTargetId"]["stringValue"],

            "manualStopRequestedAt":
                fields.get(
                    "manualStopRequestedAt", {}
                ).get("timestampValue"),

            "manualPumpRequestId":
                fields["manualPumpRequestId"]["stringValue"],

            "manualPumpHandledId":
                fields["manualPumpHandledId"]["stringValue"]
        }

    finally:
        response.close()


# Acknowledge Manual STOP Request

def acknowledge_manual_stop(request_id):

    if not isinstance(request_id, str):
        raise ValueError("Invalid STOP request ID")

    if not 1 <= len(request_id) <= 128:
        raise ValueError("Invalid STOP ID length")

    if request_id == "idle":
        raise ValueError("Idle STOP request")

    url = (
        DEVICE_URL
        + "?updateMask.fieldPaths=manualStopHandledId"
    )

    data = {
        "fields": {
            "manualStopHandledId": {
                "stringValue": request_id
            }
        }
    }

    response = urequests.request(
        "PATCH",
        url,
        data=ujson.dumps(data),
        headers=get_headers(),
        timeout=3
    )

    try:

        if response.status_code != 200:
            raise RuntimeError(
                "STOP Acknowledgement Failed: "
                + str(response.status_code)
            )

        print("Manual STOP Request Acknowledged!")

        return True

    finally:
        response.close()





# Atomic LED START control
_CONTROL_TYPES = {
    "manualPumpRequestId": "stringValue",
    "manualPumpHandledId": "stringValue",
    "manualPumpDuration": "integerValue",
    "manualPumpRequestedAt": "timestampValue",
    "pumpStatus": "booleanValue",
    "manualStopRequestId": "stringValue",
    "manualStopHandledId": "stringValue",
    "manualStopTargetId": "stringValue",
    "manualStopRequestedAt": "timestampValue",
}

def read_pump_control():
    url = DEVICE_URL + "?" + "&".join(
        "mask.fieldPaths=" + key for key in _CONTROL_TYPES
    )
    response = urequests.get(url, headers=get_headers(), timeout=3)
    try:
        if response.status_code != 200:
            raise RuntimeError("Pump control read failed: " + str(response.status_code))
        document = response.json()
        fields = document["fields"]
        values = {}
        for key, field_type in _CONTROL_TYPES.items():
            v = fields.get(key, {}).get(field_type)
            if key == "manualPumpDuration" and v is not None:
                v = int(v)
            values[key] = v
        values["updateTime"] = document["updateTime"]
        # Fail closed if the initial command schema is missing.
        for key in ("manualPumpRequestId", "manualPumpHandledId",
                    "manualStopRequestId", "manualStopHandledId",
                    "manualStopTargetId"):
            if not isinstance(values[key], str):
                raise ValueError("Missing control field: " + key)
        if not isinstance(values["pumpStatus"], bool):
            raise ValueError("Missing pump status")
        return values
    finally:
        response.close()

def claim_manual_pump(request_id, update_time):
    if (not isinstance(request_id, str) or request_id == "idle" or
            not 1 <= len(request_id) <= 128):
        raise ValueError("Invalid START request ID")
    if (not isinstance(update_time, str) or len(update_time) < 20 or
            not update_time.endswith("Z")):
        raise ValueError("Invalid updateTime")
    # One commit with a version precondition, never separate ACK and ON.
    data = {
        "writes": [{
            "update": {
                "name": "projects/" + config.PROJECT_ID +
                    "/databases/(default)/documents/" + config.DEVICE_PATH,
                "fields": {
                    "manualPumpHandledId": {"stringValue": request_id},
                    "pumpStatus": {"booleanValue": True}
                }
            },
            "updateMask": {"fieldPaths": ["manualPumpHandledId", "pumpStatus"]},
            "currentDocument": {"updateTime": update_time}
        }]
    }
    response = urequests.post(
        BASE_URL + ":commit", data=ujson.dumps(data),
        headers=get_headers(), timeout=3
    )
    try:
        if response.status_code != 200:
            print("Atomic START Commit Failed:", response.status_code)
            return False
        result = response.json()
        writes = result.get("writeResults")
        if not isinstance(writes, list) or len(writes) != 1:
            raise RuntimeError("Uncertain START commit response")
        if not isinstance(writes[0].get("updateTime"), str):
            raise RuntimeError("Uncertain START commit updateTime")
        print("Atomic START Commit: SUCCESS")
        return True
    finally:
        response.close()
