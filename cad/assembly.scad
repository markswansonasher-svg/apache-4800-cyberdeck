// Assembly preview: every printed part placed in the case.
// Open in OpenSCAD and press F5, or build.cmd renders assembly_top.png / assembly_3d.png.
// Grey see-through boxes = the real hardware. Red = keep-clear zones (plugs, exhaust).
include <parts.scad>

show_hardware = true;

module hw(pos, size, z) { if (show_hardware) color([0.6, 0.6, 0.65, 0.5]) translate([pos[0], pos[1], z]) cube(size); }

// case interior outline at the rim
color([0.15, 0.15, 0.17]) translate([-(case_in[0] - tray[0]) / 2, -(case_in[1] - tray[1]) / 2, -2])
    linear_extrude(1) difference() { offset(r = 8) rrect(case_in, tray_r); rrect(case_in, tray_r); }

// floor tiles (with dovetail tabs and the switch holder built in)
for (c = [0 : tile_cols - 1]) for (r = [0 : tile_rows - 1])
    color(((c + r) % 2 == 0) ? [0.23, 0.23, 0.26] : [0.30, 0.30, 0.34]) floor_tile_placed(c, r);

z = tile_t;
color([0.11, 0.11, 0.13]) {
    translate([plinth_box[0], plinth_box[1], z]) k12_plinth();
    translate([pi_box[0], pi_box[1], z]) pi_cradle();
    translate([brick_box[0], brick_box[1], z]) brick_cradle();
    translate([strip_box[0], strip_box[1], z]) strip_bay_half();
    translate([strip_box[0] + bw(strip_box), strip_box[3], z]) rotate(180) strip_bay_half();
}
color([0.16, 0.62, 0.85]) {
    translate([fan_box[0], fan_box[1], z]) fan_stand();
    translate([org_box[0], org_box[1], z]) cable_organizer_standing();
}
color([0.45, 0.35, 0.6]) {
    translate([bins_box[0], bins_box[1], z]) storage_bin();
    translate([bins_box[0] + bin_w + 2, bins_box[1], z]) storage_bin();
}

// hardware
hw(k12_pos, k12, z + plinth_h);
hw([pi_box[0] + (bw(pi_box) - pi_case[0]) / 2, pi_box[1] + (bd(pi_box) - pi_case[1]) / 2], pi_case, z + pi_floor);
hw([switch_box[0] + (bw(switch_box) - switch_sz[0]) / 2, switch_box[1] + (bd(switch_box) - switch_sz[1]) / 2], switch_sz, z);
hw([brick_box[0] + (bw(brick_box) - brick[0]) / 2, brick_box[1] + power_wall_t + 0.5], brick, z + power_floor + brick_rib_h);
hw([fan_box[0] + (bw(fan_box) - fan_sz) / 2, fan_box[1] + (bd(fan_box) - fan_sz) / 2], [fan_sz, fan_sz, fan_t], z + fan_plate_t + fan_lift);
// a typical travel strip, to show the bay's size
hw([strip_box[0] + 20, strip_box[1] + power_wall_t + 3], [200, 64, 40], z + power_floor);

// keep-clear zones: plug room in front of the front row, cable room behind the PC
color([1, 0.3, 0.3, 0.25]) {
    translate([4, 4, z]) cube([plinth_box[2] - 4, front_gap - 6, 1]);
    translate([rear_air[0], rear_air[1], z]) cube([bw(rear_air), bd(rear_air), 1]);
}
