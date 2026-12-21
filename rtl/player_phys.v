`timescale 1ns/1ps
module player_phys #(parameter SPAWN=48, SLOT=1)(
    input clk, reset, step, door, input [1:0] level_id,
    input large_mode, other_large_mode, input [2:0] action,
    input [8:0] lift_y, input lift_moving, lift_up,
    input [9:0] other_x, input [8:0] other_y,
    input [9:0] box_x, input [8:0] box_y,
    output wire [9:0] x, output wire [8:0] y, output wire grounded,
    output wire hit, in_exit, done,
    output wire push_left, push_right,
    output wire facing_right, output wire walking, output wire jumping, falling);
    player_phys_level1 #(.SPAWN(SPAWN),.SLOT(SLOT)) level1(
        .clk(clk),.reset(reset),.step(step),.door(door),.action(action),
        .other_x(other_x),.other_y(other_y),.box_x(box_x),.box_y(box_y),
        .x(x),.y(y),.grounded(grounded),.hit(hit),.in_exit(in_exit),.done(done),
        .push_left(push_left),.push_right(push_right),.facing_right(facing_right),
        .walking(walking),.jumping(jumping),.falling(falling));
endmodule

`timescale 1ns/1ps
module player_phys_level1 #(parameter SPAWN=48, SLOT=1)(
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
    reg [2:0] jump_buffer,coyote;
    wire support,body_x,overlap_box_x_body;
    wire actual_support=support ||
        (body_x && y+16==other_y) || (overlap_box_x_body && y+16==box_y);
    wire launch=(actual_support || coyote!=0) && (action[2] || jump_buffer!=0);
    wire signed [15:0] speed = launch ? JUMP :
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
    map_rom edge0(2'd1,sideways ? probe_x[9:5] : x[9:5],
                  sideways ? y[8:5] : probe_y[8:5],t0);
    map_rom edge1(2'd1,sideways ? probe_x[9:5] : right_edge[9:5],
                  sideways ? bottom[8:5] : probe_y[8:5],t1);
    map_rom tl(2'd1,x[9:5],y[8:5],c0);
    map_rom tr(2'd1,right_edge[9:5],y[8:5],c1);
    map_rom bl(2'd1,x[9:5],bottom[8:5],c2);
    map_rom br(2'd1,right_edge[9:5],bottom[8:5],c3);
    wire platform = (t0==2 && (sideways ? y[4:0] : probe_y[4:0])<12) ||
                    (t1==2 && (sideways ? bottom[4:0] : probe_y[4:0])<12);
    wire solid = platform || t0==1 || t1==1 || (!door && (x>=544 || right_edge<512) && (t0==5 || t1==5));
    wire spike = t0==3 || t1==3;
    assign support = solid || spike;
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
    assign overlap_box_x_body = {1'b0,x} <= box_right && {1'b0,box_x} <= {1'b0,right_edge};
    wire overlap_box_y_candidate = {1'b0,candidate_y} <= box_bottom &&
                                   {1'b0,box_y} <= ({1'b0,candidate_y}+10'd15);
    wire overlap_box_x = {1'b0,candidate_x} <= ({1'b0,box_x}+11'd23) &&
                         {1'b0,box_x} <= cx_right;
    wire overlap_box_y = {1'b0,y} <= box_bottom && {1'b0,box_y} <= {1'b0,bottom};
    wire box_contact = overlap_box_x && overlap_box_y;
    assign body_x = x <= ox_right && other_x <= right_edge;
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
    assign hit = done && spike;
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
            horizontal <= 0; facing_right <= (SPAWN==48); jump_buffer<=0; coyote<=0;
        end else if (phase==0) begin
            if (step) begin
                if(launch) begin jump_buffer<=0; coyote<=0; end
                else begin
                    jump_buffer<=action[2] ? 6 : jump_buffer!=0 ? jump_buffer-1'b1 : 0;
                    coyote<=actual_support ? 4 : coyote!=0 ? coyote-1'b1 : 0;
                end
                phase <= 1;
                rightward <= action[1];
                if(action[0]^action[1]) facing_right<=action[1];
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

// Level 3 advances both bodies in one frame transaction. Resizing is atomic
// and validates the complete destination rectangles, including a head rider.
module level3_physics(
    input clk, reset, step, input [2:0] action_a,action_b,
    input [8:0] lift_y, input lift_moving,lift_up,
    output reg [9:0] ax,bx, output reg [8:0] ay,by,
    output reg [4:0] size_a,size_b, output wire ga,gb,ea,eb,done,
    output reg face_a,face_b, output wire [1:0] motion_a,motion_b,
    output wire lift_safe);
    reg [4:0] phase;
    reg [2:0] aa,bb;
    reg signed [15:0] va,vb;
    reg [7:0] fa,fb;
    reg signed [5:0] ya,yb;
    reg [1:0] xa,xb;
    reg target_a,target_b;
    reg [1:0] scale_div;
    wire scale_tick=scale_div==0;
    reg [8:0] old_lift;
    reg signed [2:0] carry;
    wire [5:0] wa=6'd16+size_a, wb=6'd16+size_b;

    function overlap(input integer x0,y0,w0,h0,x1,y1,w1,h1);
        overlap=x0<x1+w1 && x1<x0+w0 && y0<y1+h1 && y1<y0+h0;
    endfunction
    function blocked(input integer xx,yy,ww,hh,ly);
        blocked=xx<32 || xx+ww>608 || yy<32 || yy+hh>448 ||
            overlap(xx,yy,ww,hh,288,344,192,16) ||
            overlap(xx,yy,ww,hh,544,344,64,16) ||
            overlap(xx,yy,ww,hh,480,ly,64,8);
    endfunction
    wire atop=ax<bx+wb && bx<ax+wa && ay+wa==by;
    wire btop=ax<bx+wb && bx<ax+wa && by+wb==ay;
    assign ga=blocked(ax,ay+1,wa,wa,lift_y) || atop;
    assign gb=blocked(bx,by+1,wb,wb,lift_y) || btop;
    // Door ownership follows the foot center, including enlarged bodies.
    assign ea=ax+(wa>>1)>=544 && ax+(wa>>1)<576 && ay+wa==344;
    assign eb=bx+(wb>>1)>=576 && bx+(wb>>1)<608 && by+wb==344;
    assign done=phase==28;
    assign motion_a=!ga ? (va[15] ? 2 : 3) : (aa[0]^aa[1]) ? 1 : 0;
    assign motion_b=!gb ? (vb[15] ? 2 : 3) : (bb[0]^bb[1]) ? 1 : 0;
    // Grounded foot-center contact sets a persistent target size.
    wire plus_a=ga && ay+wa==448 && ax+(wa>>1)>=224 && ax+(wa>>1)<256;
    wire plus_b=gb && by+wb==448 && bx+(wb>>1)>=224 && bx+(wb>>1)<256;
    wire minus_a=ga && ay+wa==448 && ax+(wa>>1)>=160 && ax+(wa>>1)<192;
    wire minus_b=gb && by+wb==448 && bx+(wb>>1)>=160 && bx+(wb>>1)<192;
    wire onlift_a=ax<544 && ax+wa>480 && ay+wa==lift_y;
    wire onlift_b=bx<544 && bx+wb>480 && by+wb==lift_y;
    wire rides_a=onlift_a || (atop && onlift_b);
    wire rides_b=onlift_b || (btop && onlift_a);
    wire signed [2:0] requested_carry=lift_up ? -3'sd1 : 3'sd1;
    wire signed [10:0] carry_ay=$signed({2'b0,ay})+(rides_a ? requested_carry : 3'sd0);
    wire signed [10:0] carry_by=$signed({2'b0,by})+(rides_b ? requested_carry : 3'sd0);
    wire signed [10:0] next_lift=$signed({2'b0,lift_y})+requested_carry;
    assign lift_safe=!blocked(ax,carry_ay,wa,wa,next_lift) &&
                     !blocked(bx,carry_by,wb,wb,next_lift) &&
                     !overlap(ax,carry_ay,wa,wa,bx,carry_by,wb,wb);

    integer nax,nay,nbx,nby,nwa,nwb,cx,cy,other_y,shift,next_width;
    reg [4:0] nsa,nsb; reg rider,valid;
    always @* begin
        nax=ax; nay=ay; nbx=bx; nby=by; nwa=wa; nwb=wb;
        nsa=size_a; nsb=size_b;
        cx=0; cy=0; other_y=0; shift=0; next_width=16; rider=0; valid=0;

        if(scale_tick && ((target_a && nsa<16) || (!target_a && nsa>0))) begin
            // Validate each intermediate square and carry a supported teammate.
            shift=target_a ? -2 : 2;
            next_width=nwa-shift;
            cx=nax+(shift/2); cy=nay+shift;
            rider=nby+nwb==nay && nax<nbx+nwb && nbx<nax+nwa;
            other_y=nby+(rider ? shift : 0);
            valid=!blocked(cx,cy,next_width,next_width,lift_y) &&
                  !blocked(nbx,other_y,nwb,nwb,lift_y) &&
                  !overlap(cx,cy,next_width,next_width,nbx,other_y,nwb,nwb);
            if(valid) begin
                nax=cx; nay=cy; nby=other_y;
                nsa=nsa-shift; nwa=next_width;
            end
        end

        if(scale_tick && ((target_b && nsb<16) || (!target_b && nsb>0))) begin
            // Validate each intermediate square and carry a supported teammate.
            shift=target_b ? -2 : 2;
            next_width=nwb-shift;
            cx=nbx+(shift/2); cy=nby+shift;
            rider=nay+nwa==nby && nbx<nax+nwa && nax<nbx+nwb;
            other_y=nay+(rider ? shift : 0);
            valid=!blocked(cx,cy,next_width,next_width,lift_y) &&
                  !blocked(nax,other_y,nwa,nwa,lift_y) &&
                  !overlap(cx,cy,next_width,next_width,nax,other_y,nwa,nwa);
            if(valid) begin
                nbx=cx; nby=cy; nay=other_y;
                nsb=nsb-shift; nwb=next_width;
            end
        end

    end

    reg [2:0] buffer_a,buffer_b,coyote_a,coyote_b;
    wire launch_a=(ga || coyote_a!=0) && (aa[2] || buffer_a!=0);
    wire launch_b=(gb || coyote_b!=0) && (bb[2] || buffer_b!=0);
    wire signed [15:0] sa=launch_a ? -16'sd2048 :
                              va>=16'sd1946 ? 16'sd2048 : va+16'sd102;
    wire signed [15:0] sb=launch_b ? -16'sd2048 :
                              vb>=16'sd1946 ? 16'sd2048 : vb+16'sd102;
    wire signed [15:0] dya=sa+$signed({8'b0,fa});
    wire signed [15:0] dyb=sb+$signed({8'b0,fb});
    wire signed [10:0] ax_next=$signed({1'b0,ax})+(aa[1] ? 11'sd1 : -11'sd1);
    wire signed [10:0] bx_next=$signed({1'b0,bx})+(bb[1] ? 11'sd1 : -11'sd1);
    wire signed [10:0] ay_next=$signed({2'b0,ay})+(ya<0 ? -11'sd1 : 11'sd1);
    wire signed [10:0] by_next=$signed({2'b0,by})+(yb<0 ? -11'sd1 : 11'sd1);

    always @(posedge clk) begin
        if(reset) begin
            ax<=48; bx<=80; ay<=432; by<=432; size_a<=0; size_b<=0;
            phase<=0; aa<=0; bb<=0; va<=0; vb<=0; fa<=0; fb<=0;
            ya<=0; yb<=0; xa<=0; xb<=0; face_a<=1; face_b<=0;
            target_a<=0; target_b<=0; scale_div<=0;
            old_lift<=448; carry<=0; buffer_a<=0; buffer_b<=0; coyote_a<=0; coyote_b<=0;
        end else if(phase==0) begin
            if(step) begin
                phase<=1; aa<=action_a; bb<=action_b;
                old_lift<=lift_y;
                carry<=lift_moving ? (lift_up ? -3'sd1 : 3'sd1) : 3'sd0;
            end
        end else begin
            phase<=done ? 0 : phase+1'b1;
            if(phase==1) begin
                ax<=nax; ay<=nay; bx<=nbx; by<=nby;
                size_a<=nsa; size_b<=nsb;
                if(plus_a) target_a<=1; else if(minus_a) target_a<=0;
                if(plus_b) target_b<=1; else if(minus_b) target_b<=0;
                scale_div<=scale_div==2 ? 0 : scale_div+1'b1;
            end else if(phase==2) begin
                // The controller has already moved the platform by one pixel.
                // Carry the whole supported stack. Ordinary movement follows.
                if(carry!=0) begin
                    if((ax<544 && ax+wa>480 && ay+wa==old_lift) ||
                       (atop && bx<544 && bx+wb>480 && by+wb==old_lift)) ay<=$signed({1'b0,ay})+carry;
                    if((bx<544 && bx+wb>480 && by+wb==old_lift) ||
                       (btop && ax<544 && ax+wa>480 && ay+wa==old_lift)) by<=$signed({1'b0,by})+carry;
                end
            end else if(phase==3) begin
                if(aa[0]^aa[1]) face_a<=aa[1];
                if(bb[0]^bb[1]) face_b<=bb[1];
                if(launch_a) begin buffer_a<=0; coyote_a<=0; end
                else begin
                    buffer_a<=aa[2] ? 6 : buffer_a!=0 ? buffer_a-1'b1 : 0;
                    coyote_a<=ga ? 4 : coyote_a!=0 ? coyote_a-1'b1 : 0;
                end
                if(launch_b) begin buffer_b<=0; coyote_b<=0; end
                else begin
                    buffer_b<=bb[2] ? 6 : buffer_b!=0 ? buffer_b-1'b1 : 0;
                    coyote_b<=gb ? 4 : coyote_b!=0 ? coyote_b-1'b1 : 0;
                end
                xa<=aa[0]^aa[1] ? 3 : 0; xb<=bb[0]^bb[1] ? 3 : 0;
                if(ga && !launch_a) begin va<=0; ya<=0; fa<=0; end
                else begin va<=sa; ya<=dya[13:8]; fa<=dya[7:0]; end
                if(gb && !launch_b) begin vb<=0; yb<=0; fb<=0; end
                else begin vb<=sb; yb<=dyb[13:8]; fb<=dyb[7:0]; end
            end else if(phase>=4 && phase<=9) begin
                if(!phase[0] && xa!=0) begin
                    xa<=xa-1'b1;
                    if(!blocked(ax_next,ay,wa,wa,lift_y) &&
                       !overlap(ax_next,ay,wa,wa,bx,by,wb,wb)) ax<=ax_next;
                end
                if(phase[0] && xb!=0) begin
                    xb<=xb-1'b1;
                    if(!blocked(bx_next,by,wb,wb,lift_y) &&
                       !overlap(bx_next,by,wb,wb,ax,ay,wa,wa)) bx<=bx_next;
                end
            end else if(phase>=10 && phase<=25) begin
                if(!phase[0] && ya!=0) begin
                    if(blocked(ax,ay_next,wa,wa,lift_y) ||
                       overlap(ax,ay_next,wa,wa,bx,by,wb,wb)) begin ya<=0; va<=0; fa<=0; end
                    else begin ay<=ay_next; ya<=ya+(ya<0 ? 1 : -1); end
                end
                if(phase[0] && yb!=0) begin
                    if(blocked(bx,by_next,wb,wb,lift_y) ||
                       overlap(bx,by_next,wb,wb,ax,ay,wa,wa)) begin yb<=0; vb<=0; fb<=0; end
                    else begin by<=by_next; yb<=yb+(yb<0 ? 1 : -1); end
                end
            end
        end
    end
endmodule
