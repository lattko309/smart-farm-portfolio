from machine import Pin
import time

in1 = Pin(16, Pin.OUT, value=0)
in2 = Pin(17, Pin.OUT, value=0)

try:
    print("Motor ON")
    in1.value(1)
    in2.value(0)
    time.sleep(5)
finally:
    in1.value(0)
    in2.value(0)
    print("Motor OFF")