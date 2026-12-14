/* Hello World example for C2Brs
 * Run: python -m c2brs.cli examples/hello.c -o build/hello.brs
 */
#include <stdio.h>

int main() {
    int i;
    int total = 0;
    printf("Hello from C on Roku!\n");
    for (i = 0; i < 5; i++) {
        total = total + i;
        printf("i=%d total=%d\n", i, total);
    }
    return 0;
}
