import config

# 照明設定（テスト用）
START_HOUR = 6
END_HOUR = 20

LIGHT_ON_THRESHOLD = 5000
LIGHT_OFF_THRESHOLD = 8000

light_status = False


def should_light(lux, hour, auto_lighting):
    if not auto_lighting:
        return False

    if not START_HOUR <= hour < END_HOUR:
        return False

    if lux is None or not 0 <= lux <= 100000:
        return False

    if lux < LIGHT_ON_THRESHOLD:
        return True

    if lux >= LIGHT_OFF_THRESHOLD:
        return False

    return light_status


def set_light(status):
    global light_status

    if not config.TEST_MODE:
        raise RuntimeError("Real light is not configured")

    if status == light_status:
        return False

    light_status = status

    if status:
        print("TEST MODE: Grow Light ON")
    else:
        print("TEST MODE: Grow Light OFF")

    return True


def check_lighting(lux, hour, auto_lighting):
    target = should_light(
        lux, hour, auto_lighting
    )

    return set_light(target)