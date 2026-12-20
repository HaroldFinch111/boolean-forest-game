`timescale 1ns/1ps

module tb_static_level;
    reg pixel_clk = 1'b0;
    reg reset_n = 1'b0;
    wire hsync_n, vsync_n, video_active;
    wire [7:0] red, green, blue;

    always #20 pixel_clk = ~pixel_clk;

    static_level_top dut (
        .pixel_clk(pixel_clk), .reset_n(reset_n),
        .hsync_n(hsync_n), .vsync_n(vsync_n), .video_active(video_active),
        .red(red), .green(green), .blue(blue)
    );

    initial begin
        repeat (4) @(posedge pixel_clk);
        @(negedge pixel_clk);
        reset_n = 1'b1;
        repeat (800*525 + 8) @(posedge pixel_clk);
        @(negedge pixel_clk);
        if (dut.pixel_x !== 10'd8 || dut.pixel_y !== 10'd0)
            $fatal(1, "timing counter mismatch x=%0d y=%0d", dut.pixel_x, dut.pixel_y);
        if (video_active !== 1'b1)
            $fatal(1, "active-video not asserted in visible region");
        $display("PASS: one 800x525 frame wrap and active-video check");
        $finish;
    end
endmodule
