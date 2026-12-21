`timescale 1ns/1ps
module tb_visual;
    reg [9:0] x=0,y=0;
    reg [9:0] ax=128,bx=192;
    reg [8:0] ay=240,by=240;
    reg [4:0] size_a=0,size_b=0;
    reg [1:0] ma=0,mb=0;
    reg face_a=1,face_b=1,anim=0;
    wire [23:0] c1,c3;
    render r1(x,y,ax,bx,10'd352,ay,by,9'd424,1'b0,3'd2,7'd90,1'b0,
        2'd0,ma,mb,anim,face_a,face_b,2'd1,5'd0,5'd0,9'd448,c1);
    render r3(x,y,ax,bx,10'd352,ay,by,9'd424,1'b0,3'd2,7'd90,1'b0,
        2'd2,ma,mb,anim,face_a,face_b,2'd3,size_a,size_b,9'd448,c3);
    reg [3:0] sx=0,sy=0;
    reg team=0;
    wire op;
    wire [23:0] expected;
    player_sprite sprite(sx,sy,ma,anim,face_a,team,op,expected);
    integer xx,yy,m,f,a,t,scale,ix,iy;
    integer diff_walk=0,diff_jump=0,diff_face=0;
    reg [24:0] idle [0:255];
    initial begin
        // All unobstructed pixels of the shared sky must be identical.
        ax=48; bx=80; ay=432; by=432;
        for(yy=40;yy<300;yy=yy+1) for(xx=40;xx<608;xx=xx+1) begin
            if(xx<512 || xx>=544) begin
                x=xx; y=yy; #1;
                if(c1!==c3) $fatal(1,"sunset mismatch at %0d,%0d",xx,yy);
            end
        end
        ax=128; bx=192; ay=240; by=240;
        // Every intermediate square uses floor(local*16/width) on both axes.
        for(t=0;t<2;t=t+1) for(m=0;m<4;m=m+1)
        for(f=0;f<2;f=f+1) for(a=0;a<2;a=a+1)
        for(scale=0;scale<=16;scale=scale+2) begin
            team=t; ma=m; mb=m; face_a=f; face_b=f; anim=a;
            size_a=scale; size_b=scale;
            for(yy=0;yy<16+scale;yy=yy+1) for(xx=0;xx<16+scale;xx=xx+1) begin
                sx=xx*16/(16+scale); sy=yy*16/(16+scale);
                x=(t ? 192 : 128)+xx; y=240+yy; #1;
                if(t ? (r3.sbx!==sx || r3.sby!==sy || r3.ob!==op) :
                       (r3.sax!==sx || r3.say!==sy || r3.oa!==op))
                    $fatal(1,"intermediate coordinate or transparency mismatch");
                if(op && c3!==expected) $fatal(1,"sprite scale/mirror/motion mismatch at width %0d",16+scale);
            end
        end
        // Ensure direction and movement really produce distinct artwork.
        ma=0; face_a=1; anim=0; team=0;
        for(yy=0;yy<16;yy=yy+1) for(xx=0;xx<16;xx=xx+1) begin
            sx=xx; sy=yy; #1; idle[yy*16+xx]={op,expected};
        end
        for(yy=0;yy<16;yy=yy+1) for(xx=0;xx<16;xx=xx+1) begin
            sx=xx; sy=yy; ma=1; face_a=1; anim=1; #1;
            if({op,expected}!==idle[yy*16+xx]) diff_walk=diff_walk+1;
            ma=2; #1; if({op,expected}!==idle[yy*16+xx]) diff_jump=diff_jump+1;
            ma=0; face_a=0; #1; if({op,expected}!==idle[yy*16+xx]) diff_face=diff_face+1;
        end
        if(diff_walk==0 || diff_jump==0 || diff_face==0) $fatal(1,"missing distinct animation/direction");
        $display("VISUAL_REGRESSION_PASS"); $finish;
    end
endmodule
