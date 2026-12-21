`timescale 1ns/1ps
module tb_feel;
    reg clk=0,reset=1,step=0;
    reg [2:0] action=0;
    wire [9:0] x,ax,bx; wire [8:0] y,ay,by;
    wire grounded,hit,exit1,done,pl,pr,face,walking,jumping,falling;
    player_phys_level1 p(clk,reset,step,1'b0,action,10'd600,9'd432,10'd352,9'd424,
        x,y,grounded,hit,exit1,done,pl,pr,face,walking,jumping,falling);
    wire [4:0] sa,sb; wire ga,gb,ea,eb,done3,fa,fb,safe; wire [1:0] ma,mb;
    level3_physics q(clk,reset,step,action,3'd0,9'd448,1'b0,1'b0,
        ax,bx,ay,by,sa,sb,ga,gb,ea,eb,done3,fa,fb,ma,mb,safe);
    always #20 clk=!clk;
    task check(input bit ok,input string msg); if(!ok) $fatal(1,"%s L1=%0d,%0d L3=%0d,%0d",msg,x,y,ax,ay); endtask
    task frame(input [2:0] a);
        begin
            wait(p.phase==0 && q.phase==0); @(negedge clk); action=a; step=1;
            @(negedge clk); step=0; wait(p.phase==0 && q.phase==0); @(negedge clk);
        end
    endtask
    task init;
        begin
            reset=1; action=0; repeat(3) @(negedge clk); reset=0; @(negedge clk);
            q.bx=580; q.by=432;
        end
    endtask
    integer i,oldx,oldax;
    initial begin
        init; frame(2); check(x==51 && ax==51,"right moves three pixels immediately");
        frame(0); check(x==51 && ax==51,"release stops immediately");
        frame(1); check(x==48 && ax==48,"direction reverses next frame");
        frame(3); check(x==48 && ax==48,"opposed directions cancel");
        frame(4); check(y<432 && ay<432,"ground jump launches in both levels");
        frame(0); oldx=y; oldax=ay; frame(4);
        check(p.jump_buffer!=0 && q.buffer_a!=0 && p.vy>-2048 && q.va>-2048,"air jump is buffered without double jump");
        repeat(60) frame(0); check(y==432 && ay==432,"expired airborne press does not repeat after landing");
        // Place both bodies just above the floor, falling, with a new jump edge.
        init; p.y=427; p.vy=1024; q.ay=427; q.va=1024;
        frame(4); check(p.jump_buffer!=0 && q.buffer_a!=0,"early jump buffered before landing");
        frame(0); frame(0); check(y<432 && ay<432 && p.vy<0 && q.va<0,"buffer launches after landing");
        // Save support, then model walking just off a ledge without teleporting velocity.
        init; frame(0); p.y=410; q.ay=410;
        repeat(3) frame(0); frame(4);
        check(p.vy<0 && q.va<0,"four-frame coyote jump accepted");
        init; frame(0); p.y=400; q.ay=400;
        repeat(5) frame(0); frame(4);
        check(p.vy>=0 && q.va>=0,"late airborne jump rejected");
        $display("FEEL_REGRESSION_PASS"); $finish;
    end
    initial begin #20000000; $fatal(1,"feel watchdog"); end
endmodule
