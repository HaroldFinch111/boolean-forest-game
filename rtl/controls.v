`timescale 1ns/1ps
module ps2_rx(input clk, reset, ps2_clk, ps2_dat,
              output reg [7:0] code, output reg valid, error);
    (* ASYNC_REG="TRUE" *) reg [1:0] ck=3, dat=3;
    reg [7:0] history=8'hff;
    reg stable=1;
    reg [3:0] count;
    reg [8:0] bits;
    reg [15:0] timeout;
    always @(posedge clk) begin
        ck <= {ck[0],ps2_clk};
        dat <= {dat[0],ps2_dat};
        history <= {history[6:0],ck[1]};
        if (&history) stable <= 1;
        if (~|history) stable <= 0;
        valid <= 0;
        error <= 0;
        if (reset) begin
            count <= 0;
            timeout <= 0;
            code <= 0;
        end else if (stable && !history) begin
            timeout <= 0;
            if (count==0) begin
                count <= dat[1] ? 0 : 1;
                error <= dat[1];
            end else if (count==10) begin
                count <= 0;
                if (dat[1] && ^bits) begin
                    valid <= 1;
                    code <= bits[7:0];
                end else error <= 1;
            end else begin
                bits <= {dat[1],bits[8:1]};
                count <= count+1;
            end
        end else if (count!=0) begin
            timeout <= timeout+1;
            if (&timeout) begin
                count <= 0;
                error <= 1;
            end
        end
    end
endmodule

module key_map(input clk, reset, valid, error, input [7:0] code,
               output reg [9:0] keys);
    reg released, extended;
    always @(posedge clk) begin
        if (reset || error) begin
            released <= 0;
            extended <= 0;
            if (reset) keys <= 0;
        end else if (valid) begin
            case (code)
                8'hf0: released <= 1;
                8'he0: extended <= 1;
                default: begin
                    released <= 0;
                    extended <= 0;
                    if (extended) case(code)
                        8'h6b: keys[3] <= !released; // Left arrow, E0 6B
                        8'h74: keys[4] <= !released; // Right arrow, E0 74
                        8'h75: keys[5] <= !released; // Up arrow, E0 75
                        default: ;
                    endcase
                    else case(code)
                        8'h1c: keys[0] <= !released; // A
                        8'h23: keys[1] <= !released; // D
                        8'h1d: keys[2] <= !released; // W
                        8'h16: keys[6] <= !released; // 1
                        8'h1e: keys[7] <= !released; // 2
                        8'h26: keys[8] <= !released; // 3
                        8'h5a: keys[9] <= !released; // Enter
                        default: ;
                    endcase
                end
            endcase
        end
    end
endmodule
