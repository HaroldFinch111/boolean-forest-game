`timescale 1ns/1ps
// The full route uses only PS/2 make/break frames and board buttons.
// Directed boundary tests run separately, after returning to the menu.
module tb_level2;
    reg clk=0, reset=1,tick=0,restart=0,psclk=1,dat=1;
    reg [9:0] px=0,py=0;
    wire valid,err;
    wire [7:0] code;
    wire [9:0] keys;
    wire [6:0] seconds;
    wire [23:0] rgb;
    always #20 clk=!clk;
    ps2_rx rx(clk,reset || restart,psclk,dat,code,valid,err);
    key_map km(clk,reset || restart,valid,err,code,keys);
    game_scene d(clk,reset,tick,keys,restart,1'b0,px,py,seconds,rgb);
    wire [9:0] ax=d.l2.ax,bx=d.l2.bx;
    wire [8:0] ay=d.l2.ay,by=d.l2.by;
    wire [2:0] st=d.local_state;
    integer frames=0;
    reg routing=0;
    task check(input logic ok,input string msg);
        if(ok!==1'b1) $fatal(1,"%s frame=%0d A=%0d,%0d B=%0d,%0d lifts=%0d,%0d state=%0d crate=%0d,%0d",
            msg,frames,ax,ay,bx,by,d.l2.gold_y,d.l2.violet_y,st,d.l2.box_x,d.l2.box_y);
    endtask
    task send(input [7:0] c);
        reg [10:0] bits;
        integer n;
        begin
            bits={1'b1,~^c,c,1'b0};
            for(n=0;n<11;n=n+1) begin
                dat=bits[n]; repeat(12) @(negedge clk); psclk=0;
                repeat(12) @(negedge clk); psclk=1;
            end
            repeat(14) @(negedge clk);
        end
    endtask
    task setkeys(input [9:0] k);
        integer n; reg [7:0] c;
        begin
            for(n=0;n<10;n=n+1) if(keys[n]!=k[n]) begin
                case(n)
                0:c='h1c;1:c='h23;2:c='h1d;3:c='h6b;4:c='h74;5:c='h75;
                6:c='h16;7:c='h1e;8:c='h26;default:c='h5a;
                endcase
                if(n>=3 && n<=5) send('he0);
                if(!k[n]) send('hf0);
                send(c);
            end
            check(keys==k,"serial keyboard");
        end
    endtask
    task press(input [9:0] k); begin setkeys(k); setkeys(0); end endtask
    task btn; begin restart=1; repeat(4) @(negedge clk); restart=0; repeat(4) @(negedge clk); end endtask
    task runf(input [9:0] k,input integer count);
        integer j;
        begin
            setkeys(k);
            for(j=0;j<count;j=j+1) begin
                tick=1; @(negedge clk); tick=0; repeat(32) @(negedge clk); frames=frames+1;
                check(d.l2.phase==0,"frame complete");
                if(routing) begin
                    check(st==2 || st==4,"route death/timeout");
                    check(!d.l2.rock(ax,ay,16,16) && !d.l2.rock(bx,by,16,16),"terrain penetration");
                    check(!d.l2.rect(ax,ay,16,16,bx,by,bx+16,by+16),"overlap");
                end
            end
        end
    endtask
    task capture(input string name);
        integer fd,xx,yy;
        begin
            if($test$plusargs("preview")) begin
                fd=$fopen(name,"w");
                for(yy=0;yy<480;yy=yy+1) begin
                    for(xx=0;xx<640;xx=xx+1) begin
                        px=xx; py=yy; #1;
                        if(^rgb===1'bx) $fatal(1,"unknown pixel");
                        $fwrite(fd,"%06h",rgb);
                    end
                    $fdisplay(fd,"");
                end
                $fclose(fd); @(negedge clk);
            end
        end
    endtask
    task walk(input bit blue,input integer target);
        integer diff;
        begin
            diff=target-(blue ? bx : ax);
            if(diff>0) runf(blue ? 16 : 2,(diff+1)/2);
            else runf(blue ? 8 : 1,(1-diff)/2);
            diff=target-(blue ? bx : ax);
            check(diff>=-2 && diff<=2,$sformatf("walk to %0d",target));
        end
    endtask
    task gold(input bit blue);
        integer n; reg was_up;
        begin
            was_up=d.l2.lever_up;
            if(was_up) begin
                // Pull down, leave the lever zone to re-arm it, then pull up.
                walk(blue,160); runf(0,2); walk(blue,110);
                for(n=0;n<330 && d.l2.gold_y!=392;n=n+1) runf(0,1);
                check(!d.l2.lever_up && d.l2.gold_y==392,"yellow down stop");
                walk(blue,160); runf(0,2); walk(blue,80);
            end else begin
                // Pull once to raise. The lift stops at its upper endpoint.
                walk(blue,160); runf(0,2); walk(blue,80);
            end
            for(n=0;n<330 && d.l2.gold_y!=280;n=n+1) runf(0,1);
            check(d.l2.lever_up && d.l2.gold_y<392,"yellow lift moved up");
        end
    endtask
    task lower(input bit blue);
        begin
            walk(blue,blue ? 239 : 371);
            runf(blue ? 48 : 6,1);
            walk(blue,547);
            runf(blue ? 32 : 4,1); runf(0,12);
            walk(blue,421); runf(0,4);
            check((blue ? by : ay)==376,"return ledge");
            runf(blue ? 40 : 5,1); runf(blue ? 8 : 1,50); runf(0,5);
            check((blue ? by : ay)>=375 && (blue ? by : ay)<=376,"poison jump");
            gold(blue);
        end
    endtask
    task upper(input bit blue);
        reg [5:0] jump_left, jump_right, jump;
        begin
            jump_left=blue ? 40 : 5; jump_right=blue ? 48 : 6; jump=blue ? 32 : 4;
            walk(blue,435); runf(jump_left,1); walk(blue,400); runf(0,13);
            check((blue ? by : ay)==136,"crate shelf");
            walk(blue,389); runf(jump,1); runf(0,3);
            walk(blue,312); runf(0,18);
            walk(blue,116); runf(jump,1); runf(0,13);
            walk(blue,151); runf(0,22);
            check((blue ? by : ay)==78,"exit ledge");
            runf(jump_right,1); runf(blue ? 16 : 2,30); walk(blue,480); walk(blue,blue ? 580 : 508);
        end
    endtask
    integer elapsed_before;
    reg [255:0] frozen;
    function [255:0] sample;
        sample={ax,ay,bx,by,d.l2.gold_y,d.l2.violet_y,d.l2.box_x,d.l2.box_y,
                d.l2.gems,d.l2.running,d.l2.anim,d.l2.vy[0],d.l2.vy[1],seconds};
    endfunction
    task place_pair(input integer x0,y0,x1,y1);
        integer j;
        begin
            d.l2.x[0]=x0; d.l2.x[1]=x1; d.l2.y[0]=y0; d.l2.y[1]=y1;
            for(j=0;j<2;j=j+1) begin
                d.l2.vy[j]=0; d.l2.frac[j]=0; d.l2.grace[j]=0; d.l2.buffer_count[j]=0;
            end
            d.l2.grounded=3;
        end
    endtask
    initial begin
        repeat(5) @(negedge clk); reset=0;
        press(128); press(512); check(d.active && st==1,"select level two");
        routing=0; runf(2,1); capture("level2.hex");
        lower(0); walk(0,252);
        lower(1);
        // Blue crosses red before red moves onto the lower switch.
        walk(1,205); runf(48,1); runf(16,35); walk(1,578);
        walk(0,180); runf(0,55); capture("level2_lift.hex"); runf(0,65);
        check(by==152 && d.l2.violet_y==168,"first violet rider");
        walk(1,456); walk(0,513); runf(0,16); walk(0,578); runf(0,5);
        check(d.l2.violet_y==280 && ay==264,"violet return");
        walk(1,493); runf(0,115);
        check(ay==152 && d.l2.violet_y==168,"other rider");
        walk(0,524);
        upper(1); check(st==2 && d.l2.blue_ok,"single visitor waits");
        upper(0); check(st==4 && d.l2.red_ok && d.l2.blue_ok,"dual doors");
        capture("level2_win.hex"); routing=0;
        $display("LEVEL2_KEYBOARD_ROUTE_PASS");
        $display("Route frames %0d, remaining %0d",frames,seconds);
        setkeys(0); btn; check(!d.active && d.state==0,"win to menu");
        // Deposits below isolate faults and rare edge cases. No route deposits.
        press(128); press(512); runf(2,1);
        place_pair(272,448,404,448); runf(0,2);
        check(st==2 && ay==448 && by==448 && d.l2.gems==9,"matching pools and gems");
        place_pair(400,448,210,264); d.l2.box_x=490; d.l2.box_y=144;
        d.l2.running=1; d.l2.lever_up=1; d.l2.gold_y=320; d.l2.violet_y=214;
        runf(0,1);
        check(st==3 && ax==44 && ay==448 && bx==210 && by==264 && d.l2.gems==9,"red in water");
        check(d.l2.running && d.l2.box_x==490 && d.l2.gold_y==319 &&
              d.l2.violet_y==213,"death keeps world");
        elapsed_before=d.l2.elapsed; runf(0,29);
        check(st==3 && d.l2.elapsed!=elapsed_before && d.l2.gold_y==319 && d.l2.violet_y==213,"death timer only");
        runf(0,1); check(st==2,"death delay 30");
        place_pair(210,264,272,448); runf(0,1);
        check(st==3 && bx==44 && by==412 && ax==210 && ay==264 && d.l2.gems==9,"blue in fire");
        runf(0,30); place_pair(365,376,390,376); runf(0,1);
        check(st==3 && ay==448 && by==412 && ax==44 && bx==44,"poison both");
        runf(0,31); check(st==2 && ay==448 && by==412,"safe spawns");
        btn; check(st==1 && d.l2.gems==0 && !d.l2.running && d.l2.box_x==362 && seconds==90,"full restart");
        runf(1,1); place_pair(380,264,124,264); runf(0,1);
        check(!d.l2.gems,"wrong color gem");
        place_pair(124,264,380,264); runf(0,1);
        check(d.l2.gems==18,"middle gems");
        place_pair(190,62,34,98); runf(0,1);
        place_pair(190,62,383,78); runf(0,1);
        check(d.l2.gems==118,"upper gems");
        place_pair(574,78,520,78); runf(0,1);
        check(st==2 && !d.l2.red_ok && !d.l2.blue_ok,"swapped doors");
        place_pair(155,376,577,264); d.l2.lever_up=0; d.l2.lever_fired=0; d.l2.running=0; d.l2.gold_y=392; runf(0,60);
        check(d.l2.running && d.l2.lever_up && d.l2.gold_y<392,"lever hold");
        walk(0,204); walk(0,155); runf(0,2);
        check(!d.l2.running && !d.l2.lever_up && d.l2.gold_y<360,"lever reentry reverses once");
        press(512); check(st==7,"pause");
        elapsed_before=d.l2.elapsed; frozen=sample(); runf(6,90);
        check(st==7 && frozen===sample() && elapsed_before==d.l2.elapsed,"manual freeze");
        press(512); runf(0,1); check(st==2 && d.l2.elapsed!=elapsed_before,"resume");
        btn; runf(2,1);
        // Passenger catches, underside obstruction and head-on edge pinch.
        place_pair(180,264,575,264); runf(0,112);
        check(by==152 && d.l2.violet_y==168,"lift rise");
        place_pair(547,152,575,152); runf(0,112);
        check(ay==264 && by==264 && d.l2.violet_y==280,"two passengers descend");
        place_pair(204,264,579,264); d.l2.violet_y=256;
        runf(0,8); check(d.l2.violet_y==256 && by==264,"no crush from above");
        walk(1,519); runf(0,30); check(d.l2.violet_y==280,"lift recovers");
        place_pair(535,180,180,264); d.l2.violet_y=196;
        runf(0,5); check(d.l2.violet_y==196 && ay==180,"rider ceiling pinch");
        walk(0,566); runf(0,40); check(d.l2.violet_y==168 && ay==152,"free after pinch");
        place_pair(50,376,50,360); d.l2.running=1; d.l2.lever_up=1; runf(0,112);
        check(ay==264 && by==248,"yellow stack carry");
        runf(0,152); check(ay==264 && by==248,"yellow holds at upper endpoint");
        // Lever must be left and re-entered to command the return trip.
        place_pair(155,376,50,360); d.l2.lever_up=1; d.l2.running=1; d.l2.lever_fired=0;
        runf(0,2); runf(0,180);
        check(!d.l2.lever_up && d.l2.gold_y<392,"lever commanded return");
        btn; runf(2,1);
        place_pair(50,376,50,360); runf(32,1); runf(0,20);
        check(by>264 && d.l2.gold_y==392,"stack cannot skip yellow");
        place_pair(571,264,571,248); runf(32,1); runf(0,20);
        check(by>152 && d.l2.violet_y==280,"stack cannot skip purple");
        place_pair(50,376,200,264); runf(4,1); runf(0,20);
        check(ay>264,"solo yellow bypass");
        place_pair(571,264,230,264); runf(4,1); runf(0,20);
        check(ay>152,"solo purple bypass");
        place_pair(344,136,80,152); runf(2,68); runf(0,12);
        check(d.l2.box_x==496 && d.l2.box_y==144 && d.l2.pad2 && d.l2.violet_y<280,"push, drop, plate, stop");
        place_pair(498,128,80,152); runf(0,4);
        check(ay==128 && d.l2.grounded[0],"stand on crate");
        place_pair(520,152,80,152); runf(1,18);
        place_pair(530,152,80,152); runf(0,1);
        check(d.l2.box_x<464 && !d.l2.pad2,"recover crate from stop");
        place_pair(450,152,80,152); d.l2.box_x=430; d.l2.box_y=128;
        runf(0,1); check(d.l2.box_y==128,"edge support");
        place_pair(370,136,80,152); d.l2.box_x=362; d.l2.box_y=128;
        runf(0,1);
        check(!d.l2.rect(ax,ay,16,16,d.l2.box_x,d.l2.box_y,d.l2.box_x+24,d.l2.box_y+24),
              "overlap escape");
        place_pair(440,152,80,152); d.l2.box_x=434; runf(0,4);
        check(d.l2.box_y==128 && ay==152,"crate does not crush");
        place_pair(280,152,80,152); d.l2.box_x=300; d.l2.box_y=144;
        runf(2,90); check(d.l2.box_x==496,"crate slides across upper edge");
        walk(0,475); runf(0,10); check(d.l2.box_y==144,"fall resumes");
        d.l2.box_x=400; d.l2.box_y=440; runf(0,1);
        check(d.l2.box_x==362 && d.l2.box_y==128,"liquid reset");
        d.l2.box_x=700; runf(0,1); check(d.l2.box_x==362,"boundary reset");
        place_pair(210,432,80,152); d.l2.vy[0]=2048; runf(0,2);
        check(ay==448,"terminal speed landing");
        place_pair(400,440,80,152); d.l2.vy[0]=2048; runf(0,1);
        check(st==3 && ay==448 && ax==44,"terminal speed hazard");
        $display("LEVEL2_MECHANISMS_PASS");
        btn; runf(2,1); place_pair(272,448,404,448);
        runf(0,5357); check(st==2 && seconds==1 && d.l2.gems==9,"before timeout");
        runf(0,1); check(st==5 && seconds==0 && !d.l2.gems,"90 seconds");
        btn; check(!d.active && d.state==0 && d.selected==0,"lost to menu");
        press(64); press(512); check(!d.active && d.state==1 && d.level_id==1,"level one");
        runf(2,1); check(d.ax==51 && d.state==2,"original first move");
        btn; check(d.state==1 && d.ax==48,"level one restart");
        reset=1; repeat(4) @(negedge clk); reset=0;
        press(256); press(512); check(!d.active && d.state==1 && d.level_id==3,"level three");
        runf(2,1); check(d.ax==51 && d.state==2,"third first move");
        btn; check(d.state==1 && d.ax==48,"level three restart");
        $display("LEVEL2_TIMEOUT_PASS");
        $display("TEST_PASS"); $finish;
    end
endmodule
