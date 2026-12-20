`timescale 1ns/1ps

module video_timing (
    input  wire       pixel_clk,
    input  wire       reset_n,
    output reg [9:0]  pixel_x,
    output reg [9:0]  pixel_y,
    output wire       hsync_n,
    output wire       vsync_n,
    output wire       video_active,
    output wire       frame_tick
);
    localparam H_TOTAL = 800;
    localparam V_TOTAL = 525;
    localparam H_SYNC_START = 656;
    localparam H_SYNC_END = 752;
    localparam V_SYNC_START = 490;
    localparam V_SYNC_END = 492;

    always @(posedge pixel_clk or negedge reset_n) begin
        if (!reset_n) begin
            pixel_x <= 10'd0;
            pixel_y <= 10'd0;
        end else if (pixel_x == H_TOTAL-1) begin
            pixel_x <= 10'd0;
            if (pixel_y == V_TOTAL-1)
                pixel_y <= 10'd0;
            else
                pixel_y <= pixel_y + 10'd1;
        end else begin
            pixel_x <= pixel_x + 10'd1;
        end
    end

    assign hsync_n = !((pixel_x >= H_SYNC_START) && (pixel_x < H_SYNC_END));
    assign vsync_n = !((pixel_y >= V_SYNC_START) && (pixel_y < V_SYNC_END));
    assign video_active = (pixel_x < 640) && (pixel_y < 480);
    // Run the physics engine during vertical blanking.
    assign frame_tick = (pixel_x == H_TOTAL-1) && (pixel_y == 479);
endmodule
