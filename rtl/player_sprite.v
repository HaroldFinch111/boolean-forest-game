`timescale 1ns/1ps
// Small combinational pixel-art character. Motion codes are idle=0, walk=1,
// jump=2 and fall=3. The local image is mirrored for left-facing movement.
module player_sprite(
    input  wire [3:0] px,
    input  wire [3:0] py,
    input  wire [1:0] motion,
    input  wire       walk_frame,
    input  wire       facing_right,
    input  wire       blue_team,
    output reg        opaque,
    output reg  [23:0] rgb
);
    wire [3:0] sx = facing_right ? px : 4'd15-px;
    wire head = (py >= 1 && py <= 5 && sx >= 4 && sx <= 11);
    wire body = (py >= 6 && py <= 11 && sx >= 4 && sx <= 11);
    wire crown = py==0 && sx>=5 && sx<=10 &&
                 (blue_team ? (sx==6 || sx==9) : (sx==5 || sx==8 || sx==10));

    reg arm;
    reg leg;
    reg skin;
    reg hair;
    reg eye;
    reg boot;
    reg shirt;
    reg trim;
    reg [3:0] front_eye_x;

    always @* begin
        arm = 1'b0;
        leg = 1'b0;
        skin = 1'b0;
        hair = 1'b0;
        eye = 1'b0;
        boot = 1'b0;
        shirt = 1'b0;
        trim = 1'b0;
        front_eye_x = 4'd9;

        // Head and face. The high side is the direction of travel.
        if (py >= 2 && py <= 5 && sx >= 5 && sx <= 10)
            skin = 1'b1;
        if (head && (py == 1 || sx == 4 || sx == 11 ||
                     (py == 2 && sx <= 5)))
            hair = 1'b1;
        if (motion == 2 && py == 2 && sx >= 5 && sx <= 10)
            hair = 1'b1;
        eye = (py == 4 && sx == front_eye_x);

        // Torso and short arms. Walking alternates the arm swing.
        if (body && py <= 10 && sx >= 5 && sx <= 10)
            shirt = 1'b1;
        if (motion == 1) begin
            arm = (walk_frame && py >= 7 && py <= 10 && sx == 3) ||
                  (!walk_frame && py >= 7 && py <= 10 && sx == 12);
        end else if (motion == 2) begin
            arm = (py >= 6 && py <= 8 && (sx == 3 || sx == 12));
        end else if (motion == 3) begin
            arm = (py >= 7 && py <= 10 && (sx == 3 || sx == 12));
        end else begin
            arm = (py >= 8 && py <= 10 && (sx == 3 || sx == 12));
        end

        // Separated legs make the walk cycle readable at 16x16 pixels.
        if (motion == 1) begin
            if (!walk_frame)
                leg = (py >= 11 && py <= 14 && sx >= 4 && sx <= 6) ||
                      (py >= 11 && py <= 14 && sx >= 9 && sx <= 11);
            else
                leg = (py >= 11 && py <= 13 && sx >= 5 && sx <= 7) ||
                      (py >= 11 && py <= 13 && sx >= 8 && sx <= 10) ||
                      (py == 14 && (sx == 3 || sx == 12));
        end else if (motion == 2) begin
            leg = (py >= 11 && py <= 13 && sx >= 4 && sx <= 6) ||
                  (py >= 11 && py <= 13 && sx >= 9 && sx <= 11) ||
                  (py == 14 && sx >= 5 && sx <= 6) ||
                  (py == 14 && sx >= 9 && sx <= 10);
        end else if (motion == 3) begin
            leg = (py >= 11 && py <= 13 && sx >= 3 && sx <= 6) ||
                  (py >= 11 && py <= 13 && sx >= 9 && sx <= 12);
        end else begin
            leg = (py >= 11 && py <= 14 && sx >= 5 && sx <= 7) ||
                  (py >= 11 && py <= 14 && sx >= 8 && sx <= 10);
        end

        boot = leg && py >= 14;
        trim = shirt && (py == 10 || sx == 5 || sx == 10);
        opaque = head || body || arm || leg || crown;

        if (!opaque) begin
            rgb = 24'h000000;
        end else if (crown) begin
            rgb = blue_team ? 24'h7be7ff : 24'hffb347;
        end else if (eye) begin
            rgb = 24'h171727;
        end else if (hair) begin
            rgb = blue_team ? 24'h176577 : 24'h75352a;
        end else if (skin) begin
            rgb = 24'hffd6b0;
        end else if (boot) begin
            rgb = 24'h20243b;
        end else if (trim) begin
            rgb = blue_team ? 24'hb8eaff : 24'hfff0b4;
        end else if (shirt || arm || body) begin
            rgb = blue_team ? 24'h20a5d6 : 24'he84738;
        end else begin
            rgb = 24'h20243b;
        end
    end
endmodule
