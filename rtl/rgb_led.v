// rgb_led.v — 풀컬러 LED 4개로 게임 상황을 보여준다. 색은 채널당 16단계 PWM.
//   우선순위 (위가 먼저):
//     클리어            : 무지개가 돈다
//     아래로 떨어진 직후 : 1초 동안 빨강 깜빡임
//     착지 직후          : 0.1초 흰색
//     우주 스테이지      : CDS 밝기 단계 + 1 개를 흰색으로 (손전등 기믹의 피드백)
//     차지 중            : 노랑 → 빨강 (차지가 찰수록)
//     그 밖              : 스테이지 색 (1 초록, 2 파랑, 3 보라)
module rgb_led #(
    parameter integer LIGHT_SCREEN = 2,      // 밝기 단계를 보여주는 화면 (우주)
    parameter integer ACTIVE_LOW   = 0       // 1 = 0 을 내보내면 켜짐
)(
    input  wire       clk,
    input  wire       rst,
    input  wire       tick,                  // 60Hz
    input  wire [1:0] state,                 // 0 대기, 1 차지, 2 공중, 3 클리어
    input  wire [2:0] screen,
    input  wire [5:0] charge,
    input  wire       land,
    input  wire       fell,
    input  wire [1:0] light_level,           // 0 어두움 ~ 3 밝음
    input  wire       off,
    output reg  [3:0] led_r,                 // [0] = LED1
    output reg  [3:0] led_g,
    output reg  [3:0] led_b
);
    reg [2:0] land_cnt;
    reg [5:0] fell_cnt;
    reg [2:0] rb_div;
    reg [2:0] rb_ph;                         // 무지개 위치 0~5
    reg [3:0] pwm;

    always @(posedge clk) begin
        if (rst) begin
            land_cnt <= 0;
            fell_cnt <= 0;
            rb_div   <= 0;
            rb_ph    <= 0;
            pwm      <= 0;
        end else begin
            pwm <= pwm + 4'd1;
            if (tick) begin
                if (land)               land_cnt <= 3'd6;
                else if (land_cnt != 0) land_cnt <= land_cnt - 3'd1;
                if (fell)               fell_cnt <= 6'd60;
                else if (fell_cnt != 0) fell_cnt <= fell_cnt - 6'd1;
                if (rb_div == 3'd5) begin
                    rb_div <= 0;
                    rb_ph  <= (rb_ph == 3'd5) ? 3'd0 : rb_ph + 3'd1;
                end else
                    rb_div <= rb_div + 3'd1;
            end
        end
    end

    function [11:0] rainbow;                 // {r, g, b}
        input [2:0] i;
        case (i)
            3'd0: rainbow = {4'd15, 4'd0,  4'd0};
            3'd1: rainbow = {4'd15, 4'd10, 4'd0};
            3'd2: rainbow = {4'd0,  4'd15, 4'd0};
            3'd3: rainbow = {4'd0,  4'd12, 4'd15};
            3'd4: rainbow = {4'd0,  4'd0,  4'd15};
            default: rainbow = {4'd12, 4'd0, 4'd15};
        endcase
    endfunction

    function [11:0] color_of;                // LED n 의 색
        input [1:0] n;
        reg   [3:0] idx;
        begin
            idx = {1'b0, rb_ph} + {2'b00, n};
            if (off)                         color_of = 12'h000;
            else if (state == 2'd3)          color_of = rainbow((idx >= 4'd6) ? idx - 4'd6 : idx);
            else if (fell_cnt != 0)          color_of = fell_cnt[3] ? 12'hF00 : 12'h000;
            else if (land_cnt != 0)          color_of = 12'hFFF;
            else if (screen == LIGHT_SCREEN) color_of = (n <= light_level) ? 12'hFFF : 12'h000;
            else if (state == 2'd1)          color_of = {4'd15, 4'd15 - charge[5:2], 4'd0};
            else case (screen)
                3'd0:    color_of = 12'h0F0;
                3'd1:    color_of = 12'h04F;
                3'd2:    color_of = 12'h80F;
                default: color_of = 12'hFFF;
            endcase
        end
    endfunction

    integer k;
    reg [11:0] c;
    always @(posedge clk) begin
        for (k = 0; k < 4; k = k + 1) begin
            c = color_of(k[1:0]);
            led_r[k] <= (pwm < c[11:8]) ^ (ACTIVE_LOW != 0);
            led_g[k] <= (pwm < c[7:4])  ^ (ACTIVE_LOW != 0);
            led_b[k] <= (pwm < c[3:0])  ^ (ACTIVE_LOW != 0);
        end
    end
endmodule
