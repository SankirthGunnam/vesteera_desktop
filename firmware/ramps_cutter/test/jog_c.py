"""Jog only C/E0 so the blade-angle motor can be watched."""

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


def send(port, line, wait=8.0):
    print(">", line)
    port.write((line + "\n").encode("ascii"))
    port.flush()
    reply = drain(port, wait)
    print(reply, end="" if reply.endswith("\n") else "\n")
    return reply


port = serial.Serial()
port.port = "COM12"
port.baudrate = 115200
port.timeout = 0.2
port.dtr = False
port.rts = False
port.open()
time.sleep(0.4)
print(drain(port, 0.5), end="")
send(port, "$X")
send(port, "G21")
send(port, "G91")
port.write(b"?")
port.flush()
print(drain(port, 0.6), end="")
print("--- C +90 deg ---")
send(port, "G1 C90 F600", wait=8.0)
time.sleep(1.5)
port.write(b"?")
port.flush()
print(drain(port, 0.6), end="")
print("--- C -90 deg ---")
send(port, "G1 C-90 F600", wait=8.0)
time.sleep(1.0)
port.write(b"?")
port.flush()
print(drain(port, 0.6), end="")
send(port, "G90")
port.close()
print("done")
