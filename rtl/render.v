`timescale 1ns/1ps
module render(input [9:0] x,y,ax,bx,box_x, input [8:0] ay,by,box_y,
              input door,input [2:0] state,input [6:0] seconds,input bars,
              input [1:0] selected,input [1:0] motion_a,motion_b,input anim_frame,
              input face_a,face_b,input [1:0] level_id,input [4:0] size_a,size_b,
              input [8:0] lift_y, output reg [23:0] rgb);
    wire [23:0] level1_rgb;
    render_level1_original level1_scene(x,y,ax,bx,box_x,ay,by,box_y,door,
        state,seconds,1'b0,selected,motion_a,motion_b,anim_frame,face_a,face_b,level1_rgb);
    wire [9:0] dx=x-ax,dy=y-ay,ex=x-bx,ey=y-by;
    wire pa=dx<(16+size_a) && dy<(16+size_a);
    wire pb=ex<(16+size_b) && ey<(16+size_b);
    // Identical nearest-neighbor mapping on both axes for every square size.
    // Fixed comparison thresholds avoid a variable divider in the pixel path.
    function [3:0] sprite_coord(input [5:0] offset,input [5:0] width);
        integer i;
        begin
            sprite_coord=0;
            for(i=1;i<16;i=i+1)
                if({offset,4'b0}>=i*width) sprite_coord=i;
        end
    endfunction
    wire [5:0] width_a=6'd16+size_a,width_b=6'd16+size_b;
    wire [3:0] sax=sprite_coord(dx[5:0],width_a), say=sprite_coord(dy[5:0],width_a);
    wire [3:0] sbx=sprite_coord(ex[5:0],width_b), sby=sprite_coord(ey[5:0],width_b);
    wire oa,ob; wire [23:0] ca,cb;
    player_sprite sprite_a(sax,say,motion_a,anim_frame,face_a,1'b0,oa,ca);
    player_sprite sprite_b(sbx,sby,motion_b,anim_frame,face_b,1'b1,ob,cb);
    wire [7:0] ridge=x[8] ? ~x[7:0]:x[7:0];
    wire [7:0] nearer=x[7:0]+8'd52;
    wire [6:0] hill=nearer[7] ? nearer[6:0]:~nearer[6:0];
    wire [9:0] sunx=x>395 ? x-395:395-x, suny=y>164 ? y-164:164-y;
    wire [9:0] bar_end=50+{seconds,2'b0};
    wire press_plus=(ay+(16+size_a)==448 && ax+(8+(size_a>>1))>=224 && ax+(8+(size_a>>1))<256) ||
                    (by+(16+size_b)==448 && bx+(8+(size_b>>1))>=224 && bx+(8+(size_b>>1))<256);
    wire press_minus=(ay+(16+size_a)==448 && ax+(8+(size_a>>1))>=160 && ax+(8+(size_a>>1))<192) ||
                     (by+(16+size_b)==448 && bx+(8+(size_b>>1))>=160 && bx+(8+(size_b>>1))<192);
    wire plate_minus=x>=160 && x<192, plate_plus=x>=224 && x<256;
    wire plate=plate_minus || plate_plus;
    wire [4:0] u=x[4:0];
    wire pressed=plate_minus ? press_minus : press_plus;
    wire upper_pressed=(ay+(16+size_a)==344 && ax<432 && ax+(16+size_a)>400) ||
                       (by+(16+size_b)==344 && bx<432 && bx+(16+size_b)>400);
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

    wire [87:0] label_text=state==1 ? "READY      " : state==4 ? "WIN        " :
                            state==5 ? "LOST       " : "           ";
    wire [9:0] tx=x-(state==1 ? 246 : state==4 ? 278 : 262),ty=y-64;
    wire [34:0] bitmap=glyph(label_text[87-tx[8:5]*8 -: 8]);
    wire ink=tx<352 && tx[4:0]<20 && ty<28 && bitmap[34-ty[4:2]*5-tx[4:2]];
    always @* begin
        rgb = y<96 ? 24'h192046 : y<160 ? 24'h353366 :
              y<208 ? 24'h714775 : y<240 ? 24'hb7637c : 24'hff956e;
        if (y<160 && x[5:0]=={y[6:4],3'd5} && y[4:0]==x[9:5]) rgb=24'hfff6dd;
        if (sunx<46 && suny<46 && sunx+suny<64 && (y<173 || y[2:0]!=0))
            rgb=24'hffdb96;
        if (y>192+(ridge>>1)) rgb=24'h453867;
        if (y>262+hill) rgb=24'h282852;
        if (y>340+(ridge>>2)) rgb=24'h171c39;

        if(y>=448) begin
            rgb=y<451 ? 24'h83efd5 : y<455 ? 24'h338c8b : 24'h303354;
            if((x[4:0]==0 || y[4:0]==31) && y>=455) rgb=24'h12152b;
        end
        if((x<32 || x>=608 || y<32) && y>=40 && y<448) rgb=24'h171c39;
        if(((x>=288 && x<480) || (x>=544 && x<608)) && y>=344 && y<360) begin
            rgb=y<347 ? 24'h9bf4d2 : y<351 ? 24'h309795 : 24'h234268;
            if(y>=351 && x[3:0]==0) rgb=24'h19345a;
        end
        // Recessed button bases and clearly separated + / - symbol plaques.
        if(plate && y>=444 && y<448) rgb=24'hf4ce91;
        if(plate && u>=5 && u<27 && y>=(pressed ? 444 : 440) && y<447)
            rgb=(u==5 || u==26) ? 24'h8d3c55 : pressed ? 24'hce6474 : 24'hff817f;
        if(plate && u>=8 && u<24 && y>=413 && y<430) begin
            rgb=(u==8 || u==23 || y==413 || y==429) ? 24'had789d : 24'h272442;
            if((u>=11 && u<=20 && y>=420 && y<=422) ||
               (plate_plus && u>=15 && u<=17 && y>=416 && y<=426)) rgb=24'hffe5bb;
        end
        // High switch has an upward arrow, the elevator has two guides.
        if(x>=400 && x<432 && y>=340 && y<344) rgb=24'hf4ce91;
        if(x>=404 && x<428 && y>=(upper_pressed ? 340 : 336) && y<343)
            rgb=upper_pressed ? 24'hffcf84 : 24'hcb7898;
        if(x>=412 && x<=420 && y>=319 && y<=322) rgb=24'hffe5bb;
        if(x>=415 && x<=417 && y>=317 && y<=330) rgb=24'hffe5bb;
        if((x==486 || x==537) && y>=344 && y<456 && y[2:0]<4) rgb=24'h596080;
        if(x>=480 && x<544 && y>=lift_y && y<lift_y+8) begin
            rgb=y<lift_y+3 ? 24'h9bf4d2 : 24'h234268;
            if(y>=lift_y+3 && x[3:0]==0) rgb=24'h19345a;
        end
        // Separate red and blue doors. Their 32px bays match the exit tests.
        if(x>=544 && x<608 && y>=300 && y<344) begin
            rgb=24'h242440;
            if(x[4:0]<3 || x[4:0]>=29 || y<303)
                rgb=x<576 ? 24'hff817f : 24'h80c9ff;
            else if(x[4:0]==4 || x[4:0]==27 || y==304)
                rgb=x<576 ? 24'ha34b68 : 24'h447bb7;
            if(x[4:0]>=23 && x[4:0]<=24 && y>=323 && y<=325) rgb=24'hffe5bb;
        end
        if(pa && oa) rgb=ca;
        if(pb && ob) rgb=cb;
        if(y>=22 && y<30 && x>=50 && x<410)
            rgb=x>=bar_end ? 24'h34385b : seconds<=10 ? 24'hff4769 : 24'h79efd1;
        if(ink) rgb=state==5 ? 24'hff7182 : 24'hfff0c9;
        if(level_id!=3 || state==0 || state==6) rgb=level1_rgb;
        if(x>=640 || y>=480) rgb=0;
    end
endmodule

`timescale 1ns/1ps
module render_level1_original(input [9:0] x,y,ax,bx,box_x, input [8:0] ay,by,box_y,
              input door,input [2:0] state,input [6:0] seconds,input bars,
              input [1:0] selected,input [1:0] motion_a,motion_b,input anim_frame,
              input face_a,face_b,
              output reg [23:0] rgb);
    wire [3:0] tile;
    map_rom scenery(2'd1,x[9:5],y[8:5],tile);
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
                           state==1 ? "READY      " : state==4 ? "WIN        " :
                           state==5 ? "LOST       " : "           ";
    wire [9:0] tx=x-(menu_area ? 214 : prompt || soon ? 150 : menu ? 230 :
                     state==1 ? 246 : state==4 ? 278 : 262);
    wire [9:0] ty=y-(menu_area ? (menu_row==0 ? 186 : menu_row==1 ? 234 : 282) :
                     prompt ? 352 : soon ? 226 : menu ? 106 : 64);
    wire [34:0] bitmap=glyph(label_text[87-tx[8:5]*8 -: 8]);
    wire ink=tx<352 && tx[4:0]<20 && ty<28 && bitmap[34-ty[4:2]*5-tx[4:2]];

    always @* begin
        rgb = y<96 ? 24'h192046 : y<160 ? 24'h353366 :
              y<208 ? 24'h714775 : y<240 ? 24'hb7637c : 24'hff956e;
        if (y<160 && x[5:0]=={y[6:4],3'd5} && y[4:0]==x[9:5]) rgb=24'hfff6dd;
        if (sunx<46 && suny<46 && sunx+suny<64 && (y<173 || y[2:0]!=0))
            rgb=24'hffdb96;
        if (y>192+(ridge>>1)) rgb=24'h453867;
        if (y>262+hill) rgb=24'h282852;
        if (y>340+(ridge>>2)) rgb=24'h171c39;
        if(!menu && !soon) begin
        case(tile)
          1: rgb=v<3 ? 24'h83efd5 : v<7 ? 24'h338c8b :
                 (u==0 || v==31) ? 24'h12152b : 24'h303354;
          2: if(v<12) rgb=v<3 ? 24'h9bf4d2 : v<7 ? 24'h309795 :
                             u[3] ? 24'h234268:24'h19345a;
          3: if(v+{tooth,2'b0}>=28) rgb=v<12 ? 24'hffe0aa:24'hff4769;
          5: if(!door) rgb=u<3 || u>28 ? 24'h693850 :
                         (u[3]^v[3]) ? 24'ha34b58:24'hda6559;
          6: begin
              rgb=door ? 24'h197863:24'h314158;
              if (u<2 || u>29 || v<2 || v>29) rgb=door ? 24'h78ffab:24'h778497;
              if (u>=10 && u<=21 && (v==u || v+u==31 || v==u+1 || v+u==32)) rgb=24'hffffff;
          end
          7: begin
              if(v>=26) rgb=24'h393951;
              if(v>=(door ? 29 : 24) && u>=1 && u<31)
                  rgb=door ? 24'h78ffab : 24'hffcc48;
          end
          default: ;
        endcase
        if(x>=480 && x<484 && y>=439 && y<448) rgb=24'h8893b8;
        if(box_visible) rgb=(qx==qy || qx+qy==23) ? 24'hffe09b : 24'h75402e;
        if(box_ink) rgb=((qx[2:0]==0 || qy[2:0]==0) ? 24'h9c673c : 24'hc98a4b);
        if(opaque_a && pa) rgb=color_a;
        if(opaque_b && pb) rgb=color_b;
        if(y>=22 && y<30 && x>=50 && x<410)
            rgb=x>=bar_end ? 24'h34385b : seconds<=10 ? 24'hff4769:24'h79efd1;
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
        if(ink) rgb=menu_area && menu_selected ? 24'h192046 :
                    state==5 ? 24'hff7182 : state==4 ? 24'h7dffb1 :
                    prompt ? 24'h79efd1 : 24'hfff0c9;
        if(bars) case(x/80)
            0:rgb=24'hffffff; 1:rgb=24'hffff00; 2:rgb=24'h00ffff; 3:rgb=24'h00ff00;
            4:rgb=24'hff00ff; 5:rgb=24'hff0000; 6:rgb=24'h0000ff; default:rgb=0;
        endcase
        if (x>=640 || y>=480) rgb=0;
    end
endmodule

