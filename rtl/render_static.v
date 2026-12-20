`timescale 1ns/1ps

module render_static (
    input  wire [9:0] pixel_x,
    input  wire [9:0] pixel_y,
    input  wire       video_active,
    input  wire [3:0] tile,
    output reg  [7:0] red,
    output reg  [7:0] green,
    output reg  [7:0] blue
);
    localparam TILE_EMPTY    = 4'd0;
    localparam TILE_SOLID    = 4'd1;
    localparam TILE_PLATFORM = 4'd2;
    localparam TILE_SPIKE    = 4'd3;
    localparam TILE_LEVER    = 4'd4;
    localparam TILE_DOOR     = 4'd5;
    localparam TILE_EXIT     = 4'd6;

    wire [4:0] local_x = pixel_x[4:0];
    wire [4:0] local_y = pixel_y[4:0];
    wire grid_edge = (local_x == 0) || (local_y == 0);
    wire stripe = pixel_y[5];
    wire player_a = (pixel_x >= 48 && pixel_x < 64 && pixel_y >= 432 && pixel_y < 448);
    wire player_b = (pixel_x >= 80 && pixel_x < 96 && pixel_y >= 432 && pixel_y < 448);

    always @* begin
        red = 8'h18;
        green = stripe ? 8'h27 : 8'h22;
        blue = stripe ? 8'h38 : 8'h30;

        case (tile)
            TILE_SOLID: begin red = 8'h56; green = 8'h69; blue = 8'h72; end
            TILE_PLATFORM: begin red = 8'h62; green = 8'hB6; blue = 8'h78; end
            TILE_SPIKE: begin red = 8'hE8; green = 8'h54; blue = 8'h58; end
            TILE_LEVER: begin red = 8'hF2; green = 8'hC2; blue = 8'h55; end
            TILE_DOOR: begin red = 8'h9A; green = 8'h72; blue = 8'hC9; end
            TILE_EXIT: begin red = 8'h4A; green = 8'hC8; blue = 8'hD8; end
            default: begin end
        endcase

        if (tile != TILE_EMPTY && grid_edge) begin
            red = red >> 1;
            green = green >> 1;
            blue = blue >> 1;
        end

        if ((tile == TILE_SPIKE) && (local_y > (31-local_x))) begin
            red = 8'hFF;
            green = 8'h76;
            blue = 8'h70;
        end
        if (tile == TILE_LEVER && local_x >= 14 && local_x <= 17 && local_y >= 8 && local_y <= 26) begin
            red = 8'hFF;
            green = 8'hE1;
            blue = 8'h7A;
        end
        if (tile == TILE_EXIT && ((local_x >= 6 && local_x <= 25) && (local_y >= 3 && local_y <= 29))) begin
            red = 8'h85;
            green = 8'hF0;
            blue = 8'hF4;
        end

        if (player_a) begin red = 8'hFF; green = 8'hA4; blue = 8'h48; end
        if (player_b) begin red = 8'h5A; green = 8'hA8; blue = 8'hFF; end

        if (!video_active) begin
            red = 8'h00;
            green = 8'h00;
            blue = 8'h00;
        end
    end
endmodule
