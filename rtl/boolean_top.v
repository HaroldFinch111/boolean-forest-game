`timescale 1ns/1ps
module boolean_top(
    input clk, restart, bars, ps2_clk, ps2_dat, input [5:0] sw,
    output [3:0] D0_AN, output [7:0] D0_SEG,
    output hdmi_clk_p,hdmi_clk_n, output [2:0] hdmi_tx_p,hdmi_tx_n);
    wire pixel, fast, locked;
    clock_gen clocks(clk,pixel,fast,locked);
    (* ASYNC_REG="TRUE" *) reg [2:0] startup=7;
    (* ASYNC_REG="TRUE" *) reg [7:0] meta=0, sync=0;
    always @(posedge pixel or negedge locked)
        if (!locked) startup <= 7;
        else startup <= {startup[1:0],1'b0};
    always @(posedge pixel) begin
        meta <= {restart,bars,sw};
        sync <= meta;
    end
    wire reset=startup[2];
    wire input_reset=reset || sync[7];
    wire [7:0] code;
    wire valid,error;
    wire [9:0] keyboard;
    ps2_rx rx(pixel,input_reset,ps2_clk,ps2_dat,code,valid,error);
    key_map km(pixel,input_reset,valid,error,code,keyboard);

    wire [9:0] px,py,ax,bx,box_x;
    wire [8:0] ay,by,box_y;
    wire hs,vs,de,tick,door;
    wire [2:0] state;
    wire [6:0] seconds;
    wire [1:0] selected,motion_a,motion_b;
    wire anim_frame,face_a,face_b;
    wire [1:0] level_id;
    wire [4:0] size_a,size_b; wire lift_moving,lift_up;
    wire [8:0] lift_y;
    video_timing timing(pixel,!startup[2],px,py,hs,vs,de,tick);
    game core(pixel,reset,tick,{keyboard[9:6],(keyboard[5:0]|sync[5:0])},sync[7],
        ax,bx,box_x,ay,by,box_y,door,state,seconds,selected,anim_frame,motion_a,motion_b,face_a,face_b,
        level_id,size_a,size_b,lift_y,lift_moving,lift_up);
    sevenseg timer(pixel,seconds,D0_AN,D0_SEG);
    wire [23:0] rgb;
    render scene(px,py,ax,bx,box_x,ay,by,box_y,door,state,seconds,sync[6],
        selected,motion_a,motion_b,anim_frame,face_a,face_b,level_id,size_a,size_b,lift_y,rgb);
    reg [26:0] stream;
    always @(posedge pixel) stream <= {hs,vs,de,rgb};
    // IP uses rst | !pix_clk_locked. Use a single reset synchronizer output.
    hdmi_tx_v1_0 tx(
        .pix_clk(pixel),.pix_clkx5(fast),.pix_clk_locked(!startup[2]),.rst(1'b0),
        .red(stream[23:16]),.green(stream[15:8]),.blue(stream[7:0]),
        .hsync(stream[26]),.vsync(stream[25]),.vde(stream[24]),
        .aux0_din(4'd0),.aux1_din(4'd0),.aux2_din(4'd0),.ade(1'b0),
        .TMDS_CLK_P(hdmi_clk_p),.TMDS_CLK_N(hdmi_clk_n),
        .TMDS_DATA_P(hdmi_tx_p),.TMDS_DATA_N(hdmi_tx_n));
endmodule

module clock_gen(input clk,output pixel,fast,locked);
    wire fb,feedback,slow_raw,fast_raw;
    // 100 MHz x 10 = 1 GHz VCO. Both outputs share a phase reference.
    MMCME2_BASE #(.CLKIN1_PERIOD(10.0),.CLKFBOUT_MULT_F(10.0),
        .DIVCLK_DIVIDE(1),.CLKOUT0_DIVIDE_F(40.0),.CLKOUT1_DIVIDE(8))
        mmcm(.CLKIN1(clk),.CLKFBIN(feedback),.CLKFBOUT(fb),
             .CLKOUT0(slow_raw),.CLKOUT1(fast_raw),.PWRDWN(1'b0),
             .RST(1'b0),.LOCKED(locked),.CLKFBOUTB(),.CLKOUT0B(),.CLKOUT1B(),
             .CLKOUT2(),.CLKOUT2B(),.CLKOUT3(),.CLKOUT3B(),.CLKOUT4(),.CLKOUT5(),.CLKOUT6());
    BUFG b0(.I(fb),.O(feedback));
    BUFG b1(.I(slow_raw),.O(pixel));
    BUFG b2(.I(fast_raw),.O(fast));
endmodule

module sevenseg(input clk,input [6:0] seconds,output [3:0] an,output reg [7:0] seg);
    reg [14:0] scan=0;
    always @(posedge clk) scan <= scan+1;
    assign an = scan[14] ? 4'b1101 : 4'b1110;
    wire [3:0] digit = scan[14] ? seconds/10 : seconds%10;
    always @* case(digit)
        0: seg=8'hc0; 1: seg=8'hf9; 2: seg=8'ha4; 3: seg=8'hb0;
        4: seg=8'h99; 5: seg=8'h92; 6: seg=8'h82; 7: seg=8'hf8;
        8: seg=8'h80; 9: seg=8'h90; default: seg=8'hff;
    endcase
endmodule

