// Prints the measurements the Blender scene needs, as JSON (build.ps1 reads the echo).
include <params.scad>
echo(str("JSON{\"base_depth\":", base_depth, ",\"lid_depth\":", lid_depth, ",\"seal_clear\":", seal_clear,
         ",\"tray\":[", tray[0], ",", tray[1], "],\"case_in\":[", case_in[0], ",", case_in[1], "]}"));
cube(1);
