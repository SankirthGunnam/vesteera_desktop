"""Stream the bench square so C/E0 can be watched at each corner."""

import time
from pathlib import Path

import serial

ROOT = Path(__file__).resolve().parents[1]
JOB = ROOT / "examples" / "square.nc"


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


def send(port, line, wait=20.0):
    print(">", line)
    port.write((line + "\n").encode("ascii"))
    port.flush()
    reply = drain(port, wait)
    print(reply, end="" if reply.endswith("\n") else "\n")
    if "error" in reply:
        raise SystemExit(f"controller error on: {line}")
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
    send(port, "G90")
    send(port, "G92 X0 Y0")

    for raw in JOB.read_text(encoding="utf-8").splitlines():
        line = raw.split(";")[0].strip()
        if not line:
            continue
        # Slow the cut so each C turn is easy to see.
        if line.startswith("G1 F"):
            line = "G1 F400"
        send(port, line, wait=25.0)
        port.write(b"?")
        port.flush()
        print(drain(port, 0.5), end="")

    port.close()
    print("done")


if __name__ == "__main__":
    main()
