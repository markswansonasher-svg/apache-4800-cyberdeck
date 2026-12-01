// Exports one group of the assembly, placed in the case, for the Blender scene.
// build.ps1 runs it with -D which="..." for each group (see blender_scene.py).
include <parts.scad>
which = "tiles";
z = tile_t;

module hwbox(pos, size, zz) translate([pos[0], pos[1], zz]) cube(size);

if (which == "tiles")
    for (c = [0 : tile_cols - 1]) for (r = [0 : tile_rows - 1]) floor_tile_placed(c, r);
if (which == "holders") {
    translate([plinth_box[0], plinth_box[1], z]) k12_plinth();
    translate([pi_box[0], pi_box[1], z]) pi_cradle();
    translate([brick_box[0], brick_box[1], z]) brick_cradle();
    translate([strip_box[0], strip_box[1], z]) strip_bay_half();
    translate([strip_box[0] + bw(strip_box), strip_box[3], z]) rotate(180) strip_bay_half();
}
if (which == "accent") {
    translate([fan_box[0], fan_box[1], z]) fan_stand();
    translate([org_box[0], org_box[1], z]) cable_organizer_standing();
}
if (which == "bins") {
    translate([bins_box[0], bins_box[1], z]) storage_bin();
    translate([bins_box[0] + bin_w + 2, bins_box[1], z]) storage_bin();
}
if (which == "clips") {
    ox = (case_in[0] - monitor[0]) / 2 - (case_in[0] - tray[0]) / 2;
    oy = (case_in[1] - monitor[1]) / 2 - (case_in[1] - tray[1]) / 2;
    translate([ox, oy, 0]) lid_clip_placed("BL");
    translate([ox + monitor[0], oy, 0]) lid_clip_placed("BR");
    translate([ox, oy + monitor[1], 0]) lid_clip_placed("TL");
    translate([ox + monitor[0], oy + monitor[1], 0]) lid_clip_placed("TR");
}
// case shells (approximate: 4 mm walls, tapered base). Base: floor at z = 0.
case_off = [-(case_in[0] - tray[0]) / 2, -(case_in[1] - tray[1]) / 2];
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
// hardware stand-ins (real sizes)
if (which == "hw_pc")     hwbox(k12_pos, k12, z + plinth_h);
if (which == "hw_pi")     hwbox([pi_box[0] + (bw(pi_box) - pi_case[0]) / 2, pi_box[1] + (bd(pi_box) - pi_case[1]) / 2], pi_case, z + pi_floor);
if (which == "hw_switch") hwbox([switch_box[0] + (bw(switch_box) - switch_sz[0]) / 2, switch_box[1] + (bd(switch_box) - switch_sz[1]) / 2], switch_sz, z);
if (which == "hw_brick")  hwbox([brick_box[0] + (bw(brick_box) - brick[0]) / 2, brick_box[1] + power_wall_t + 0.5], brick, z + power_floor + brick_rib_h);
if (which == "hw_strip")  hwbox([strip_box[0] + 20, strip_box[1] + power_wall_t + 3], [200, 64, 40], z + power_floor);
if (which == "hw_fan")    translate([fan_box[0] + (bw(fan_box) - fan_sz) / 2, fan_box[1] + (bd(fan_box) - fan_sz) / 2, z + fan_plate_t + fan_lift])
                              difference() { cube([fan_sz, fan_sz, fan_t]); translate([fan_sz / 2, fan_sz / 2, -1]) cylinder(d = fan_sz - 4, h = fan_t + 2); }
if (which == "hw_fan_hub") translate([fan_box[0] + bw(fan_box) / 2, fan_box[1] + bd(fan_box) / 2, z + fan_plate_t + fan_lift])
                              cylinder(d = 30, h = fan_t);
// the monitor, lying in the lid (lid coordinates: lid floor at z = 0, screen facing +z)
if (which == "hw_monitor") {
    ox = (case_in[0] - monitor[0]) / 2 - (case_in[0] - tray[0]) / 2;
    oy = (case_in[1] - monitor[1]) / 2 - (case_in[1] - tray[1]) / 2;
    translate([ox, oy, foam_t]) hull() {
        cube([monitor[0], 1, thick_edge == "bottom" ? mon_thick : mon_thin]);
        translate([0, monitor[1] - 1, 0]) cube([monitor[0], 1, thick_edge == "bottom" ? mon_thin : mon_thick]);
    }
}
