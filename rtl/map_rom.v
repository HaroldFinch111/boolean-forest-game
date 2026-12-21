`timescale 1ns/1ps

module map_rom (
    input  wire [1:0] level_id,
    input  wire [4:0] tile_x,
    input  wire [3:0] tile_y,
    output reg  [3:0] tile
);
    localparam TILE_EMPTY    = 4'd0;
    localparam TILE_SOLID    = 4'd1;
    localparam TILE_PLATFORM = 4'd2;
    localparam TILE_SPIKE    = 4'd3;
    localparam TILE_DOOR     = 4'd5;
    localparam TILE_EXIT     = 4'd6;
    localparam TILE_BUTTON   = 4'd7;
    localparam TILE_FIRE     = 4'd8;
    localparam TILE_WATER    = 4'd9;
    localparam TILE_GEM_RED  = 4'd10;
    localparam TILE_GEM_BLUE = 4'd11;

    always @* begin
        tile = TILE_EMPTY;
        if (tile_x < 20 && tile_y < 15) begin
            if (level_id==2'd3) begin
                // Level 3 is a single-screen lift puzzle. The upper ledge
                // uses tile 12, whose walking surface is at local y=24.
                if (tile_x==0 || tile_x==19 || tile_y==0)
                    tile = TILE_SOLID;
                else if (tile_y==14)
                    tile = TILE_SOLID;
                else if (tile_y==10 && tile_x>=17 && tile_x<=18)
                    tile = TILE_EXIT;
                else if (tile_y==10 && tile_x>=9 && tile_x<=14)
                    tile = 4'd12;
                else if (tile_y==13 && (tile_x==5 || tile_x==7))
                    tile = TILE_BUTTON;
            end else if (level_id==2'd2) begin
                tile = TILE_EMPTY;
            end else begin
            if (tile_y == 14) begin
                if (tile_x == 7)
                    tile = TILE_SPIKE;
                else
                    tile = TILE_SOLID;
            end else if (tile_y == 12 && tile_x >= 3 && tile_x <= 5) begin
                tile = TILE_PLATFORM;
            end else if (tile_y == 10 && tile_x >= 8 && tile_x <= 11) begin
                tile = TILE_PLATFORM;
            end else if (tile_y == 11 && tile_x >= 13 && tile_x <= 15) begin
                tile = TILE_PLATFORM;
            end else if (tile_x == 14 && tile_y == 13) begin
                tile = TILE_BUTTON;
            end else if (tile_x == 16 && tile_y <= 13) begin
                tile = TILE_DOOR;
            end else if (tile_x >= 18 && tile_x <= 19 && tile_y == 13) begin
                tile = TILE_EXIT;
            end else if (tile_y == 13 && tile_x == 0) begin
                tile = TILE_SOLID;
            end
            end
        end
    end
endmodule
