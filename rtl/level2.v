// Keep the existing menu, game and render instances intact. Only consume
// Enter when the menu already highlights 2. A held key cannot pause on entry.
module game_scene(input pixel,reset,tick,input [9:0] keys,input restart,bars,
    input [9:0] px,py,output [6:0] seconds,output [23:0] rgb);
    wire [9:0] ax,bx,box_x;
    wire [8:0] ay,by,box_y;
    wire door;
    wire [2:0] state,local_state;
    wire [6:0] old_time,new_time;
    wire [23:0] old_rgb,new_rgb;
    wire [1:0] selected,motion_a,motion_b,level_id;
    wire anim_frame,face_a,face_b;
    wire [4:0] size_a,size_b;
    wire lift_moving,lift_up;
    wire [8:0] lift_y;
    reg active,prev_enter,prev_restart;
    wire enter=keys[9] && !prev_enter;
    wire go=!active && state==0 && selected==1 && enter;
    wire again=restart && !prev_restart;
    wire leave=active && again && (local_state==4 || local_state==5);
    always @(posedge pixel) begin
        prev_enter<=keys[9]; prev_restart<=restart;
        if(reset || leave) active<=0;
        else if(go) active<=1;
        if(reset) begin prev_enter<=0; prev_restart<=0; end
    end
    game core(pixel,reset || leave,tick,(active || go) ? 10'd0 : keys,restart,
        ax,bx,box_x,ay,by,box_y,door,state,old_time,selected,anim_frame,motion_a,motion_b,face_a,face_b,
        level_id,size_a,size_b,lift_y,lift_moving,lift_up);
    render legacy(px,py,ax,bx,box_x,ay,by,box_y,door,state,old_time,bars,
        selected,motion_a,motion_b,anim_frame,face_a,face_b,level_id,size_a,size_b,lift_y,old_rgb);
    temple l2(pixel,reset || !active || again,tick,keys[5:0],enter,px,py,local_state,new_time,new_rgb);
    assign seconds=active ? new_time : old_time;
    assign rgb=active ? new_rgb : old_rgb;
endmodule

// Level two owns its local clock enables, frame state and rendering.
// Outside this scene no legacy gameplay or display port is repurposed.
module temple(input clk, reset, tick, input [5:0] keys, input enter,
    input [9:0] px, py, output reg [2:0] state, output reg [6:0] seconds,
    output [23:0] rgb);
    `include "level2_map.vh"
    reg [5:0] phase;
    reg [9:0] x[0:1];
    reg [8:0] y[0:1];
    reg [2:0] act[0:1], buffer_count[0:1], grace[0:1];
    reg signed [15:0] vy[0:1];
    reg [7:0] frac[0:1];
    reg [1:0] face, grounded;
    reg signed [5:0] dy;
    reg [1:0] dx;
    reg [9:0] box_x;
    reg [8:0] box_y, gold_y, violet_y;
    reg [5:0] dwell;
    reg running, lever_up, lever_fired;
    reg [6:0] gems;
    reg [5:0] anim;
    reg [4:0] freeze;
    reg [24:0] elapsed;
    reg [1:0] pending, prev;
    reg pause_request;
    wire [1:0] jump={keys[5],keys[2]};
    wire [1:0] tapped=pending | (jump & ~prev);
    wire [9:0] ax=x[0], bx=x[1];
    wire [8:0] ay=y[0], by=y[1];
    wire pad1=on_pad(ax,ay,PAD1,MID) || on_pad(bx,by,PAD1,MID);
    wire pad2=on_pad(ax,ay,PAD2,PAD2_Y) || on_pad(bx,by,PAD2,PAD2_Y) ||
              (box_y+SIDE==PAD2_Y && box_x<PAD2+PADW && box_x+SIDE>PAD2);
    wire lever=on_pad(ax,ay,LEVER,LOW) || on_pad(bx,by,LEVER,LOW);
    wire lever_horizontal=keys[1] || keys[0] || keys[4] || keys[3];
    wire lever_idle=lever && !lever_horizontal;
    wire red_ok=at_door(ax,ay,RED_DOOR), blue_ok=at_door(bx,by,BLUE_DOOR);

    // Check an entire moving stack and the destination of the platform.
    // Riders moving away (jump) are released in the subsequent actor step.
    wire purple=phase==2;
    wire [9:0] left=purple ? PL : YL, right=purple ? PR : YR;
    wire [8:0] ly=purple ? violet_y : gold_y;
    wire descending=purple ? !(pad1 || pad2) : !lever_up;
    wire [8:0] to_y=descending ? ly+1'b1 : ly-1'b1;
    wire move=purple ? (descending ? ly<MID : ly>HIGH) :
                       dwell==0 && (lever_up ? ly>MID : ly<LOW);
    wire aligned=ax<bx+16 && bx<ax+16;
    wire ride0=ax<right && ax+16>left && ay+16>=ly-1 && ay+16<=ly+1;
    wire ride1=bx<right && bx+16>left && by+16>=ly-1 && by+16<=ly+1;
    wire carry0=ride0 || (ride1 && aligned && ay+16==by);
    wire carry1=ride1 || (ride0 && aligned && by+16==ay);
    wire [8:0] na=carry0 ? (descending ? ay+1'b1 : ay-1'b1) : ay;
    wire [8:0] nb=carry1 ? (descending ? by+1'b1 : by-1'b1) : by;
    wire clear_lift=!rock(ax,na,16,16) && !rock(bx,nb,16,16) &&
         !rect(ax,na,16,16,left,to_y,right,to_y+LH) &&
         !rect(bx,nb,16,16,left,to_y,right,to_y+LH) &&
         !rect(ax,na,16,16,bx,nb,bx+16,nb+16) &&
         !rect(ax,na,16,16,box_x,box_y,box_x+SIDE,box_y+SIDE) &&
         !rect(bx,nb,16,16,box_x,box_y,box_x+SIDE,box_y+SIDE);

    // One datapath for both elements. Each actor has a setup cycle,
    // three horizontal probes and eight vertical probes, one pixel each.
    wire id=phase>=17;
    wire [5:0] sub=id ? phase-17 : phase-5;
    wire [9:0] xx=x[id], ox=x[!id];
    wire [8:0] yy=y[id], oy=y[!id];
    wire [2:0] action=act[id];
    wire setup_actor=sub==0, horizontal=sub>=1 && sub<=3;
    wire [9:0] nx=horizontal ? (action[1] ? xx+1'b1 : xx-1'b1) : xx;
    wire [8:0] ny=horizontal ? yy : (!setup_actor && dy<0 ? yy-1'b1 : yy+1'b1);
    wire wall=rock(nx,ny,16,16) ||
              rect(nx,ny,16,16,YL,gold_y,YR,gold_y+LH) ||
              rect(nx,ny,16,16,PL,violet_y,PR,violet_y+LH);
    wire crate_overlap=rect(xx,yy,16,16,box_x,box_y,box_x+SIDE,box_y+SIDE);
    wire escape_left=box_x>=16 && !rock(box_x-16,yy,16,16) &&
                     !rect(box_x-16,yy,16,16,ox,oy,ox+16,oy+16);
    wire escape_right=box_x+SIDE<=624-16 && !rock(box_x+SIDE,yy,16,16) &&
                      !rect(box_x+SIDE,yy,16,16,ox,oy,ox+16,oy+16);
    // If a teammate waited on a spawn, allow separation until disjoint.
    wire body=rect(nx,ny,16,16,ox,oy,ox+16,oy+16) &&
              !rect(xx,yy,16,16,ox,oy,ox+16,oy+16);
    wire crate=rect(nx,ny,16,16,box_x,box_y,box_x+SIDE,box_y+SIDE);
    wire platform_floor=(ny+16==gold_y && nx<YR && nx+16>YL) ||
                        (ny+16==violet_y && nx<PR && nx+16>PL);
    wire supported=wall || crate || platform_floor ||
                   (body && oy==yy+16 && grounded[!id] && vy[!id]==0);
    wire launch=(supported || grace[id]!=0) && (action[2] || buffer_count[id]!=0);
    wire signed [15:0] prior=vy[id];
    // Level-two horizontal travel uses the reduced two-pixel step. A gentler
    // descent keeps the shorter jump controllable across the pools.
    wire signed [15:0] speed=launch ? -16'sd1792 :
                          prior>=1946 ? 16'sd2048 :
                          prior + (prior[15] ? 16'sd102 : 16'sd8);
    wire signed [15:0] travel=speed+$signed({8'b0,frac[id]});
    wire [9:0] push_x=action[1] ? box_x+1'b1 : box_x-1'b1;
    // End stops leave a walkable approach on both sides. A falling
    // crate moves in 1 px steps and cannot crush a waiting player.
    wire falling_box=phase==3 || phase==4;
    wire [9:0] cx=falling_box ? box_x : push_x;
    wire [8:0] cy=falling_box ? box_y+1'b1 : box_y;
    wire box_clear=cx>=STOP_L && cx<=STOP_R && !crate_rock(cx,cy,SIDE,SIDE) &&
              !rect(cx,cy,SIDE,SIDE,ax,ay,ax+16,ay+16) &&
              !rect(cx,cy,SIDE,SIDE,bx,by,bx+16,by+16);
    wire push_clear=push_x>=STOP_L && push_x<=STOP_R && !crate_rock(push_x,box_y,SIDE,SIDE) &&
              !rect(push_x,box_y,SIDE,SIDE,nx,ny,nx+16,ny+16) &&
              !rect(push_x,box_y,SIDE,SIDE,id ? ox : ax,id ? oy : ay,
                    (id ? ox : ax)+16,(id ? oy : ay)+16);
    wire lost_box=box_x<STOP_L || box_x>STOP_R || box_y<106 ||
                  box_y>FLOOR-SIDE || liquid(box_x,box_y+SIDE,SIDE)!=DRY;
    wire home_free=!rect(STONE_X,STONE_Y,SIDE,SIDE,ax,ay,ax+16,ay+16) &&
                   !rect(STONE_X,STONE_Y,SIDE,SIDE,bx,by,bx+16,by+16);
    // The two actors use one contact rule, parameterized by affinity.
    function fatal_pool;
        input [1:0] surface, element;
        begin fatal_pool=surface!=DRY && surface!=element; end
    endfunction
    wire [1:0] la=liquid(ax,ay+16,16), lb=liquid(bx,by+16,16);
    wire dead_a=fatal_pool(la,FIRE), dead_b=fatal_pool(lb,WATER);
    wire [25:0] next_time={1'b0,elapsed}+26'd420000;
    wire timeout=next_time>=25000000 && seconds==1;
    integer i;
    always @(posedge clk) begin
        prev<=jump;
        if(reset) begin
            x[0]<=RED_X; x[1]<=BLUE_X; y[0]<=RED_Y; y[1]<=BLUE_Y;
            face<=3; grounded<=3; phase<=0; dy<=0; dx<=0;
            for(i=0;i<2;i=i+1) begin
                vy[i]<=0; frac[i]<=0; buffer_count[i]<=0; grace[i]<=0; act[i]<=0;
            end
            gold_y<=LOW; violet_y<=MID; running<=0; lever_up<=0; lever_fired<=0; dwell<=0;
            box_x<=STONE_X; box_y<=STONE_Y;
            state<=READY; pending<=0; prev<=0; pause_request<=0;
            gems<=0; freeze<=0; anim<=0; elapsed<=0; seconds<=90;
        end else begin
            if(state==PLAY || state==READY) pending<=tapped;
            if(enter && state==PLAY) pause_request<=1;
            // Do not suspend a partly committed physics frame.
            if(state==HOLD && enter) state<=PLAY;
            else if(phase==0 && state==PLAY && (enter || pause_request)) begin
                state<=HOLD; pause_request<=0; pending<=0;
            end else if(phase==0 && tick) begin
                if(state==PLAY || state==DEAD) begin
                    if(next_time>=25000000) begin
                        elapsed<=next_time-25000000;
                        seconds<=seconds-1'b1;
                    end else elapsed<=next_time[24:0];
                end
                if((state==PLAY || state==DEAD) && timeout) begin
                    state<=LOST; gems<=0; pending<=0;
                end else if(state==DEAD) begin
                    freeze<=freeze-1'b1;
                    if(freeze==1) state<=PLAY;
                end else if(state==PLAY || (state==READY && (|keys || |tapped))) begin
                    state<=PLAY; phase<=1; pending<=0; anim<=anim+1'b1;
                    act[0]<={tapped[0],keys[1:0]}; act[1]<={tapped[1],keys[4:3]};
                end
            end else if(phase!=0) begin
                phase<=phase+1'b1;
                if(phase==1 || phase==2) begin
                    if(!purple && dwell!=0) dwell<=dwell-1'b1;
                    if(move && clear_lift) begin
                        y[0]<=na; y[1]<=nb;
                        if(purple) violet_y<=to_y;
                        else begin
                            gold_y<=to_y;
                        end
                    end
                end else if(falling_box) begin
                    if(lost_box) begin
                        if(home_free) begin box_x<=STONE_X; box_y<=STONE_Y; end
                    end else if(box_clear) box_y<=cy;
                end else if(phase<=28) begin
                    if(setup_actor) begin
                        if(action[1]^action[0]) face[id]<=action[1];
                        dx<=(action[1]^action[0]) ? 2 : 0;
                        buffer_count[id]<=launch ? 0 : action[2] ? 6 :
                                        buffer_count[id]!=0 ? buffer_count[id]-1'b1 : 0;
                        grace[id]<=launch ? 0 : supported ? 4 :
                                   grace[id]!=0 ? grace[id]-1'b1 : 0;
                        grounded[id]<=supported && !launch;
                        if(crate_overlap && escape_left) begin
                            x[id]<=box_x-16;
                            vy[id]<=0; frac[id]<=0; dy<=0;
                        end else if(crate_overlap && escape_right) begin
                            x[id]<=box_x+SIDE;
                            vy[id]<=0; frac[id]<=0; dy<=0;
                        end else if(supported && !launch && prior>=0) begin
                            vy[id]<=0; frac[id]<=0; dy<=0;
                        end else begin
                            vy[id]<=speed; frac[id]<=travel[7:0]; dy<=travel[13:8];
                        end
                    end else if(horizontal && dx!=0) begin
                        dx<=dx-1'b1;
                        if(!wall && !body && (!crate || push_clear)) begin
                            x[id]<=nx;
                            if(crate) box_x<=push_x;
                        end
                    end else if(!horizontal && dy!=0) begin
                        if(wall || body || crate) begin
                            grounded[id]<=dy>0 && (!body || (grounded[!id] && vy[!id]==0));
                            dy<=0; vy[id]<=0; frac[id]<=0;
                        end else begin
                            y[id]<=ny; dy<=dy<0 ? dy+1 : dy-1;
                        end
                    end
                end else begin
                    phase<=0;
                    if(!lever) lever_fired<=0;
                    if(state==PLAY && lever_idle && !lever_fired) begin
                        running<=~running;
                        lever_up<=~lever_up;
                        lever_fired<=1;
                        dwell<=40;
                    end
                    for(i=0;i<7;i=i+1)
                        if(rect(i<3 ? ax : bx,i<3 ? ay : by,16,16,
                            gem_x(i)-8,gem_y(i)-8,gem_x(i)+8,gem_y(i)+8)) gems[i]<=1;
                    if(dead_a || dead_b) begin
                        state<=DEAD; freeze<=30; pending<=0; pause_request<=0;
                        for(i=0;i<2;i=i+1) if(i==0 ? dead_a : dead_b) begin
                            x[i]<=i==0 ? RED_X : BLUE_X; y[i]<=i==0 ? RED_Y : BLUE_Y;
                            vy[i]<=0; frac[i]<=0; grounded[i]<=1; face[i]<=1;
                            buffer_count[i]<=0; grace[i]<=0; act[i]<=0;
                        end
                    end else if(red_ok && blue_ok) state<=WIN;
                end
            end
        end
    end
    wire [1:0] ma=grounded[0] ? {1'b0,act[0][0]^act[0][1]} : vy[0][15] ? 2 : 3;
    wire [1:0] mb=grounded[1] ? {1'b0,act[1][0]^act[1][1]} : vy[1][15] ? 2 : 3;
    temple_view view(px,py,ax,ay,bx,by,face,ma,mb,anim,box_x,box_y,gold_y,violet_y,
                     pad1,pad2,lever_up,red_ok,blue_ok,gems,seconds,state,rgb);
endmodule
