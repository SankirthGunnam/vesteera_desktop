"""Jog X, Y, Z, then C/E0 one axis at a time."""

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
    time.sleep(0.4)
    print(drain(port, 0.5), end="")
    send(port, "$X")
    send(port, "G21")
    send(port, "G91")
    status(port)

    moves = [
        ("X", "G1 X15 C0 F400", "G1 X-15 C0 F400"),
        ("Y", "G1 Y15 C0 F400", "G1 Y-15 C0 F400"),
        ("Z", "G1 Z3 F200", "G1 Z-3 F200"),
        ("C/E0", "G1 C45 F600", "G1 C-45 F600"),
    ]
    for name, forward, back in moves:
        print(f"--- jog {name} ---")
        send(port, forward, wait=10.0)
        time.sleep(2.0)
        send(port, back, wait=10.0)
        time.sleep(1.5)
        status(port)

    send(port, "G90")
    port.close()
    print("done")


if __name__ == "__main__":
    main()
