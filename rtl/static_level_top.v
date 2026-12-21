`timescale 1ns/1ps

// Core-only top for the first static-scene milestone.
// Feed pixel_clk from the board clock generator and adapt RGB/sync to the
// Boolean HDMI transmitter IP once that board IP and its constraints are available.
module static_level_top (
    input  wire       pixel_clk,
    input  wire       reset_n,
    output wire       hsync_n,
    output wire       vsync_n,
    output wire       video_active,
    output wire [7:0] red,
    output wire [7:0] green,
    output wire [7:0] blue
);
    wire [9:0] pixel_x;
    wire [9:0] pixel_y;
    wire frame_tick_unused;
    wire [4:0] tile_x = pixel_x[9:5];
    wire [3:0] tile_y = pixel_y[8:5];
    wire [3:0] tile;

    video_timing timing_i (
        .pixel_clk(pixel_clk), .reset_n(reset_n),
        .pixel_x(pixel_x), .pixel_y(pixel_y),
        .hsync_n(hsync_n), .vsync_n(vsync_n),
        .video_active(video_active), .frame_tick(frame_tick_unused)
    );

    map_rom map_i (.level_id(2'd1), .tile_x(tile_x), .tile_y(tile_y), .tile(tile));

    render_static render_i (
        .pixel_x(pixel_x), .pixel_y(pixel_y), .video_active(video_active),
        .tile(tile), .red(red), .green(green), .blue(blue)
    );
endmodule
