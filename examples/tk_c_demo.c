/* C Tk-equivalent demo for Roku OS
 * Uses the ui_tkc runtime (Tkinter-equivalent for C).
 */
#include <stdio.h>
#include "tk.h"

int main() {
    void* app = tkc_window("PyBRS C-Tk Demo");
    tkc_label(app, "Hello from C on Roku!");
    tkc_label(app, "This UI uses the C Tk-equivalent runtime.");
    tkc_button(app, "OK", NULL);
    tkc_run(app);
    return 0;
}
