import time
import serial


def drain(port, wait=1.0):
    end = time.time() + wait
    chunks = []
    while time.time() < end:
        n = port.in_waiting
        if n:
            chunks.append(port.read(n))
            end = time.time() + 0.2
        else:
            time.sleep(0.04)
    return b"".join(chunks).decode("utf-8", "replace")


def send(port, line, wait=4.0):
    print(">", line)
    port.write((line + "\n").encode("ascii"))
    port.flush()
    print(drain(port, wait), end="")


# Avoid DTR reset so the controller keeps the Z=20 pose from the C-jog bug.
port = serial.Serial()
port.port = "COM12"
port.baudrate = 115200
port.timeout = 0.2
port.dtr = False
port.rts = False
port.open()
time.sleep(0.4)
print("STATUS before recover:")
port.write(b"?")
port.flush()
print(drain(port, 0.6), end="")
send(port, "$X")
send(port, "G21")
send(port, "G90")
send(port, "G0 Z5", wait=8.0)
port.write(b"?")
port.flush()
print(drain(port, 0.6), end="")
port.close()
