`timescale 1ns/1ps
module game #(parameter HZ=25000000, FRAME_CLOCKS=420000)(
    input clk, reset, tick, input [9:0] keys, input restart,
    output [9:0] ax,bx,box_x, output [8:0] ay,by,box_y,
    output wire door, output reg [2:0] state, output reg [6:0] seconds,
    output reg [1:0] selected, output reg anim_frame,
    output wire [1:0] motion_a,motion_b, output wire face_a,face_b,
    output wire [1:0] level_id, output wire [4:0] size_a,size_b,
    output reg [8:0] lift_y, output wire lift_moving,lift_up);
    localparam MENU=0, READY=1, PLAY=2, PAUSE=3, WIN=4, LOST=5, SOON=6;
    reg [4:0] freeze;
    reg [2:0] animation_div;
    reg [6:0] soon_frames;
    reg [25:0] elapsed;
    reg [1:0] prev_jump, pending_jump;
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
    wire [1:0] jump_rise=jump_keys & ~prev_jump;
    wire [1:0] jump_edge=pending_jump | jump_rise;
    wire [2:0] act_a={jump_edge[0],move_keys[1],move_keys[0]};
    wire [2:0] act_b={jump_edge[1],move_keys[4],move_keys[3]};
    wire step=tick && (state==PLAY || (state==READY && (|move_keys || |jump_edge)));
    wire ga,gb,ha,hb,ea,eb,da,db;
    wire push_al,push_ar,push_bl,push_br;
    wire walk_a,walk_b,jump_a,jump_b,fall_a,fall_b;
    wire [9:0] crate_x;
    wire [8:0] crate_y;
    wire [1:0] current_level=selected+2'd1;
    assign level_id=current_level;
    assign box_x=crate_x;
    assign box_y=crate_y;
    wire [9:0] a1x,b1x,a3x,b3x;
    wire [8:0] a1y,b1y,a3y,b3y;
    wire ga1,gb1,ga3,gb3,ea1,eb1,ea3,eb3,da1,db1,d3;
    wire fa1,fb1,fa3,fb3,lift_safe;
    wire [1:0] ma3,mb3;
    assign ax=current_level==3 ? a3x : a1x;
    assign bx=current_level==3 ? b3x : b1x;
    assign ay=current_level==3 ? a3y : a1y;
    assign by=current_level==3 ? b3y : b1y;
    assign ga=current_level==3 ? ga3 : ga1;
    assign gb=current_level==3 ? gb3 : gb1;
    assign ea=current_level==3 ? ea3 : ea1;
    assign eb=current_level==3 ? eb3 : eb1;
    assign da=current_level==3 ? d3 : da1;
    assign db=current_level==3 ? d3 : db1;
    assign face_a=current_level==3 ? fa3 : fa1;
    assign face_b=current_level==3 ? fb3 : fb1;
    wire high_switch_a=current_level==3 && ga && ax<432 && ax+(16+size_a)>400 && ay+(16+size_a)==344;
    wire high_switch_b=current_level==3 && gb && bx<432 && bx+(16+size_b)>400 && by+(16+size_b)==344;
    assign lift_up=high_switch_a || high_switch_b;
    assign lift_moving=current_level==3 && lift_safe &&
                       ((lift_up && lift_y>344) || (!lift_up && lift_y<448));
    level3_physics l3(.clk(clk),.reset(reset||player_reset||current_level!=3),
        .step(step),.action_a(act_a),.action_b(act_b),.lift_y(lift_y),
        .lift_moving(lift_moving),.lift_up(lift_up),.ax(a3x),.ay(a3y),.bx(b3x),.by(b3y),
        .size_a(size_a),.size_b(size_b),.ga(ga3),.gb(gb3),.ea(ea3),.eb(eb3),.done(d3),
        .face_a(fa3),.face_b(fb3),.motion_a(ma3),.motion_b(mb3),.lift_safe(lift_safe));
    player_phys #(.SPAWN(48)) a(.clk(clk),.reset(reset||player_reset||current_level!=1),.step(step),.door(door),
        .level_id(current_level),.large_mode(1'b0),.other_large_mode(1'b0),
        .lift_y(lift_y),.lift_moving(lift_moving),.lift_up(lift_up),
        .action(act_a),.other_x(bx),.other_y(by),.box_x(crate_x),.box_y(crate_y),
        .x(a1x),.y(a1y),.grounded(ga1),.hit(ha),.in_exit(ea1),.done(da1),
        .push_left(push_al),.push_right(push_ar),.facing_right(fa1),
        .walking(walk_a),.jumping(jump_a),.falling(fall_a));
    player_phys #(.SPAWN(80),.SLOT(0)) b(.clk(clk),.reset(reset||player_reset||current_level!=1),.step(step),.door(door),
        .level_id(current_level),.large_mode(1'b0),.other_large_mode(1'b0),
        .lift_y(lift_y),.lift_moving(lift_moving),.lift_up(lift_up),
        .action(act_b),.other_x(ax),.other_y(ay),.box_x(crate_x),.box_y(crate_y),
        .x(b1x),.y(b1y),.grounded(gb1),.hit(hb),.in_exit(eb1),.done(db1),
        .push_left(push_bl),.push_right(push_br),.facing_right(fb1),
        .walking(walk_b),.jumping(jump_b),.falling(fall_b));
    box_phys crate(clk,reset||player_reset,(push_al||push_bl),(push_ar||push_br),
        ax,ay,bx,by,crate_x,crate_y);
    // Pressure is applied at floor level, never by passing overhead.
    wire level1_pressure=(box_x < 480 && box_x+24 > 448 && box_y==424) ||
                (ax < 480 && ax+16 > 448 && ay==432) ||
                (bx < 480 && bx+16 > 448 && by==432);
    assign door=level1_pressure && current_level==1;
    assign motion_a=current_level==3 ? ma3 : walk_a ? 1 : jump_a ? 2 : fall_a ? 3 : 0;
    assign motion_b=current_level==3 ? mb3 : walk_b ? 1 : jump_b ? 2 : fall_b ? 3 : 0;

    always @(posedge clk) begin
        if (reset) begin
            state<=MENU; selected<=0; seconds<=90; elapsed<=0; freeze<=0;
            soon_frames<=0; prev_jump<=0; pending_jump<=0; prev_menu<=0;
            restart_prev<=0; player_reset<=0; anim_frame<=0; animation_div<=0;
            lift_y<=9'd448;
        end else begin
            player_reset<=0;
            prev_jump<=jump_keys;
            if(player_reset || restart_edge || !(state==READY || state==PLAY)) pending_jump<=0;
            else if(tick) pending_jump<=0;
            else pending_jump<=pending_jump | jump_rise;
            prev_menu<=keys[9:6];
            restart_prev<=restart;
            if(tick) begin
                animation_div<=animation_div+1'b1;
                if(&animation_div) anim_frame<=~anim_frame;
            end
            if(state==MENU && select_one) selected<=0;
            else if(state==MENU && select_two) selected<=1;
            else if(state==MENU && select_three) selected<=2;
            if(state==MENU && enter_edge) begin
                if(selected==0 || selected==2) begin
                    state<=READY; seconds<=90; elapsed<=0; player_reset<=1;
                    lift_y<=9'd448;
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
                lift_y<=9'd448;
            end else if((state==WIN || state==LOST) && restart_edge) begin
                state<=MENU; selected<=0; player_reset<=1; lift_y<=9'd448;
            end else begin
                if(state==READY && step) state<=PLAY;
                if(state==PLAY && da && db) begin
                    if(current_level==1 && (ha || hb)) begin state<=PAUSE; freeze<=30; end
                    else if(ea && eb && (door || current_level==3)) state<=WIN;
                end
                if(tick && state==PLAY && current_level==3) begin
                    if(lift_moving && lift_up && lift_y>344) lift_y<=lift_y-1'b1;
                    else if(lift_moving && !lift_up && lift_y<448) lift_y<=lift_y+1'b1;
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
