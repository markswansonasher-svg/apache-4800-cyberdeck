// Assembly preview: every printed part placed in the case (floor at z = 0).
// Open in OpenSCAD and press F5, or build.cmd renders assembly_top.png / assembly_3d.png.
// Grey see-through boxes = the real hardware. Red = keep-clear zones (plugs, cables).
include <parts.scad>

show_hardware = true;
module hw(pos, size, z = 0) { if (show_hardware) color([0.6, 0.6, 0.65, 0.5]) translate([pos[0], pos[1], z]) cube(size); }

// case floor and rim outline
color([0.2, 0.2, 0.22]) translate([0, 0, -1]) linear_extrude(1) rrect(tray, tray_r);
color([0.15, 0.15, 0.17]) translate([-(case_in[0] - tray[0]) / 2, -(case_in[1] - tray[1]) / 2, -2])
    linear_extrude(1) difference() { offset(r = 8) rrect(case_in, tray_r); rrect(case_in, tray_r); }

color([0.11, 0.11, 0.13]) {
    guides_around(k12_pos, k12);
    guides_around(switch_at, switch_sz);
    guides_around(pi_at, pi_case);
    for (x = [brick_at[0] + 8, brick_at[0] + brick[0] - 8 - bracket_len])
        translate([x, brick_at[1] + brick[1] / 2, 0]) u_bracket(brick_inner, brick_bracket_h);
    for (x = [strip_at[0] + 8, strip_at[0] + strip_demo[0] - 8 - bracket_len])
        translate([x, strip_at[1] + strip_demo[1] / 2, 0]) u_bracket(strip_inner, strip_bracket_h);
}
color([0.16, 0.62, 0.85]) {
    translate([fan_box[0], fan_box[1], 0]) fan_stand();
    translate([org_box[0], org_box[1], 0]) cable_organizer_standing();
}
color([0.45, 0.35, 0.6]) {
    translate([bins_box[0], bins_box[1], 0]) storage_bin();
    translate([bins_box[0] + bin_w + 2, bins_box[1], 0]) storage_bin();
}

hw(k12_pos, k12);
hw(switch_at, switch_sz);
hw(pi_at, pi_case);
hw(brick_at, brick, bracket_base);
hw(strip_at, strip_demo, bracket_base);
hw([fan_box[0] + (bw(fan_box) - fan_sz) / 2, fan_box[1] + (bd(fan_box) - fan_sz) / 2], [fan_sz, fan_sz, fan_t], fan_plate_t + fan_lift);

color([1, 0.3, 0.3, 0.25]) {
    translate([4, 4, 0]) cube([k12_pos[0] + k12[0] - 4, front_gap - 6, 1]);                     // plug room, front
    translate([k12_pos[0], k12_pos[1] + k12[1] + 2, 0]) cube([k12[0], brick_at[1] - k12_pos[1] - k12[1] - 4, 1]);   // behind the PC
}
