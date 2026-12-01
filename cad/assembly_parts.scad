// Exports one group of printed parts (or a case shell), placed in the case, for the
// Blender scene. build.ps1 runs it with -D which="..." for each group.
// The devices themselves are modelled in detail by blender_scene.py.
include <parts.scad>
which = "printed";

if (which == "printed") {        // dark PLA: guides + brackets
    guides_around(k12_pos, k12);
    guides_around(switch_at, switch_sz);
    guides_around(pi_at, pi_case);
    for (x = [brick_at[0] + 8, brick_at[0] + brick[0] - 8 - bracket_len])
        translate([x, brick_at[1] + brick[1] / 2, 0]) u_bracket(brick_inner, brick_bracket_h);
    for (x = [strip_at[0] + 8, strip_at[0] + strip_demo[0] - 8 - bracket_len])
        translate([x, strip_at[1] + strip_demo[1] / 2, 0]) u_bracket(strip_inner, strip_bracket_h);
}
if (which == "accent") {         // accent PLA: fan stand + cable organizer
    translate([fan_box[0], fan_box[1], 0]) fan_stand();
    translate([org_box[0], org_box[1], 0]) cable_organizer_standing();
}
if (which == "bins") {
    translate([bins_box[0], bins_box[1], 0]) storage_bin();
    translate([bins_box[0] + bin_w + 2, bins_box[1], 0]) storage_bin();
}
// monitor clips in lid coordinates (lid inside surface at z = 0)
case_off = [-(case_in[0] - tray[0]) / 2, -(case_in[1] - tray[1]) / 2];
mon_off = [case_off[0] + (case_in[0] - monitor[0]) / 2, case_off[1] + (case_in[1] - monitor[1]) / 2];
if (which == "clips") {
    translate([mon_off[0], mon_off[1], 0]) lid_clip_placed("BL");
    translate([mon_off[0] + monitor[0], mon_off[1], 0]) lid_clip_placed("BR");
    translate([mon_off[0], mon_off[1] + monitor[1], 0]) lid_clip_placed("TL");
    translate([mon_off[0] + monitor[0], mon_off[1] + monitor[1], 0]) lid_clip_placed("TR");
}
// case shells (4 mm walls, tapered base). Base: floor at z = 0.
if (which == "case_base") difference() {
    hull() {
        translate([0, 0, -4]) linear_extrude(0.01) offset(r = 4) rrect(tray, tray_r);
        translate([case_off[0], case_off[1], base_depth]) linear_extrude(0.01) offset(r = 4) rrect(case_in, tray_r);
    }
    hull() {
        linear_extrude(0.01) rrect(tray, tray_r);
        translate([case_off[0], case_off[1], base_depth + 0.02]) linear_extrude(0.01) rrect(case_in, tray_r);
    }
}
// Lid in lid coordinates: inside top surface at z = 0, rim at z = lid_depth.
if (which == "case_lid") translate([case_off[0], case_off[1], 0]) difference() {
    translate([0, 0, -4]) linear_extrude(lid_depth + 4) offset(r = 4) rrect(case_in, tray_r);
    linear_extrude(lid_depth + 1) rrect(case_in, tray_r);
}
