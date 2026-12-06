// An application's entry on Android, linked by tools/android.py. libwgf's sokol_main calls the
// application's C main, and BeefBuild doesn't write one for a static library: it exports
// BeefStart, which starts Beef's runtime and runs Program.Main without stopping the runtime.
// wgf_app_run returns on Android, as on the web, so BeefStart returns while the window runs.

int BeefStart(int argc, char **argv);

int main(int argc, char **argv)
{
    return BeefStart(argc, argv);
}
