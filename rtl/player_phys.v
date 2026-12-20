`timescale 1ns/1ps
// Pixel-stepped character physics with solid 12 px platforms, solid player bodies,
// and a pushable crate. The two players advance on the same frame transaction.
module player_phys #(parameter SPAWN=48, SLOT=1)(
    input clk, reset, step, door, input [2:0] action,
    input [9:0] other_x, input [8:0] other_y,
    input [9:0] box_x, input [8:0] box_y,
    output reg [9:0] x, output reg [8:0] y, output reg grounded,
    output wire hit, in_exit, done,
    output wire push_left, push_right,
    output reg facing_right, output wire walking, output wire jumping, falling);
    localparam signed [15:0] JUMP=-2048, GRAVITY=102, TERMINAL=2048;
    localparam WALK=3;
    // Alternate per-pixel updates so two converging bodies cannot both
    // enter a one-pixel gap. Both publish their results on cycle 24.
    reg [4:0] phase;
    reg rightward;
    wire turn = phase[0]==SLOT;
    reg [2:0] horizontal;
    reg signed [15:0] vy;
    reg signed [5:0] vertical;
    reg [7:0] fraction;
    wire signed [15:0] speed = grounded && action[2] ? JUMP :
                               vy >= TERMINAL-GRAVITY ? TERMINAL : vy+GRAVITY;
    wire signed [15:0] delta = speed + $signed({8'b0,fraction});
    wire sideways = phase>=1 && phase<=6;
    wire up = vertical<0 && phase<23;
    wire [9:0] right_edge = x+15;
    wire [8:0] bottom = y+15;
    wire [9:0] probe_x = rightward ? x+16 : x-1;
    wire [8:0] probe_y = up ? y-1 : y+16;
    wire [9:0] candidate_x = rightward ? x+1 : x-1;
    wire [8:0] candidate_y = up ? y-1 : y+1;
    wire [3:0] t0,t1,c0,c1,c2,c3;
    map_rom edge0(sideways ? probe_x[9:5] : x[9:5],
                  sideways ? y[8:5] : probe_y[8:5],t0);
    map_rom edge1(sideways ? probe_x[9:5] : right_edge[9:5],
                  sideways ? bottom[8:5] : probe_y[8:5],t1);
    map_rom tl(x[9:5],y[8:5],c0);
    map_rom tr(right_edge[9:5],y[8:5],c1);
    map_rom bl(x[9:5],bottom[8:5],c2);
    map_rom br(right_edge[9:5],bottom[8:5],c3);
    wire platform = ((t0==2 || t0==8 || t0==9) &&
                     (sideways ? y[4:0] : probe_y[4:0])<12) ||
                    ((t1==2 || t1==8 || t1==9) &&
                     (sideways ? bottom[4:0] : probe_y[4:0])<12);
    wire solid = platform || t0==1 || t1==1 || (!door && (x>=544 || right_edge<512) && (t0==5 || t1==5));
    wire spike = t0==3 || t1==3;
    wire fire_contact = t0==8 || t1==8;
    wire water_contact = t0==9 || t1==9;
    // Red may cross fire and blue may cross water. The opposite element
    // resets the character, while both pools remain supportive platforms.
    wire wrong_element = (fire_contact && SPAWN!=48) ||
                         (water_contact && SPAWN==48);
    wire dangerous = spike || wrong_element;
    wire support = solid || spike || fire_contact || water_contact;
    wire [10:0] cx_right = {1'b0,candidate_x}+11'd15;
    wire [10:0] ox_right = {1'b0,other_x}+11'd15;
    wire [9:0] cy_bottom = {1'b0,y}+10'd15;
    wire [9:0] oy_bottom = {1'b0,other_y}+10'd15;
    wire [10:0] box_right = {1'b0,box_x}+11'd23;
    wire [9:0] box_bottom = {1'b0,box_y}+10'd23;
    wire overlap_other_x = {1'b0,candidate_x} <= ox_right && {1'b0,other_x} <= cx_right;
    wire overlap_other_y = {1'b0,y} <= oy_bottom && {1'b0,other_y} <= cy_bottom;
    wire overlap_other_y_candidate = {1'b0,candidate_y} <= oy_bottom &&
                                     {1'b0,other_y} <= ({1'b0,candidate_y}+10'd15);
    wire overlap_box_x_body = {1'b0,x} <= box_right && {1'b0,box_x} <= {1'b0,right_edge};
    wire overlap_box_y_candidate = {1'b0,candidate_y} <= box_bottom &&
                                   {1'b0,box_y} <= ({1'b0,candidate_y}+10'd15);
    wire overlap_box_x = {1'b0,candidate_x} <= ({1'b0,box_x}+11'd23) &&
                         {1'b0,box_x} <= cx_right;
    wire overlap_box_y = {1'b0,y} <= box_bottom && {1'b0,box_y} <= {1'b0,bottom};
    wire box_contact = overlap_box_x && overlap_box_y;
    wire body_x = x <= ox_right && other_x <= right_edge;
    wire player_landing = body_x &&
                          ({1'b0,candidate_y}+10'd15 >= {1'b0,other_y}) &&
                          ({1'b0,candidate_y} < {1'b0,other_y});
    wire box_landing = overlap_box_x_body &&
                       ({1'b0,candidate_y}+10'd15 >= {1'b0,box_y}) &&
                       ({1'b0,candidate_y} < {1'b0,box_y});
    wire vertical_block = up ? (solid || y==0 || body_x && overlap_other_y_candidate ||
                                overlap_box_x_body && overlap_box_y_candidate) :
                               (support || y>=464 || player_landing || box_landing);
    assign done = phase==24;
    assign hit = done && dangerous;
    assign in_exit = c0==6 || c1==6 || c2==6 || c3==6;
    assign push_right = turn && sideways && horizontal!=0 && rightward && box_contact && !solid;
    assign push_left = turn && sideways && horizontal!=0 && !rightward && box_contact && !solid;
    assign walking = grounded && (action[0]^action[1]);
    assign jumping = !grounded && vy[15];
    assign falling = !grounded && !vy[15];

    always @(posedge clk) begin
        if (reset || hit) begin
            // Leave the other character in place if it occupies our spawn.
            x <= (!reset && other_y>416 && other_x<SPAWN+16 && other_x+16>SPAWN)
                 ? (SPAWN==48 ? 80 : 48) : SPAWN;
            rightward <= 0; y <= 432; vy <= 0; fraction <= 0;
            grounded <= 1; phase <= 0; vertical <= 0;
            horizontal <= 0; facing_right <= (SPAWN==48);
        end else if (phase==0) begin
            if (step) begin
                phase <= 1;
                rightward <= action[1];
                facing_right <= action[1] ? 1'b1 : action[0] ? 1'b0 : facing_right;
                horizontal <= action[0]^action[1] ? WALK : 0;
                vy <= speed;
                fraction <= delta[7:0];
                vertical <= delta[13:8];
                grounded <= 0;
            end
        end else begin
            phase <= done ? 0 : phase+1;
            if (turn && sideways && horizontal!=0) begin
                horizontal <= horizontal-1;
                if (!solid && (rightward ? x<624 : x!=0) &&
                    !(overlap_other_y && overlap_other_x) && !box_contact)
                    x <= rightward ? x+1 : x-1;
            end else if (turn && phase>=7 && phase<=22 && vertical!=0) begin
                if (vertical_block) begin
                    vertical <= 0;
                    fraction <= 0;
                    vy <= 0;
                    if (!up && (player_landing || box_landing)) grounded <= 1;
                end else y <= up ? y-1 : y+1;
                if (vertical!=0 && !vertical_block)
                    vertical <= up ? vertical+1 : vertical-1;
            end else if (phase==23 && !vy[15] && (support || player_landing || box_landing)) begin
                grounded <= 1;
                vy <= 0;
                fraction <= 0;
            end
        end
    end
endmodule
