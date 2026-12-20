from machine import Pin
import dht
import time

sensor = dht.DHT22(Pin(4))

time.sleep(2)

while True:
    try:
        sensor.measure()

        temperature = sensor.temperature()
        humidity = sensor.humidity()

        print("Temperature:", temperature, "C")
        print("Humidity:", humidity, "%")
        print("--------------------")

    except Exception as e:
        print("Sensor Error:", e)

    time.sleep(3)