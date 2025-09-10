import PySimpleGUI as sg
import serial
from serial.tools import list_ports
import time
import threading
import queue

# --- Global variables ---
s = None
alive = threading.Event()
rx_q = queue.Queue()


def get_com_ports():
    """Returns a list of available COM ports."""
    return [p.device for p in list_ports.comports()]


def reader_thread():
    """Reads from the serial port in the background."""
    global s
    while alive.is_set() and s and s.is_open:
        try:
            line = s.readline()
            if line:
                rx_q.put(line.decode('ascii', errors='ignore').strip())
        except serial.SerialException:
            break
        time.sleep(0.01)


def send_command(char_to_send):
    """Sends a single character or a string to the MCU."""
    if s and s.is_open:
        s.write(bytes(char_to_send, 'ascii'))
        time.sleep(0.05)


def main():
    global s
    global alive

    # --- GUI Layout Definition ---
    connection_frame = [
        sg.Combo(values=get_com_ports(), default_value=get_com_ports()[0] if get_com_ports() else "", size=(15, 1),
                 key='-PORTS-'),
        sg.Button("↻", key='-REFRESH-'),
        sg.Text("Baud:"),
        sg.Input("115200", size=(10, 1), key='-BAUD-'),
        sg.Button("Connect", key='-CONNECT-')
    ]

    command_frame = [
        # ✨ FIX: Keys now match the ASM code's expectations
        sg.Button('1. Count Up', key='-CMD1-', size=(15, 1)),
        sg.Button('2. Count Down', key='-CMD2-', size=(15, 1)),
        sg.Button('3. Clear LEDs', key='-CMD3-', size=(15, 1)),
        sg.Button('4. Send Message', key='-CMD4-', size=(15, 1), tooltip="Press KEY1 on board after clicking")
    ]

    layout = [
        [sg.Frame('Connection', [connection_frame])],
        [sg.Frame('MCU Commands', [command_frame])],
        [sg.Text("Log:")],
        [sg.Output(size=(60, 10), key='-OUTPUT-')],
        [sg.Text("Status:"), sg.Text("Disconnected", key='-STATUS-', size=(40, 1), text_color='red')]
    ]

    window = sg.Window("MIPS MCU - Minimal Control Panel", layout)

    # --- Main Event Loop ---
    while True:
        event, values = window.read(timeout=100)

        try:
            message = rx_q.get_nowait()
            print(f"MCU -> {message}")
        except queue.Empty:
            pass

        if event == sg.WIN_CLOSED:
            break

        if event == '-REFRESH-':
            window['-PORTS-'].update(values=get_com_ports())

        elif event == '-CONNECT-':
            if s and s.is_open:
                alive.clear()
                s.close()
                window['-CONNECT-'].update(text="Connect")
                window['-STATUS-'].update("Disconnected", text_color='red')
            else:
                port = values['-PORTS-']
                baud = values['-BAUD-']
                if not port:
                    sg.popup_error("Please select a COM port.")
                    continue
                try:
                    s = serial.Serial(port, baudrate=int(baud), timeout=1)
                    s.reset_input_buffer()
                    s.reset_output_buffer()
                    alive.set()
                    threading.Thread(target=reader_thread, daemon=True).start()
                    window['-CONNECT-'].update(text="Disconnect")
                    window['-STATUS-'].update(f"Connected to {port}", text_color='green')
                except Exception as e:
                    sg.popup_error(f"Failed to connect:\n{e}")

        # ✨ FIX: Logic now sends the correct character for each button
        elif event == '-CMD1-':  # Count Up
            print("PC -> MCU: Sending command '1' (Count Up)")
            send_command('2')

        elif event == '-CMD2-':  # Count Down
            print("PC -> MCU: Sending command '2' (Count Down)")
            send_command('3')

        elif event == '-CMD3-':  # Clear LEDs
            print("PC -> MCU: Sending command '3' (Clear LEDs)")
            send_command('1')

        elif event == '-CMD4-':  # Send Message
            print("PC -> MCU: Sending command '4' (Listen Mode)")
            print("Now press KEY1 on your FPGA board to send a message.")
            send_command('4')

    # --- Cleanup ---
    if s and s.is_open:
        alive.clear()
        s.close()
    window.close()


if __name__ == '__main__':
    main()