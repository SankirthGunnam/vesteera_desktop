import time
import serial

def drain(port, wait=1.0):
    end = time.time() + wait
    chunks = []
    while time.time() < end:
        n = port.in_waiting
        if n:
            chunks.append(port.read(n))
            end = time.time() + 0.25
        else:
            time.sleep(0.05)
    return b"".join(chunks).decode("utf-8", "replace")


def main():
    port = serial.Serial("COM12", 115200, timeout=0.2)
    time.sleep(2.0)
    print("BOOT:")
    print(drain(port, 0.8))
    for cmd in [b"$I\n", b"$$\n", b"?"]:
        print("SEND", cmd)
        port.write(cmd)
        port.flush()
        print(drain(port, 1.5))
    port.close()


if __name__ == "__main__":
    main()
