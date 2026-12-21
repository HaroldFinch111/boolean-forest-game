`timescale 1ns/1ps
// Cat-eared 16x16 pixel art. The renderer scales both axes together at 2x.
module player_sprite(
    input wire [3:0] px,py, input wire [1:0] motion,
    input wire walk_frame,facing_right,blue_team,
    output reg opaque, output reg [23:0] rgb);
    wire [3:0] sx=facing_right ? px : 4'd15-px;
    reg head,ear,torso,feet,tail,outline,eye,shine,belly;
    always @* begin
        ear=py<=3 && ((sx<=3 && py>=1) || (sx>=12 && py>=1));
        head=(py>=3 && py<=9) || (py==10 && sx>=1 && sx<=14);
        torso=py>=10 && py<=14 && sx>=5 && sx<=10;
        tail=motion==2 ? (sx>=2 && sx<=4 && py>=10 && py<=11) :
                        (sx>=2 && sx<=4 && py>=12 && py<=13);
        feet=0;
        if(motion==1) begin
            if(walk_frame) feet=(py>=14 && sx>=4 && sx<=6) || (py==14 && sx>=9 && sx<=12);
            else feet=(py==14 && sx>=3 && sx<=6) || (py>=14 && sx>=9 && sx<=11);
        end else if(motion==2) begin
            feet=(py==13 && sx>=4 && sx<=6) || (py==13 && sx>=9 && sx<=11);
        end else if(motion==3) begin
            feet=py>=14 && ((sx>=4 && sx<=6) || (sx>=10 && sx<=12));
        end else feet=py>=14 && ((sx>=5 && sx<=7) || (sx>=9 && sx<=11));
        opaque=ear || head || torso || feet || tail;
        outline=(ear && (py==1 || sx==0 || sx==15)) ||
                (head && (sx==0 || sx==15 || py==3 || py==10)) ||
                (torso && (sx==5 || sx==10)) || (feet && py==15) || tail;
        eye=(py>=6 && py<=7 && ((sx>=4 && sx<=5) || (sx>=11 && sx<=12)));
        shine=py==6 && (sx==4 || sx==11);
        belly=torso && sx>=7 && sx<=9 && py>=11 && py<=12;
        rgb=blue_team ? 24'h80beef : 24'hf88e9e;
        if(py==4 && sx>=2 && sx<=13) rgb=blue_team ? 24'hacdafa : 24'hffb2bb;
        if(outline) rgb=blue_team ? 24'h496d9a : 24'h925365;
        if(ear && py==2 && (sx==2 || sx==13)) rgb=24'hffe4dc;
        if(belly) rgb=24'hfff0e1;
        if(eye) rgb=24'h202238;
        if(shine) rgb=24'hf6fbff;
        if(py==9 && sx==9) rgb=24'ha15473;
        if(!opaque) rgb=0;
    end
endmodule
