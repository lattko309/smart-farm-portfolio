import time

JST_OFFSET = 9 * 60 * 60

daily_light = 0.0
light_date = ""
last_time = None
last_lux = None

MAX_SAMPLE_GAP = 120

# Reset Daily Light
def reset_daily_light():

    global daily_light
    global light_date
    global last_time
    global last_lux

    daily_light = 0.0
    light_date = get_japan_date()

    last_time = None
    last_lux = None

    print("Daily Light Reset Success!")


# 日本の日付
def get_japan_date():
    t = time.localtime(time.time() + JST_OFFSET)

    return "{:04d}-{:02d}-{:02d}".format(
        t[0], t[1], t[2]
    )


# 光量の積算
def update_light(lux):
    global daily_light
    global light_date
    global last_time
    global last_lux

    today = get_japan_date()
    now = time.ticks_ms()

    # 日付が変わった場合
    if light_date != today:
        daily_light = 0.0
        light_date = today
        last_time = None
        last_lux = None

    # センサー値の確認
    if lux is None or not 0 <= lux <= 100000:
        last_time = None
        last_lux = None
        return daily_light

    # 経過時間から光量を計算
    if last_time is not None:
        elapsed = time.ticks_diff(
            now, last_time
        ) / 1000

        if 0 < elapsed <= MAX_SAMPLE_GAP:
            average_lux = (last_lux + lux) / 2

            daily_light += (
                average_lux * elapsed / 3600
            )

    last_time = now
    last_lux = lux

    return daily_light


# 光量と照明時間の計算
def calculate_light(received, target, lamp_lux):

    if target <= 0 or received < 0:
        raise ValueError("Invalid light data")

    progress = min(
        100.0,
        received / target * 100
    )

    remaining = max(
        0.0,
        target - received
    )

    required_hours = None
    recommended_timer = None

    if remaining == 0:
        required_hours = 0.0
        recommended_timer = 0

    elif lamp_lux > 0:
        required_hours = remaining / lamp_lux

        if required_hours <= 3:
            recommended_timer = 3

        elif required_hours <= 9:
            recommended_timer = 9

        elif required_hours <= 12:
            recommended_timer = 12

        else:
            recommended_timer = -1

    return {
        "dailyLight": round(received, 2),
        "lightProgress": round(progress, 1),
        "remainingLight": round(remaining, 2),
        "requiredLightHours": (
            round(required_hours, 2)
            if required_hours is not None
            else None
        ),
        "recommendedTimer": recommended_timer
    }


# 現在の光量情報
def get_light_data(target, lamp_lux):

    result = calculate_light(
        daily_light,
        target,
        lamp_lux
    )

    result["lightDate"] = light_date

    return result