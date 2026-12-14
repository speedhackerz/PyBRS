# Hello World example for Py2Brs
# Run: python -m py2brs.cli examples/hello.py -o build/hello.brs

def main():
    name = "Roku"
    print("Hello from Python on " + name + "!")
    numbers = [1, 2, 3, 4, 5]
    total = 0
    for n in numbers:
        total = total + n
    print("Sum: " + str(total))

    for i in range(5):
        print("Count: " + str(i))
