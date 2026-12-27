"""Small bench jogs for X, Y, Z, and C (E0). Watch the motors."""

import time
import serial

PORT = "COM12"
BAUD = 115200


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


def send(port, line, wait=2.0):
    print(f"> {line}")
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
    port = serial.Serial(PORT, BAUD, timeout=0.2)
    time.sleep(2.0)
    print(drain(port, 0.8), end="")
    send(port, "$X")
    send(port, "G21")
    send(port, "G91")
    status(port)

    moves = [
        ("X", "X8", "X-8", 3.0),
        ("Y", "Y8", "Y-8", 3.0),
        ("Z", "Z2", "Z-2", 3.0),
        ("C/E0", "C45", "C-45", 3.0),
    ]
    for name, forward, back, pause in moves:
        print(f"--- jog {name} ---")
        send(port, f"$J=G91 G21 {forward} F600", wait=8.0)
        time.sleep(pause)
        send(port, f"$J=G91 G21 {back} F600", wait=8.0)
        time.sleep(1.0)
        status(port)

    send(port, "G90")
    status(port)
    port.close()
    print("done")


if __name__ == "__main__":
    main()
