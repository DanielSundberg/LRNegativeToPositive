#!/usr/bin/env python3
"""Open a rendered scan and return the RGB value at the clicked pixel."""
import sys
import tkinter as tk
from PIL import Image, ImageTk


def main():
    if len(sys.argv) != 3:
        raise SystemExit("Usage: negative_base_picker.py IMAGE RESULT")
    image_path, result_path = sys.argv[1:]
    source = Image.open(image_path).convert("RGB")
    source_width, source_height = source.size
    display = source.copy()
    resampling = getattr(Image, "Resampling", Image)
    display.thumbnail((1100, 760), resampling.LANCZOS)
    display_width, display_height = display.size

    root = tk.Tk()
    root.title("Pick clear film base color")
    root.resizable(False, False)
    photo = ImageTk.PhotoImage(display)
    canvas = tk.Canvas(root, width=display_width, height=display_height,
                       highlightthickness=0, cursor="crosshair")
    canvas.pack(padx=10, pady=(10, 4))
    canvas.create_image(0, 0, image=photo, anchor="nw")
    status = tk.StringVar(value="Click a point to copy its RGB value. Esc cancels.")
    tk.Label(root, textvariable=status, anchor="w").pack(fill="x", padx=10, pady=4)

    def coordinates(event):
        x = max(0, min(source_width - 1, int(event.x * source_width / display_width)))
        y = max(0, min(source_height - 1, int(event.y * source_height / display_height)))
        return x, y

    def show_color(event):
        x, y = coordinates(event)
        status.set("RGB: %s at (%s, %s) - click to use" % (source.getpixel((x, y)), x, y))

    def pick(event):
        x, y = coordinates(event)
        red, green, blue = source.getpixel((x, y))
        with open(result_path, "w", encoding="ascii") as output:
            output.write("%d,%d,%d" % (red, green, blue))
        root.destroy()

    canvas.bind("<Motion>", show_color)
    canvas.bind("<Button-1>", pick)
    tk.Button(root, text="Cancel", command=root.destroy).pack(pady=(2, 10))
    root.bind("<Escape>", lambda _event: root.destroy())
    root.mainloop()


if __name__ == "__main__":
    main()
