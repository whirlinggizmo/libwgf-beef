// An application's entry on Android, linked by tools/android.py. libwgf's sokol_main calls the
// application's C main, and BeefBuild doesn't write one for a static library: it exports
// BeefStart, which starts Beef's runtime and runs Program.Main without stopping the runtime.
// wgf_app_run returns on Android, as on the web, so BeefStart returns while the window runs.
//
// Until libwgf reads an autopilot from the activity's intent, an argument --autopilot=PATH
// (from the intent's args) sets LIBWGF_AUTOPILOT, which the native autopilot reads.

#include <stdlib.h>
#include <string.h>

int BeefStart(int argc, char **argv);

int main(int argc, char **argv)
{
    static const char option[] = "--autopilot=";
    for (int i = 1; i < argc; i++) {
        if (strncmp(argv[i], option, sizeof option - 1) == 0)
            setenv("LIBWGF_AUTOPILOT", argv[i] + sizeof option - 1, 1);
    }
    return BeefStart(argc, argv);
}
