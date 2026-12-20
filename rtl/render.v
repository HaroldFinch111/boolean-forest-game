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
    wire [9:0] sunx=x>395 ? x-395:395-x, suny=y>164 ? y-164:164-y;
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
        // Purple sunset scene.  READY and the level menu use the compact layout
        // from the reference screen.  Gameplay adds the tile map separately.
        rgb = y<96 ? 24'h192046 : y<160 ? 24'h353366 :
              y<208 ? 24'h714775 : y<240 ? 24'hb7637c : 24'hff956e;

        // Geometric sun and the layered mountain silhouettes.
        if (sunx<46 && suny<46 && sunx+suny<64 && (y<173 || y[2:0]!=0))
            rgb=24'hffdb96;
        if (y>192+(ridge>>1)) rgb=24'h453867;
        if (y>262+hill) rgb=24'h282852;
        if (y>340+(ridge>>2)) rgb=24'h171c39;

        // Sparse stars keep the upper sky clean.
        if ((x==22 || x==68 || x==132 || x==185 || x==276 || x==334 ||
             x==468 || x==588) && (y==4 || y==34 || y==66 || y==98))
            rgb=24'hd9d9e8;

        // The reference scene has one patterned divider at the right side.
        if ((state==0 || state==1 || state==6) && x>=515 && x<544 && y<422) begin
            rgb=((x[2:0]^y[2:0])<3) ? 24'hd25e68 : 24'h9b435d;
            if (x==515 || x==543) rgb=24'hef8b78;
        end

        if (state==0 || state==1 || state==6) begin
            // Thin cyan header rule.
            if (x>=50 && x<410 && y>=22 && y<30) rgb=24'h66e9e0;

            // Two floating ledges and their dark undersides.
            if (x>=256 && x<384 && y>=321 && y<329)
                rgb=(y<325) ? 24'h66e9e0 : 24'h1d3152;
            if (x>=416 && x<512 && y>=353 && y<361)
                rgb=(y<357) ? 24'h66e9e0 : 24'h1d3152;

            // Bottom floor, segmented in the same rhythm as the reference.
            if (y>=422) begin
                rgb=(y<426) ? 24'hf1d58c : 24'h25294d;
                if (y>=454 && ((x[5:0]==0) || (x[5:0]==31))) rgb=24'h4b4c70;
                if (y>=454 && ((x[5:0]==1) || (x[5:0]==30))) rgb=24'h151a37;
            end

            // Two small triangular floor spikes.
            if (y>=449 && y<480 &&
                ((x>=240-((y-449)>>1) && x<=240+((y-449)>>1)) ||
                 (x>=400-((y-449)>>1) && x<=400+((y-449)>>1)))) begin
                if (x<240 || (x>=400 && x<400+((y-449)>>1))) rgb=24'hffe2a1;
                else rgb=24'hef6671;
            end

            // Tiny red and blue player markers at the lower left.
            if (x>=48 && x<64 && y>=432 && y<448) begin
                rgb=(x==48 || x==63 || y==432 || y==447) ? 24'hffe0a0 : 24'hec765f;
                if (x>=52 && x<60 && y>=436 && y<441) rgb=24'hffb36c;
            end
            if (x>=80 && x<96 && y>=432 && y<448) begin
                rgb=(x==80 || x==95 || y==432 || y==447) ? 24'hdff6ff : 24'h65b9e8;
                if (x>=84 && x<92 && y>=436 && y<441) rgb=24'h9ceff0;
            end

            // Two dark control boxes with cream X marks.
            if (x>=578 && x<608 && y>=418 && y<448) begin
                rgb=(x==578 || x==607 || y==418 || y==447) ? 24'hc3c9d7 : 24'h303954;
                if ((x-578)==(y-418) || (x-578)+(y-418)==29) rgb=24'hf4f1e4;
            end
            if (x>=610 && x<640 && y>=418 && y<448) begin
                rgb=(x==610 || x==639 || y==418 || y==447) ? 24'hc3c9d7 : 24'h303954;
                if ((x-610)==(y-418) || (x-610)+(y-418)==29) rgb=24'hf4f1e4;
            end
        end else begin
            // Playable level tile map and sprites.
            case(tile)
              1: begin
                  rgb=v<3 ? 24'h66e9e0 : 24'h1b214d;
                  if (u==0 || v==31) rgb=24'h12152b;
                  if (x[9:5]==0 || x[9:5]==19) rgb=24'h171c39;
                  if ((x[9:5]!=0 && x[9:5]!=19) &&
                      (x[6:4]+y[6:4])%11==0 && v<7 && u>7 && u<25) rgb=24'hb782a5;
              end
              2: begin
                  if(v<12) rgb=v<3 ? 24'h9ceff0 : v<7 ? 24'h328fb9 :
                                 u[3] ? 24'h273d76:24'h1b214d;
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
                  rgb=door ? 24'h3d5f91 : 24'ha84d63;
                  if(u<3 || u>28 || v<3) rgb=door ? 24'h9beaff : 24'hd77778;
                  if(!door && ((u[2] ^ v[2]) && u>3 && u<28 && v>3 && v<28))
                      rgb=24'hc25c68;
                  if (door && (u==7 || u==8 || u==23 || u==24) && v>4 && v<29)
                      rgb=24'h8bdcf4;
                  if (u>=10 && u<=21 && (v==u || v+u==31 || v==u+1 || v+u==32))
                      rgb=door ? 24'hfff0bd : 24'h9c7c9b;
              end
              7: begin
                  rgb=v<5 ? 24'h64553b : 24'h493f32;
                  if(v>=25 && u>=2 && u<30) rgb=door ? 24'hffe19a : 24'he4ad54;
                  if(v>=21 && v<26 && u>=5 && u<27) rgb=door ? 24'hc18ad0 : 24'hbd7b38;
              end
              8: begin
                  rgb=v<4 ? 24'h57372b : v<12 ? 24'hc35a2d : 24'h693d2e;
                  if(v==3 || v==10) rgb=24'hffba54;
                  if((u==7 || u==23) && v==7+anim_frame) rgb=24'hffe28a;
              end
              9: begin
                  rgb=v<4 ? 24'h30416e : v<12 ? 24'h3d91c1 : 24'h28547b;
                  if(v==3 || v==10) rgb=24'hb9f5ff;
                  if((u==8 || u==24) && v==7+anim_frame) rgb=24'hd0f0ff;
              end
              10: begin
                  rgb=(u==15 || v==0 || v==31) ? 24'hffdf8a : 24'had302d;
                  if((u[3] ^ v[3]) && u>4 && u<27 && v>3 && v<28) rgb=24'hf04e43;
                  if(u>7 && u<24 && v>7 && v<24 && ((u+v)%5<2)) rgb=24'hff9a62;
              end
              11: begin
                  rgb=(u==15 || v==0 || v==31) ? 24'hb8eaff : 24'h208c9d;
                  if((u[3] ^ v[3]) && u>4 && u<27 && v>3 && v<28) rgb=24'h35c9cf;
                  if(u>7 && u<24 && v>7 && v<24 && ((u+v)%5<2)) rgb=24'hb8eaff;
              end
              default: ;
            endcase
            if(x>=480 && x<484 && y>=439 && y<448) rgb=24'h8893b8;
            if(box_visible) rgb=(qx==qy || qx+qy==23) ? 24'hffe09b : 24'h75402e;
            if(box_ink) rgb=((qx[2:0]==0 || qy[2:0]==0) ? 24'h9c673c : 24'hc98a4b);
            if(opaque_a && pa) rgb=color_a;
            if(opaque_b && pb) rgb=color_b;
            if(y>=20 && y<30 && x>=50 && x<410) rgb=24'h66e9e0;
            if(y>=20 && y<32 && x>=442 && x<454) rgb=door ? 24'h8bdcf4:24'hffcc48;
            if(state==3 && (y<5 || y>474 || x<5 || x>634)) rgb=24'hff4769;
        end

        // Opaque center panel keeps the menu readable over the sunset scene.
        if (menu && x>=128 && x<512 && y>=64 && y<408) begin
            rgb=24'h211d4a;
            if (x>=144 && x<496 && (y==94 || y==393)) rgb=24'h8c6a9a;
        end
        if (soon && x>=128 && x<512 && y>=160 && y<320) rgb=24'h211d4a;

        // Selection panel is intentionally simple and uses the same palette.
        if(menu_area && y>=180 && y<316 && y!=224 && y!=225 && y!=272 && y!=273) begin
            rgb=menu_selected ? 24'h66e9e0 : 24'h463a70;
            if(x<182 || x>=458) rgb=menu_selected ? 24'hfff0c9 : 24'h8c6a9a;
        end
        if(ink && (menu || soon || state==1 || state>=4))
            rgb=menu_area && menu_selected ? 24'h192046 :
                state==5 ? 24'hff7182 : state==4 ? 24'h8bdcf4 :
                prompt ? 24'h66e9e0 : 24'hfff0c9;
        if (x>=640 || y>=480) rgb=0;
    end
endmodule

