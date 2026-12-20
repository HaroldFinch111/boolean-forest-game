`timescale 1ns/1ps
module tb_game;
 reg clk=0,reset=1,tick=0,restart=0; reg [9:0] keys=0;
 always #20 clk=!clk;
 wire [9:0] ax,bx,box_x; wire [8:0] ay,by,box_y; wire door; wire [2:0] state; wire [6:0] seconds; wire [1:0] selected,motion_a,motion_b; wire anim_frame,face_a,face_b;
 game g(clk,reset,tick,keys,restart,ax,bx,box_x,ay,by,box_y,door,state,seconds,selected,anim_frame,motion_a,motion_b,face_a,face_b);
 reg [9:0] px=0; reg [9:0] py=0; wire [23:0] rgb;
 render r(px,py,ax,bx,box_x,ay,by,box_y,door,state,seconds,1'b0,selected,motion_a,motion_b,anim_frame,face_a,face_b,rgb);
 task frame(input [9:0] k); begin keys=k; @(negedge clk); tick=1; @(negedge clk); tick=0; repeat(26) @(negedge clk); end endtask
 task automatic capture(input string name);
  integer fd,xx,yy;
  begin
   fd=$fopen(name,"w");
   for(yy=0;yy<480;yy=yy+1) begin
    for(xx=0;xx<640;xx=xx+1) begin px=xx; py=yy; #1; if (^rgb===1'bx) $fwrite(fd,"000000"); else $fwrite(fd,"%06h",rgb); end
    $fdisplay(fd,"");
   end
   $fclose(fd);
  end
 endtask
 task check(input bit ok,input string msg); if(!ok) $fatal(1,"%s x=%0d,%0d b=%0d,%0d state=%0d",msg,ax,ay,bx,by,state); endtask
 initial begin
  repeat(4) @(negedge clk); reset=0; px=414; py=186; #1; check(state==0,"menu");
  capture("menu.hex");
  keys[6]=1; repeat(2) @(negedge clk); keys=0; repeat(2) @(negedge clk);
  keys[9]=1; repeat(2) @(negedge clk); keys=0; repeat(2) @(negedge clk); check(state==1,"level one");
  capture("ready.hex");
  frame(10'b10); check(state==2 && ax==51,"movement");
  capture("level1.hex"); px=10; py=100; #1; 
  frame(10'b10); frame(10'b10); check(ax>51,"walking");
  g.a.x=448; g.a.y=432; g.crate.x=352; #1; check(!door,"player cannot latch plate");
  g.a.x=51; g.a.y=432; #1;
  g.crate.x=456; #1; check(door,"box pressure");
  g.a.x=576; g.a.y=240; g.b.x=592; g.b.y=240; g.a.phase=24; g.b.phase=24; #1; frame(0); check(state==4,"upper terrace win");
  restart=1; repeat(2) @(negedge clk); restart=0; repeat(2) @(negedge clk); check(state==0,"restart menu");
  $display("LEVEL1_ROUTE_PASS"); $display("TEST_PASS"); $finish;
 end
endmodule


