`timescale 1ns/1ps
module tb_resize;
    reg clk=0,reset=1,step=0;
    reg [2:0] aa=0,bb=0;
    reg [8:0] lift_y=448;
    reg lift_moving=0,lift_up=0;
    wire [9:0] ax,bx;
    wire [8:0] ay,by;
    wire [4:0] sa,sb;
    wire ga,gb,ea,eb,done,face_a,face_b,lift_safe;
    wire [1:0] ma,mb;
    level3_physics d(clk,reset,step,aa,bb,lift_y,lift_moving,lift_up,
        ax,bx,ay,by,sa,sb,ga,gb,ea,eb,done,face_a,face_b,ma,mb,lift_safe);
    always #20 clk=!clk;
    always @(posedge clk) if(step && lift_moving)
        lift_y<=lift_up ? lift_y-1'b1 : lift_y+1'b1;
    task check(input bit ok,input string msg);
        if(!ok) $fatal(1,"%s A=%0d,%0d,%0d B=%0d,%0d,%0d",msg,ax,ay,sa,bx,by,sb);
    endtask
    task frame(input [2:0] a,b);
        integer old_a,old_b;
        begin
            wait(d.phase==0); @(negedge clk); old_a=sa; old_b=sb; aa=a; bb=b; step=1;
            @(negedge clk); step=0; wait(d.phase==0); @(negedge clk);
            check(!d.blocked(ax,ay,16+sa,16+sa,lift_y),"A terrain invariant");
            check(!d.blocked(bx,by,16+sb,16+sb,lift_y),"B terrain invariant");
            check(!d.overlap(ax,ay,16+sa,16+sa,bx,by,16+sb,16+sb),"player separation invariant");
            check(^{ax,ay,bx,by,sa,sb}!==1'bx,"known state");
            check(sa<=16 && sb<=16 && !sa[0] && !sb[0],"square sizes in range");
            check($signed({1'b0,sa})-old_a<=2 && old_a-$signed({1'b0,sa})<=2 &&
                  $signed({1'b0,sb})-old_b<=2 && old_b-$signed({1'b0,sb})<=2,"gradual step limit");
        end
    endtask
    task init;
        begin lift_moving=0; lift_up=0; lift_y=448; reset=1; aa=0; bb=0;
            repeat(3) @(negedge clk); reset=0; @(negedge clk); end
    endtask
    integer i,normal_peak,intermediates;
    reg [31:0] random_state=32'h31ac57e9;
    initial begin
        init; d.ax=232; d.ay=432; d.bx=232; d.by=416; intermediates=0;
        for(i=0;i<27;i=i+1) begin
            frame(0,0);
            check(ax+(16+sa)/2==240 && ay+16+sa==448,"growth center and feet anchors");
            check(by+16==ay && bx==232,"growth carries head rider at every step");
            if(sa>0 && sa<16) intermediates=intermediates+1;
        end
        check(sa==16 && !sb && ax==224 && ay==416 && by==400 && intermediates>=7,"gradual full growth with rider");
        repeat(120) frame(0,0);
        check(sa==16 && ax==224 && ay==416 && by==400,"held plus never oscillates");
        init; d.bx=232; d.by=432; d.ax=232; d.ay=416;
        repeat(27) frame(0,0);
        check(sb==16 && !sa && bx==224 && by==416 && ay==400,"blue gradual growth with red rider");
        init; d.size_a=16; d.target_a=1; d.ax=160; d.ay=416; d.bx=168; d.by=400;
        repeat(27) begin
            frame(0,0);
            check(ax+(16+sa)/2==176 && ay+16+sa==448 && by+16==ay,"shrink carries rider and preserves anchors");
        end
        check(!sa && ax==168 && ay==432 && by==416,"minus completes gradual shrink");
        repeat(90) frame(0,0); check(!sa && ay==432,"held minus stable");
        // A blocked target retries safely without a second contact.
        init; d.ax=232; d.bx=248;
        repeat(12) frame(0,0); check(!sa,"side body blocks expansion");
        repeat(12) frame(0,2); repeat(27) frame(0,0);
        check(sa==16,"blocked growth resumes after teammate leaves");
        init; d.ax=32; d.target_a=1;
        repeat(27) frame(0,0); check(!sa,"left boundary pauses growth");
        repeat(6) frame(2,0); repeat(27) frame(0,0); check(sa==16,"boundary release resumes target");
        init; d.ax=224; d.bx=240;
        repeat(30) frame(0,0); check(!sa && !sb,"simultaneous adjacent growth remains safe");
        init; d.ax=232; d.ay=380; d.va=-1024;
        frame(0,0); check(!sa && !d.target_a,"airborne player cannot press plus");
        // Leaving during the transition retains the selected target.
        init; d.ax=232;
        repeat(7) frame(0,0); check(sa>0 && sa<16,"intermediate size reached");
        repeat(18) frame(2,0); frame(4,0);
        check(sa==16 && ay<416,"growth completes off plate and can jump");
        repeat(50) frame(2,0); check(sa==16 && ay==416,"large body lands without sinking");
        // Opposite contact reverses an incomplete transition.
        init; d.ax=232; repeat(10) frame(0,0);
        check(sa>0 && sa<16,"partial growth before reversal");
        d.ax=176-(16+sa)/2; repeat(27) frame(0,0);
        check(!sa && !d.target_a,"minus reverses partial enlargement");
        init; d.size_a=16; d.target_a=1; d.ax=320; d.ay=416;
        frame(4,0); repeat(20) frame(0,0);
        check(sa==16 && ay>=360,"large head cannot tunnel through underside");
        init; d.ax=200; d.ay=432; d.bx=200; d.by=416;
        normal_peak=416; frame(0,6);
        repeat(35) begin frame(0,2); if(by<normal_peak) normal_peak=by; end
        check(!sa && normal_peak+16>344 && by>328,"normal stack cannot reach high ledge");
        init; lift_y=376; d.ax=472; d.ay=360; lift_up=1;
        #1; check(!lift_safe,"lift detects trapped head at ledge edge");
        lift_y=416; lift_up=0; d.ax=500; d.ay=424;
        #1; check(!lift_safe,"returning lift cannot crush player underneath");
        init; d.ax=500; d.ay=432; d.bx=400; d.by=328;
        lift_moving=1; lift_up=1; repeat(104) frame(0,0);
        check(lift_y==344 && ay==328,"lift up carries passenger 104 pixels");
        lift_up=0; repeat(104) frame(0,0); lift_moving=0;
        check(lift_y==448 && ay==432,"lift return carries passenger 104 pixels");
        init; d.size_a=16; d.target_a=1; d.ax=500; d.ay=416; d.bx=400; d.by=328;
        lift_moving=1; lift_up=1; repeat(6) frame(2,0); lift_moving=0;
        check(ax==518 && ay==410,"large passenger walks while lift rises");
        // Each color owns its own door. A shared or swapped bay cannot win.
        init; d.ax=552; d.ay=328; d.bx=584; d.by=328; #1;
        check(ea && eb,"two correct doors ready");
        d.bx=544; #1; check(!eb,"blue cannot use red door");
        d.ax=584; #1; check(!ea,"red cannot use blue door");
        d.size_a=16; d.target_a=1; d.ax=544; d.ay=312;
        d.size_b=16; d.target_b=1; d.bx=576; d.by=312; #1;
        check(ea && eb,"both doors accept full-size bodies");
        d.ax=541; #1; check(ea && eb,"large player need not align pixel-perfectly with door edges");
        init;
        for(i=0;i<3000;i=i+1) begin
            random_state=random_state ^ (random_state<<13);
            random_state=random_state ^ (random_state>>17);
            random_state=random_state ^ (random_state<<5);
            frame(random_state[2:0],random_state[5:3]);
        end
        init; check(!sa && !sb && ax==48 && bx==80,"reset restores sizes and positions");
        $display("RESIZE_REGRESSION_PASS"); $finish;
    end
    initial begin #20000000; $fatal(1,"resize watchdog"); end
endmodule
