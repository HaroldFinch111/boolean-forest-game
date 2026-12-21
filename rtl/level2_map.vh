// Temple coordinates. All boxes use half-open pixel intervals.
// Included by both raster and physics. The first three gems belong to fire.
localparam [2:0] READY=1, PLAY=2, DEAD=3, WIN=4, LOST=5, HOLD=7;
localparam [1:0] DRY=0, FIRE=1, WATER=2, VENOM=3;
localparam FLOOR=464, LOW=392, MID=280, HIGH=168, ROOF=94;
localparam YL=16, YR=96, PL=544, PR=624, LH=8;
localparam LEVER=152, PAD1=172, PAD2=488, PAD2_Y=HIGH, PADW=32;
localparam STONE_X=362, STONE_Y=128, SIDE=24, STOP_L=220, STOP_R=496;
localparam RED_X=44, RED_Y=FLOOR-16, BLUE_X=44, BLUE_Y=428-16;
localparam RED_DOOR=516, BLUE_DOOR=568, DOOR_W=40;
function rect;
    input [10:0] x0,y0,w,h,l,t,r,b;
    begin rect=x0<r && x0+w>l && y0<b && y0+h>t; end
endfunction
function rock;
    input [10:0] xx,yy,w,h;
    begin
        rock=xx<16 || xx+w>624 || yy<16 || yy+h>FLOOR ||
             rect(xx,yy,w,h,16,428,164,437) ||
             rect(xx,yy,w,h,568,432,624,FLOOR) ||
             rect(xx,yy,w,h,16,LOW,528,LOW+12) ||
             rect(xx,yy,w,h,YR,MID,624,MID+12) ||
             rect(xx,yy,w,h,16,HIGH,PL,HIGH+12) ||
             rect(xx,yy,w,h,316,152,432,HIGH) ||
             rect(xx,yy,w,h,152,ROOF,624,ROOF+12) ||
             rect(xx,yy,w,h,168,78,228,ROOF) ||
             rect(xx,yy,w,h,16,114,68,126);
    end
endfunction
// The crate may rest on a platform top and slide across its upper edge.
// Actors still use rock(), so this exception only affects crate motion.
function crate_rock;
    input [10:0] xx,yy,w,h;
    begin
        crate_rock=rock(xx,yy,w,h);
        if(yy+h<=HIGH)
            crate_rock=crate_rock && !rect(xx,yy,w,h,316,152,432,HIGH);
    end
endfunction
function [1:0] liquid;
    input [10:0] xx,foot,w;
    begin
        liquid=DRY;
        if(foot==FLOOR && xx<300 && xx+w>260) liquid=FIRE;
        if(foot==FLOOR && xx<432 && xx+w>392) liquid=WATER;
        if(foot==LOW && xx<416 && xx+w>356) liquid=VENOM;
    end
endfunction
function [9:0] gem_x;
    input [2:0] i;
    case(i)
        0:gem_x=280; 1:gem_x=132; 2:gem_x=198;
        3:gem_x=412; 4:gem_x=388; 5:gem_x=42; default:gem_x=391;
    endcase
endfunction
function [8:0] gem_y;
    input [2:0] i;
    case(i)
        0,3:gem_y=448; 1,4:gem_y=264; 2:gem_y=62;
        5:gem_y=98; default:gem_y=78;
    endcase
endfunction
function at_door;
    input [9:0] xx; input [8:0] yy; input [9:0] dx;
    begin at_door=yy+16==ROOF && xx+8>=dx && xx+8<dx+DOOR_W; end
endfunction
function on_pad;
    input [9:0] xx; input [8:0] yy; input [9:0] px; input [8:0] py;
    begin on_pad=yy+16==py && xx<px+PADW && xx+16>px; end
endfunction
