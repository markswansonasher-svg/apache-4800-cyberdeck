// Prints the layout the Blender scene needs, as JSON (build.ps1 reads the echo).
include <parts.scad>
function kv(k, v, last = false) = str("\"", k, "\":", v, last ? "" : ",");
echo(str("JSON{",
    kv("base_depth", base_depth), kv("lid_depth", lid_depth), kv("seal_clear", seal_clear),
    kv("tray", tray), kv("case_in", case_in), kv("tray_r", tray_r),
    kv("k12_pos", k12_pos), kv("k12", k12),
    kv("switch_at", switch_at), kv("switch_sz", switch_sz),
    kv("pi_at", pi_at), kv("pi_case", pi_case),
    kv("fan_box", fan_box), kv("fan_sz", fan_sz), kv("fan_t", fan_t), kv("fan_z", fan_plate_t + fan_lift),
    kv("brick_at", brick_at), kv("brick", brick), kv("bracket_base", bracket_base),
    kv("strip_at", strip_at), kv("strip_demo", strip_demo),
    kv("org_box", org_box), kv("org_h", org_h), kv("org_slot_y", [for (i = [0 : len(org_slots) - 1]) slot_y(i) + org_slots[i] / 2]),
    kv("bins_box", bins_box), kv("bin_w", bin_w), kv("bin_h", bin_h),
    kv("monitor", monitor), kv("mon_thick", mon_thick), kv("mon_thin", mon_thin), kv("foam_t", foam_t),
    kv("front_gap", front_gap, true), "}"));
cube(1);
