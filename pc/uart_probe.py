r"""UART 핀 확인용: PC 에서 보드 쪽으로 0x55 를 계속 보낸다.

params.vh 의 UART_PROBE 를 1 로 빌드해 올린 상태(확인 모드)로 실행한다. PC 신호가 들어오는 핀의 LED 가 켜진다.
    LED1 = A3, LED2 = A5 (9핀 시리얼 단자),  LED3 = F6, LED4 = C6 (USB 시리얼)
FPGA 는 같은 단자의 다른 핀으로 보내야 한다. 그 핀 번호를 params.vh 의 UART_PIN 에 적고 UART_PROBE 를 0 으로 되돌린다.
뷰어와 같은 포트를 쓰므로 뷰어는 끄고 실행한다.

사용:  py pc\uart_probe.py COM5
필요:  pip install pyserial
"""
import argparse
import time


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawTextHelpFormatter)
    ap.add_argument("port")
    ap.add_argument("--baud", type=int, default=19200)
    ap.add_argument("--seconds", type=float, default=30)
    a = ap.parse_args()

    import serial
    with serial.Serial(a.port, a.baud, timeout=0) as ser:
        print(f"{a.port} 로 0x55 를 {a.seconds:.0f}초 동안 보냅니다. 보드의 LED1~4 를 보세요. (Ctrl+C 로 중단)")
        end = time.time() + a.seconds
        got = 0
        try:
            while time.time() < end:
                ser.write(b"\x55" * 64)
                got += len(ser.read(ser.in_waiting or 1))
                time.sleep(0.02)
        except KeyboardInterrupt:
            pass
        print(f"끝. 그동안 보드에서 받은 바이트: {got}")


if __name__ == "__main__":
    main()
