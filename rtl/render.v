`timescale 1ns/1ps
module render(input [9:0] x,y,ax,bx,box_x, input [8:0] ay,by,box_y,
              input door,input [2:0] state,input [6:0] seconds,input bars,
              input [1:0] selected,input [1:0] motion_a,motion_b,input anim_frame,
              input face_a,face_b,
              output reg [23:0] rgb);
    wire [3:0] tile;
    map_rom scenery(x[9:5],y[8:5],tile);
    wire [4:0] u=x[4:0], v=y[4:0];
    wire [9:0] dx=x-ax,dy=y-ay,ex=x-bx,ey=y-by;
    wire pa=dx<16 && dy<16, pb=ex<16 && ey<16;
    wire [9:0] qx=x-box_x,qy=y-box_y;
    wire box_visible=qx<24 && qy<24;
    wire box_ink=box_visible && (qx<3 || qx>20 || qy<3 || qy>20 ||
                    ((qx[2:0]==0 || qy[2:0]==0) && qx>3 && qx<20 && qy>3 && qy<20));
    wire [3:0] sprite_ax=dx[3:0],sprite_ay=dy[3:0];
    wire [3:0] sprite_bx=ex[3:0],sprite_by=ey[3:0];
    wire opaque_a,opaque_b;
    wire [23:0] color_a,color_b;
    player_sprite sprite_a(sprite_ax,sprite_ay,motion_a,anim_frame,face_a,1'b0,opaque_a,color_a);
    player_sprite sprite_b(sprite_bx,sprite_by,motion_b,anim_frame,face_b,1'b1,opaque_b,color_b);
    wire [7:0] ridge=x[8] ? ~x[7:0]:x[7:0];
    wire [7:0] nearer=x[7:0]+8'd52;
    wire [6:0] hill=nearer[7] ? nearer[6:0]:~nearer[6:0];
    wire [9:0] sunx=x>552 ? x-552:552-x, suny=y>116 ? y-116:116-y;
    wire [3:0] tooth=u[3] ? ~u[2:0]:u[2:0];
    function [6:0] canopy_line(input [4:0] column);
        case(column)
          0:canopy_line=42; 1:canopy_line=54; 2:canopy_line=68; 3:canopy_line=60;
          4:canopy_line=48; 5:canopy_line=72; 6:canopy_line=62; 7:canopy_line=50;
          8:canopy_line=70; 9:canopy_line=58; 10:canopy_line=44; 11:canopy_line=66;
          12:canopy_line=74; 13:canopy_line=56; 14:canopy_line=46; 15:canopy_line=70;
          16:canopy_line=62; 17:canopy_line=48; 18:canopy_line=68; default:canopy_line=52;
        endcase
    endfunction
    wire canopy = y < 70;
    wire tree_a=(x>=78 && x<96 && y>86 && y<448);
    wire tree_b=(x>=310 && x<326 && y>112 && y<448);
    wire tree_c=(x>=526 && x<542 && y>92 && y<448);
    wire firefly=((x>=70 && x<73 && y>=102 && y<105) ||
                  (x>=218 && x<221 && y>=174 && y<177) ||
                  (x>=474 && x<477 && y>=132 && y<135) ||
                  (x>=586 && x<589 && y>=302 && y<305) ||
                  (x>=246 && x<249 && y>=270 && y<273)) &&
                 (anim_frame || x[2]);
    wire [9:0] bar_end=50+{seconds,2'b0};
    // Five columns per letter, one blank column between letters.
    function [34:0] glyph(input [7:0] ch);
        case(ch)
          "A": glyph=35'b01110_10001_10001_11111_10001_10001_10001;
          "C": glyph=35'b01110_10001_10000_10000_10000_10001_01110;
          "D": glyph=35'b11110_10001_10001_10001_10001_10001_11110;
          "E": glyph=35'b11111_10000_10000_11110_10000_10000_11111;
          "G": glyph=35'b01110_10001_10000_10111_10001_10001_01110;
          "I": glyph=35'b11111_00100_00100_00100_00100_00100_11111;
          "L": glyph=35'b10000_10000_10000_10000_10000_10000_11111;
          "M": glyph=35'b10001_11011_10101_10101_10001_10001_10001;
          "N": glyph=35'b10001_11001_11001_10101_10011_10011_10001;
          "O": glyph=35'b01110_10001_10001_10001_10001_10001_01110;
          "P": glyph=35'b11110_10001_10001_11110_10000_10000_10000;
          "R": glyph=35'b11110_10001_10001_11110_10100_10010_10001;
          "S": glyph=35'b01111_10000_10000_01110_00001_00001_11110;
          "T": glyph=35'b11111_00100_00100_00100_00100_00100_00100;
          "U": glyph=35'b10001_10001_10001_10001_10001_10001_01110;
          "V": glyph=35'b10001_10001_10001_10001_10001_01010_00100;
          "W": glyph=35'b10001_10001_10001_10101_10101_10101_01010;
          "Y": glyph=35'b10001_10001_01010_00100_00100_00100_00100;
          "1": glyph=35'b00100_01100_00100_00100_00100_00100_01110;
          "2": glyph=35'b01110_10001_00001_00010_00100_01000_11111;
          "3": glyph=35'b11110_00001_00001_01110_00001_00001_11110;
          default:glyph=0;
        endcase
    endfunction
    // 32 px character cells with a 20 x 28 px glyph, centered per line.
    wire menu=state==0, soon=state==6;
    wire [1:0] menu_row=y<224 ? 0 : y<272 ? 1 : 2;
    wire menu_selected=selected==menu_row;
    wire menu_area=menu && y>=176 && y<320 && x>=176 && x<464;
    wire prompt=menu && y>=352;
    wire [87:0] label_text=menu_area ?
                             (menu_row==0 ? "LEVEL 1    " :
                              menu_row==1 ? "LEVEL 2    " : "LEVEL 3    ") :
                           prompt ? "PRESS ENTER" :
                           menu ? "SELECT     " : soon ? "COMING SOON" :
                           state==1 ? "READY      " : state==2 ? "FOREST 1   " : state==4 ? "WIN        " :
                           state==5 ? "LOST       " : "           ";
    wire [9:0] tx=x-(menu_area ? 214 : prompt || soon ? 150 : menu ? 230 :
                     state==1 ? 246 : state==4 ? 278 : 262);
    wire [9:0] ty=y-(menu_area ? (menu_row==0 ? 186 : menu_row==1 ? 234 : 282) :
                     prompt ? 352 : soon ? 226 : menu ? 106 : 64);
    wire [8:0] text_col = tx<352 ? {1'b0,tx[8:5]} : 9'd0;
    wire [34:0] bitmap=(menu || soon || state==1 || state>=4) ?
                     glyph(label_text[87-text_col*8 -: 8]) : 35'd0;
    wire ink=(tx<352 && tx[4:0]<20 && ty<28) ?
             bitmap[34-ty[4:2]*5-tx[4:2]] : 1'b0;

    always @* begin
        // Deep forest canopy, distant trunks and soft emerald lanterns.
        rgb = y<150 ? (canopy ? 24'h173d36 : 24'h21463d) :
              y<300 ? 24'h264b3c : y<420 ? 24'h31513d : 24'h3b553e;
        if (tree_a || tree_b || tree_c) begin
            rgb=24'h19392f;
            if(x[3:0]==0 || x[3:0]==1) rgb=24'h244b39;
        end
        if ((x>=68 && x<78 && y>=160 && y<168) ||
            (x>=294 && x<310 && y>=206 && y<214) ||
            (x>=510 && x<526 && y>=176 && y<184)) rgb=24'h214b38;
        if(canopy && (x[5:3]==3'b001 || x[6:4]==3'b101))
            rgb=(y[3] ^ x[4]) ? 24'h28563b : 24'h356344;
        if(firefly) rgb=24'hd5f4a4;
        if (sunx<24 && suny<24 && sunx+suny<32 && y<173)
            rgb=(sunx+suny<16) ? 24'hf7d894 : 24'hd8bd79;
        // Twisting vines at the room edges give landmarks without obscuring jumps.
        if((x>=26 && x<58 && y>=104 && y<238 &&
            ((x[4:1]+y[5:3])%9<2 || y[5:2]==0)) ||
           (x>=580 && x<612 && y>=120 && y<262 &&
            ((x[4:1]+y[5:3])%10<2 || y[5:2]==1)))
            rgb=(y[3:1]==x[4:2]) ? 24'h72a95c : 24'h487b4b;
        if(!menu && !soon) begin
        case(tile)
          1: begin
              rgb=(u==0 || v==0) ? 24'h506c48 :
                  ((v[4:2]==u[4:2] && v[1:0]==0) ? 24'h344b39 : 24'h42583c);
              if ((u[4:2]==v[4:2] && u[1:0]==0) || (v[4:0]==15 && u[4:2]!=v[4:2]))
                  rgb=24'h263d32;
              if ((x[6:4]+y[6:4])%11==0 && v<7 && u>7 && u<25) rgb=24'h63834b;
          end
          2: begin
              rgb=v<4 ? 24'h88a967 : v<9 ? 24'h55784a : 24'h3d5840;
              if(v==3 && u[3:1]!=0) rgb=24'hc0c47a;
              if((u==0 && v>4) || (v==15 && u>5)) rgb=24'h273f34;
          end
          3: begin
              rgb=v<8 ? 24'h593b29 : 24'hb74624;
              if(v<5 && (u[2:0]==0 || u[2:0]==7)) rgb=24'hf5a33f;
              if(v>=8 && ((u+v+anim_frame*3)%13<4)) rgb=24'hffcf55;
              if(v>=18 && ((u*3+v)%17<3)) rgb=24'hed6330;
          end
          5: if(!door) begin
              rgb=((u<3 || u>28) && v>4) ? 24'h503e32 : 24'h6b553a;
              if(v[4:2]==u[4:2]) rgb=24'h795f3e;
              if(v<4) rgb=24'hb19960;
          end
          6: begin
              rgb=door ? 24'h1b654a : 24'h314c3a;
              if(u<3 || u>28 || v<3) rgb=door ? 24'ha9d978 : 24'h738556;
              if (door && (u==7 || u==8 || u==23 || u==24) && v>4 && v<29)
                  rgb=24'h65cba0;
              if (u>=10 && u<=21 && (v==u || v+u==31 || v==u+1 || v+u==32))
                  rgb=door ? 24'he9f1b0 : 24'h77836a;
          end
          7: begin
              rgb=v<5 ? 24'h64553b : 24'h493f32;
              if(v>=25 && u>=2 && u<30) rgb=door ? 24'ha7d875 : 24'he4ad54;
              if(v>=21 && v<26 && u>=5 && u<27) rgb=door ? 24'h52875a : 24'hbd7b38;
          end
          8: begin
              rgb=v<4 ? 24'h57372b : v<12 ? 24'hc35a2d : 24'h693d2e;
              if(v==3 || v==10) rgb=24'hffba54;
              if((u==7 || u==23) && v==7+anim_frame) rgb=24'hffe28a;
          end
          9: begin
              rgb=v<4 ? 24'h35594a : v<12 ? 24'h3d9b91 : 24'h28576a;
              if(v==3 || v==10) rgb=24'h9ce9c8;
              if((u==8 || u==24) && v==7+anim_frame) rgb=24'hd0f8de;
          end
          10: begin
              rgb=(u==15 || v==0 || v==31) ? 24'hffdf8a : 24'had302d;
              if((u[3] ^ v[3]) && u>4 && u<27 && v>3 && v<28) rgb=24'hf04e43;
              if(u>7 && u<24 && v>7 && v<24 && ((u+v)%5<2)) rgb=24'hff9a62;
          end
          11: begin
              rgb=(u==15 || v==0 || v==31) ? 24'hb8fff0 : 24'h208c9d;
              if((u[3] ^ v[3]) && u>4 && u<27 && v>3 && v<28) rgb=24'h35c9cf;
              if(u>7 && u<24 && v>7 && v<24 && ((u+v)%5<2)) rgb=24'hb8fff0;
          end
          default: ;
        endcase
        if(x>=480 && x<484 && y>=439 && y<448) rgb=24'h8893b8;
        if(box_visible) rgb=(qx==qy || qx+qy==23) ? 24'hffe09b : 24'h75402e;
        if(box_ink) rgb=((qx[2:0]==0 || qy[2:0]==0) ? 24'h9c673c : 24'hc98a4b);
        if(opaque_a && pa) rgb=color_a;
        if(opaque_b && pb) rgb=color_b;
        if(y>=20 && y<34 && x>=44 && x<420) begin
            rgb=(x<48 || x>=416 || y<23 || y>=31) ? 24'ha9c77a :
                x>=bar_end ? 24'h263d32 : seconds<=10 ? 24'hd85b45 : 24'hb8d879;
        end
        if(y>=38 && y<54 && x>=244 && x<396)
            rgb=(x<248 || x>=392 || y<41 || y>=51) ? 24'h927f50 : 24'h5b4a32;
        if(y>=20 && y<32 && x>=442 && x<454) rgb=door ? 24'h75ef98:24'hffcc48;
        if(state==3 && (y<5 || y>474 || x<5 || x>634)) rgb=24'hff4769;
        end else begin
            if(x>=128 && x<512 && y>=80 && y<408) rgb=24'h192046;
            if(x>=144 && x<496 && (y==94 || y==393)) rgb=24'h596080;
            if(menu_area && y>=180 && y<316 && y!=224 && y!=225 && y!=272 && y!=273) begin
                rgb=menu_selected ? 24'h79efd1 : 24'h30365a;
                if(x<182 || x>=458) rgb=menu_selected ? 24'hfff0c9 : 24'h596080;
            end
        end
        if(ink && (menu || soon || state==1 || state>=4))
            rgb=menu_area && menu_selected ? 24'h192046 :
                state==5 ? 24'hff7182 : state==4 ? 24'h7dffb1 :
                prompt ? 24'h79efd1 : 24'hfff0c9;
        if(state==2 && tile==0 && !box_visible && !pa && !pb)
            rgb = (y<150) ? 24'h21463d : y<300 ? 24'h264b3c : y<420 ? 24'h31513d : 24'h3b553e;
        if(bars) case(x/80)
            0:rgb=24'hffffff; 1:rgb=24'hffff00; 2:rgb=24'h00ffff; 3:rgb=24'h00ff00;
            4:rgb=24'hff00ff; 5:rgb=24'hff0000; 6:rgb=24'h0000ff; default:rgb=0;
        endcase
        if (x>=640 || y>=480) rgb=0;
    end
endmodule
