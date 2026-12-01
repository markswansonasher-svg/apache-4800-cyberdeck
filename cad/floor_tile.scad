// Floor tile with dovetail tabs built in. Export with -D col=0..2 -D row=0..1 (build.cmd does all six).
// Tile col=0,row=0 includes the network switch holder.
include <parts.scad>
col = 0;
row = 0;
floor_tile(col, row);
