`timescale 1ns/1ps

module map_rom (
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
            // Four staggered terraces form a forgiving, non-linear route.
            if (tile_x==0 || tile_x==19 || tile_y==0)
                tile = TILE_SOLID;
            else if (tile_y==14 && (tile_x==7 || tile_x==12))
                tile = TILE_SPIKE;
            else if (tile_y==14)
                tile = TILE_SOLID;
            else if (tile_y==2 && tile_x==5)
                tile = TILE_GEM_RED;
            else if (tile_y==2 && tile_x==12)
                tile = TILE_GEM_BLUE;
            else if (tile_y==4 && tile_x==3)
                tile = TILE_GEM_BLUE;
            else if (tile_y==4 && tile_x==17)
                tile = TILE_GEM_RED;
            else if (tile_y==3 && tile_x>=2 && tile_x<=6)
                tile = TILE_PLATFORM;
            else if (tile_y==3 && tile_x>=9 && tile_x<=13)
                tile = TILE_PLATFORM;
            else if (tile_y==3 && tile_x>=15 && tile_x<=18)
                tile = TILE_PLATFORM;
            else if (tile_y==5 && tile_x>=2 && tile_x<=5)
                tile = TILE_PLATFORM;
            else if (tile_y==5 && tile_x>=8 && tile_x<=11)
                tile = TILE_PLATFORM;
            else if (tile_y==5 && tile_x>=14 && tile_x<=17)
                tile = TILE_PLATFORM;
            else if (tile_y==6 && tile_x>=6 && tile_x<=9)
                tile = TILE_PLATFORM;
            else if (tile_y==6 && tile_x>=12 && tile_x<=14)
                tile = TILE_PLATFORM;
            else if (tile_y==12 && tile_x>=3 && tile_x<=4)
                tile = TILE_PLATFORM;
            else if (tile_y==12 && tile_x==5)
                tile = TILE_WATER;
            else if (tile_y==11 && tile_x>=3 && tile_x<=5)
                tile = TILE_PLATFORM;
            else if (tile_y==12 && tile_x>=16 && tile_x<=17)
                tile = TILE_PLATFORM;
            else if (tile_y==10 && tile_x>=8 && tile_x<=9)
                tile = TILE_PLATFORM;
            else if (tile_y==10 && tile_x==10)
                tile = TILE_FIRE;
            else if (tile_y==10 && tile_x>=11 && tile_x<=15)
                tile = TILE_PLATFORM;
            else if (tile_x==16 && tile_y>=8 && tile_y<=11)
                tile = TILE_DOOR;
            else if (tile_y==8 && tile_x>=17 && tile_x<=18)
                tile = TILE_PLATFORM;
            else if (tile_x==18 && tile_y==7)
                tile = TILE_EXIT;
            else if (tile_x==14 && tile_y==13)
                tile = TILE_BUTTON;
        end
    end
endmodule
