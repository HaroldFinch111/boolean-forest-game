`timescale 1ns/1ps
module tb_game;
 reg clk=0,reset=1,tick=0,restart=0; reg [9:0] keys=0;
 always #20 clk=!clk;
 wire [9:0] ax,bx,box_x; wire [8:0] ay,by,box_y; wire door; wire [2:0] state; wire [6:0] seconds; wire [1:0] selected,motion_a,motion_b,level_id; wire anim_frame,face_a,face_b,lift_moving,lift_up; wire [4:0] size_a,size_b; wire [8:0] lift_y;
 game g(clk,reset,tick,keys,restart,ax,bx,box_x,ay,by,box_y,door,state,seconds,selected,anim_frame,motion_a,motion_b,face_a,face_b,level_id,size_a,size_b,lift_y,lift_moving,lift_up);
 reg [9:0] px=0; reg [9:0] py=0; wire [23:0] rgb;
 render r(px,py,ax,bx,box_x,ay,by,box_y,door,state,seconds,1'b0,selected,motion_a,motion_b,anim_frame,face_a,face_b,level_id,size_a,size_b,lift_y,rgb);
 task frame(input [9:0] k); begin
  keys=k; wait((level_id==1 ? g.a.level1.phase==0 && g.b.level1.phase==0 : g.l3.phase==0));
  @(negedge clk); tick=1; @(negedge clk); tick=0;
  wait((level_id==1 ? g.a.level1.phase==0 && g.b.level1.phase==0 : g.l3.phase==0)); repeat(2) @(negedge clk);
  if(level_id==3 && (state==1 || state==2)) begin
   check(!g.l3.blocked(ax,ay,16+size_a,16+size_a,lift_y),"A stays outside terrain");
   check(!g.l3.blocked(bx,by,16+size_b,16+size_b,lift_y),"B stays outside terrain");
   check(!g.l3.overlap(ax,ay,16+size_a,16+size_a,bx,by,16+size_b,16+size_b),"players stay disjoint");
  end
 end endtask
 task automatic capture(input string name);
  integer fd,xx,yy;
  begin
   fd=$fopen(name,"w");
   for(yy=0;yy<480;yy=yy+1) begin
    for(xx=0;xx<640;xx=xx+1) begin px=xx; py=yy; #1; if (^rgb===1'bx) $fatal(1,"unknown preview pixel %0d,%0d",xx,yy); else $fwrite(fd,"%06h",rgb); end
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
  // A jump tap entirely between frame ticks must be retained exactly once.
  keys=4; repeat(3) @(negedge clk); keys=0; repeat(3) @(negedge clk);
  frame(0); check(state==2 && ay<432,"short jump tap retained between frames");
  repeat(60) frame(0); check(ay==432 && !g.pending_jump,"short tap consumed once");
  // Held jump and typematic makes must not bounce automatically on landing.
  frame(4); repeat(60) frame(4); check(ay==432,"held jump does not auto-repeat");
  frame(0);
  restart=1; repeat(2) @(negedge clk); restart=0; repeat(3) @(negedge clk);
  frame(10'b10); check(state==2 && ax==51,"movement");
  capture("level1.hex"); px=10; py=100; #1; 
  frame(10'b10); frame(10'b10); check(ax>51,"walking");
  // Complete the original route using only keys, with no internal deposits.
  repeat(39) frame(10'b010000);
  frame(10'b110000); repeat(39) frame(10'b010000);
  check(bx>256 && state==2,"blue clears original spike");
  repeat(80) frame(10'b010000);
  check(box_x==456 && door,"blue pushes crate onto original pressure plate");
  frame(10'b110000); repeat(59) frame(10'b010000); frame(0);
  check(bx>=576 && by==432,"blue passes original wall to exit");
  capture("level1_wall_open.hex");
  repeat(47) frame(10'b000010);
  frame(10'b000110); repeat(39) frame(10'b000010);
  repeat(40) frame(10'b000010);
  frame(10'b000110); repeat(54) frame(10'b000010);
  check(state==4,"original route completed with keyboard inputs only");
  $display("LEVEL1_KEYBOARD_ROUTE_PASS");
  restart=1; repeat(2) @(negedge clk); restart=0; repeat(2) @(negedge clk);
  keys[9]=1; repeat(2) @(negedge clk); keys=0; repeat(2) @(negedge clk);
  frame(10'b10);
  // Restored level 1 map, real pressure inputs and floor-level exit.
  check(g.a.level1.c0!=6,"spawn outside exit");
  g.a.level1.x=448; g.a.level1.y=432; g.crate.x=352; #1;
  check(door,"original player pressure opens wall");
  g.a.level1.x=51; #1; check(!door,"pressure release closes wall");
  g.crate.x=456; #1; check(door,"original box pressure opens wall");
  g.a.level1.x=576; g.a.level1.y=432; g.b.level1.x=600; g.b.level1.y=432;
  g.a.level1.phase=24; g.b.level1.phase=24;
  @(posedge clk); #1; check(state==4,"original floor exit win");
  restart=1; repeat(2) @(negedge clk); restart=0; repeat(2) @(negedge clk); check(state==0,"restart menu");
  keys[8]=1; repeat(2) @(negedge clk); keys=0; repeat(2) @(negedge clk);
  keys[9]=1; repeat(2) @(negedge clk); keys=0; repeat(2) @(negedge clk);
  check(state==1 && level_id==3,"level three selectable");
  keys=32; repeat(3) @(negedge clk); keys=0; repeat(3) @(negedge clk);
  frame(0); check(by<432,"blue short jump tap retained in level three");
  repeat(60) frame(0); check(by==432,"blue short tap consumed once");
  restart=1; repeat(2) @(negedge clk); restart=0; repeat(3) @(negedge clk);
  frame(10'b1); px=10; py=100; #1; capture("level3.hex");

  // End-to-end level 3 route. Only keys are driven from the default spawn.
  repeat(40) frame(10'b010000);
  frame(10'b110000); repeat(21) frame(10'b010000); repeat(25) frame(0); // Jump over +.
  repeat(55) frame(10'b000010); // A stops just left of the + plate.
  $display("ROUTE setup A=%0d,%0d B=%0d,%0d",ax,ay,bx,by);
  frame(10'b101000); repeat(17) frame(10'b001000); repeat(28) frame(0);
  check(by+16==ay,"blue lands on red before resizing");
  repeat(2) frame(10'b000010); repeat(10) frame(0);
  check(size_a>0 && size_a<16,"growth has intermediate sizes");
  capture("level3_scaling.hex");
  repeat(20) frame(0);
  check(size_a==16 && !size_b && ay==416 && by==400,"plus doubles both dimensions and raises rider");
  capture("level3_grown.hex");
  frame(10'b110000); repeat(51) frame(10'b010000); repeat(10) frame(0);
  check(by==328 && bx>=360 && bx<385,"blue reaches high ledge after growth");
  repeat(16) frame(10'b000001); repeat(26) frame(0);
  check(!size_a && ay==432,"minus restores size");
  frame(10'b000110); repeat(33) frame(10'b000010); repeat(12) frame(0);
  repeat(76) frame(10'b000010); frame(0);
  $display("ROUTE boarding A=%0d,%0d B=%0d,%0d lift=%0d",ax,ay,bx,by,lift_y);
  check(ay==432 && ax>=480 && ax+16<=544,"red boards bottom elevator");
  repeat(12) frame(10'b010000); repeat(112) frame(0);
  check(lift_y==344 && ay==328,"upper teammate raises elevator passenger");
  capture("level3_lift.hex");
  repeat(18) frame(10'b000010);
  repeat(20) frame(10'b010000);
  frame(10'b110000); repeat(36) frame(10'b010000); repeat(30) frame(0); repeat(6) frame(10'b010000);
  check(state==4,"level three key-only cooperative route wins");
  $display("LEVEL3_KEYBOARD_ROUTE_PASS");
  restart=1; repeat(2) @(negedge clk); restart=0; repeat(2) @(negedge clk);
  check(state==0 && !size_a && !size_b && lift_y==448,"win restart resets size and lift");
  $display("LEVEL3_ROUTE_PASS"); $display("LEVEL1_ROUTE_PASS"); $display("TEST_PASS"); $finish;
 end
 initial begin #20000000; $fatal(1,"simulation watchdog"); end
endmodule
