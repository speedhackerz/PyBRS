# Tkinter-style UI demo for Roku OS
# Converted by py2brs and rendered by the ui_tk runtime.

from tkinter import *

def on_hello():
    print("Hello button pressed!")

def main():
    root = Tk()
    root.title_set("PyBRS Tkinter Demo")
    label = Label(root, "Hello from Python/Tkinter on Roku!")
    label.pack()
    button = Button(root, "Say Hello", on_hello)
    button.pack()
    entry = Entry(root)
    entry.pack()
    root.mainloop()
