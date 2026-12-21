`timescale 1ns/1ps
module tb_controls;
    reg clk=0,reset=1,psclk=1,psdat=1;
    always #20 clk=!clk;
    wire [7:0] code; wire valid,error; wire [9:0] keys;
    ps2_rx rx(clk,reset,psclk,psdat,code,valid,error);
    key_map km(clk,reset,valid,error,code,keys);
    integer errors=0;
    always @(posedge clk) if(error) errors=errors+1;
    task check(input bit ok,input string msg); if(!ok) $fatal(1,"%s keys=%b",msg,keys); endtask
    task sendbit(input bit b);
        begin psdat=b; #30000; psclk=0; #30000; psclk=1; end
    endtask
    task sendcode(input [7:0] b,input bit bad);
        integer i;
        begin
            sendbit(0);
            for(i=0;i<8;i=i+1) sendbit(b[i]);
            sendbit((~^b)^bad); sendbit(1); psdat=1; #30000;
        end
    endtask
    task make_ext(input [7:0] b); begin sendcode(8'he0,0); sendcode(b,0); end endtask
    task break_ext(input [7:0] b); begin sendcode(8'he0,0); sendcode(8'hf0,0); sendcode(b,0); end endtask
    task release_key(input [7:0] b); begin sendcode(8'hf0,0); sendcode(b,0); end endtask
    initial begin
        repeat(4) @(negedge clk); reset=0; #1000;
        sendcode(8'h1c,0); sendcode(8'h1d,0); make_ext(8'h6b); make_ext(8'h75);
        check(keys==10'b0000101101,"simultaneous A W Left Up");
        make_ext(8'h75); check(keys==10'b0000101101,"typematic preserves held Up");
        break_ext(8'h75); check(keys==10'b0000001101,"E0 F0 Up releases only Up");
        release_key(8'h1d); break_ext(8'h6b); release_key(8'h1c); check(keys==0,"independent mixed releases");
        sendcode(8'h23,0); make_ext(8'h74); check(keys==18,"D and Right together");
        release_key(8'h23); check(keys==16,"releasing D keeps Right");
        break_ext(8'h74); check(keys==0,"Right released");
        sendcode(8'h3b,0); sendcode(8'h43,0); sendcode(8'h4b,0);
        sendcode(8'h6b,0); sendcode(8'h74,0); sendcode(8'h75,0);
        check(keys==0,"JLI and nonextended keypad codes ignored");
        sendcode(8'he0,0); sendcode(8'h75,1); sendcode(8'h23,0);
        check(errors==1 && keys==2,"parity error clears stale E0 prefix");
        release_key(8'h23);
        sendcode(8'h16,0); sendcode(8'h1e,0); sendcode(8'h26,0); sendcode(8'h5a,0);
        check(keys==960,"selection and Enter preserved");
        release_key(8'h16); release_key(8'h1e); release_key(8'h26); release_key(8'h5a);
        check(keys==0,"menu keys release");
        $display("CONTROLS_REGRESSION_PASS"); $finish;
    end
    initial begin #100000000; $fatal(1,"serial controls watchdog"); end
endmodule
