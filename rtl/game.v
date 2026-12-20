`timescale 1ns/1ps
module game #(parameter HZ=25000000, FRAME_CLOCKS=420000)(
    input clk, reset, tick, input [9:0] keys, input restart,
    output [9:0] ax,bx,box_x, output [8:0] ay,by,box_y,
    output wire door, output reg [2:0] state, output reg [6:0] seconds,
    output reg [1:0] selected, output reg anim_frame,
    output wire [1:0] motion_a,motion_b, output wire face_a,face_b);
    localparam MENU=0, READY=1, PLAY=2, PAUSE=3, WIN=4, LOST=5, SOON=6;
    reg [4:0] freeze;
    reg [2:0] animation_div;
    reg [6:0] soon_frames;
    reg [25:0] elapsed;
    reg [5:0] prev_move;
    reg [3:0] prev_menu;
    reg restart_prev;
    reg player_reset;
    wire restart_edge=restart && !restart_prev;
    wire select_one=keys[6] && !prev_menu[0];
    wire select_two=keys[7] && !prev_menu[1];
    wire select_three=keys[8] && !prev_menu[2];
    wire enter_edge=keys[9] && !prev_menu[3];
    wire [1:0] jump_keys={keys[5],keys[2]};
    wire [5:0] move_keys=keys[5:0];
    wire [1:0] jump_edge={jump_keys[1] && !prev_move[5],jump_keys[0] && !prev_move[2]};
    wire [2:0] act_a={jump_edge[0],move_keys[1],move_keys[0]};
    wire [2:0] act_b={jump_edge[1],move_keys[4],move_keys[3]};
    wire step=tick && (state==PLAY || (state==READY && (|move_keys || |jump_edge)));
    wire ga,gb,ha,hb,ea,eb,da,db;
    wire push_al,push_ar,push_bl,push_br;
    wire walk_a,walk_b,jump_a,jump_b,fall_a,fall_b;
    wire [9:0] crate_x;
    wire [8:0] crate_y;
    assign box_x=crate_x;
    assign box_y=crate_y;
    player_phys #(.SPAWN(48)) a(.clk(clk),.reset(reset||player_reset),.step(step),.door(door),
        .action(act_a),.other_x(bx),.other_y(by),.box_x(crate_x),.box_y(crate_y),
        .x(ax),.y(ay),.grounded(ga),.hit(ha),.in_exit(ea),.done(da),
        .push_left(push_al),.push_right(push_ar),.facing_right(face_a),
        .walking(walk_a),.jumping(jump_a),.falling(fall_a));
    player_phys #(.SPAWN(80),.SLOT(0)) b(.clk(clk),.reset(reset||player_reset),.step(step),.door(door),
        .action(act_b),.other_x(ax),.other_y(ay),.box_x(crate_x),.box_y(crate_y),
        .x(bx),.y(by),.grounded(gb),.hit(hb),.in_exit(eb),.done(db),
        .push_left(push_bl),.push_right(push_br),.facing_right(face_b),
        .walking(walk_b),.jumping(jump_b),.falling(fall_b));
    box_phys crate(clk,reset||player_reset,(push_al||push_bl),(push_ar||push_br),
        ax,ay,bx,by,crate_x,crate_y);
    // The plate is a real pressure puzzle. A player can stand on it to
    // demonstrate the mechanism, but only the crate keeps the gate open.
    // The center of the 24 px crate must overlap the 32 px plate enough to
    // settle inside the marked stop area. Moving it away closes the gate.
    wire box_on_button = (box_x >= 432 && box_x <= 456 && box_y==424);
    assign door=box_on_button;
    assign motion_a=walk_a ? 1 : jump_a ? 2 : fall_a ? 3 : 0;
    assign motion_b=walk_b ? 1 : jump_b ? 2 : fall_b ? 3 : 0;

    always @(posedge clk) begin
        if (reset) begin
            state<=MENU; selected<=0; seconds<=90; elapsed<=0; freeze<=0;
            soon_frames<=0; prev_move<=0; prev_menu<=0;
            restart_prev<=0; player_reset<=0; anim_frame<=0; animation_div<=0;
        end else begin
            player_reset<=0;
            prev_menu<=keys[9:6];
            restart_prev<=restart;
            if(tick) begin
                prev_move<=move_keys;
                animation_div<=animation_div+1'b1;
                if(&animation_div) anim_frame<=~anim_frame;
            end
            if(state==MENU && select_one) selected<=0;
            else if(state==MENU && select_two) selected<=1;
            else if(state==MENU && select_three) selected<=2;
            if(state==MENU && enter_edge) begin
                if(selected==0) begin
                    state<=READY; seconds<=90; elapsed<=0; player_reset<=1;
                end else begin
                    state<=SOON; soon_frames<=60;
                end
            end
            if(state==SOON && tick) begin
                if(soon_frames<=1) begin state<=MENU; soon_frames<=0; end
                else soon_frames<=soon_frames-1'b1;
            end
            if((state==READY || state==PLAY || state==PAUSE) && restart_edge) begin
                state<=READY; seconds<=90; elapsed<=0; freeze<=0; player_reset<=1;
            end else if((state==WIN || state==LOST) && restart_edge) begin
                state<=MENU; selected<=0; player_reset<=1;
            end else begin
                if(state==READY && step) state<=PLAY;
                if(state==PLAY && da && db) begin
                    if(ha || hb) begin state<=PAUSE; freeze<=30; end
                    else if(ea && eb && door) state<=WIN;
                end
                if(tick && (state==PLAY || state==PAUSE)) begin
                    if(state==PAUSE) begin
                        freeze<=freeze-1'b1;
                        if(freeze==1) state<=PLAY;
                    end
                    if(elapsed+FRAME_CLOCKS>=HZ) begin
                        elapsed<=elapsed+FRAME_CLOCKS-HZ;
                        if(seconds!=0) seconds<=seconds-1'b1;
                        if(seconds==1) state<=LOST;
                    end else elapsed<=elapsed+FRAME_CLOCKS;
                end
            end
        end
    end
endmodule

module box_phys(input clk,reset,push_left,push_right,
    input [9:0] ax,input [8:0] ay,input [9:0] bx,input [8:0] by,
    output reg [9:0] x,output wire [8:0] y);
    // Level 1 has a flat track between the spike pit and the plate stop.
    assign y=9'd424;
    wire [10:0] next_left=push_left ? {1'b0,x}-11'd1 : {1'b0,x}+11'd1;
    wire [10:0] next_right=next_left+11'd23;
    wire hit_a= y < ay+16 && ay < y+24 && next_left < ax+16 && ax <= next_right;
    wire hit_b= y < by+16 && by < y+24 && next_left < bx+16 && bx <= next_right;
    always @(posedge clk) begin
        if(reset) x<=352;
        else begin
            if(push_left && !push_right && x>256 && !hit_a && !hit_b) x<=x-1'b1;
            else if(push_right && !push_left && x<456 && !hit_a && !hit_b) x<=x+1'b1;
        end
    end
endmodule
