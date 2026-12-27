"""Jog only Y so the motor can be watched. C is held still."""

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


def send(port, line, wait=6.0):
    print(">", line)
    port.write((line + "\n").encode("ascii"))
    port.flush()
    reply = drain(port, wait)
    print(reply, end="" if reply.endswith("\n") else "\n")
    return reply


def status(port):
    port.write(b"?")
    port.flush()
    reply = drain(port, 0.6)
    print(reply, end="" if reply.endswith("\n") else "\n")
    return reply


def main():
    port = serial.Serial()
    port.port = "COM12"
    port.baudrate = 115200
    port.timeout = 0.2
    port.dtr = False
    port.rts = False
    port.open()
    time.sleep(0.5)
    print(drain(port, 0.6), end="")
    send(port, "$X")
    send(port, "G21")
    send(port, "G91")
    status(port)

    print("--- Y +15 mm, slow ---")
    send(port, "G1 Y15 C0 F300", wait=10.0)
    time.sleep(2.0)
    status(port)

    print("--- Y -15 mm, slow ---")
    send(port, "G1 Y-15 C0 F300", wait=10.0)
    time.sleep(2.0)
    status(port)

    print("--- Y back and forth ---")
    for i in range(3):
        print(f"cycle {i + 1}")
        send(port, "G1 Y10 C0 F600", wait=8.0)
        time.sleep(1.2)
        send(port, "G1 Y-10 C0 F600", wait=8.0)
        time.sleep(1.2)
    status(port)
    send(port, "G90")
    port.close()
    print("done")


if __name__ == "__main__":
    main()
