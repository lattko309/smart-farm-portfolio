import sensors
import time

while True:

    try:

        data = sensors.read_sensors()

        for key in data:
            print(key, ":", data[key])

        print("--------------------")

    except Exception as e:
        print("Sensor Error:", e)

    time.sleep(3)