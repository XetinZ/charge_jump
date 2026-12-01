// piezo_sfx.v — 피에조 효과음.
//   차지 중: 차지 값이 오를수록 높아지는 음 (300Hz → 약 760Hz)
//   점프 순간: 약 0.17초 동안 빠르게 올라가는 음 (약 960Hz → 2.1kHz)
//   클리어 순간: 직접 만든 승리 팡파레, 약 1.9초
//     도 미 솔(길게) / 파 라 솔 시(길게) / 높은 도와 미를 빠르게 번갈아 내는 마무리
module piezo_sfx (
    input  wire       clk,
    input  wire       rst,
    input  wire       tick_us,       // 1MHz
    input  wire       tick,          // 60Hz
    input  wire [1:0] state,         // 0 대기, 1 차지, 2 공중, 3 클리어
    input  wire [5:0] charge,
    input  wire       mute,
    output reg        piezo
);
    reg [1:0]  state_d;
    reg [3:0]  jump_cnt;             // 점프음 남은 프레임
    reg [10:0] cnt;
    reg [6:0]  clr_t;                // 팡파레 진행 프레임 (0 = 안 냄, 1 ~ FAN_LEN)

    // 반주기 [us]
    wire [10:0] hp_charge = 11'd1666 - {1'b0, charge, 4'b0000};
    wire [10:0] hp_jump   = 11'd200 + {2'b00, jump_cnt, 5'b00000};
    // 팡파레 악보: 프레임 → 반주기 [us] (0 = 쉼). 음 사이마다 2프레임 쉰다
    localparam [6:0]  FAN_LEN = 7'd114;
    localparam [10:0] N_C5 = 11'd956, N_E5 = 11'd759, N_F5 = 11'd716, N_G5 = 11'd638,
                      N_A5 = 11'd568, N_B5 = 11'd506, N_C6 = 11'd478, N_E6 = 11'd379;
    wire [6:0]  trill = clr_t - 7'd67;
    reg  [10:0] hp_clear;
    always @(*) begin
        if      (clr_t == 0)   hp_clear = 11'd0;
        else if (clr_t <= 6)   hp_clear = N_C5;
        else if (clr_t <= 8)   hp_clear = 11'd0;
        else if (clr_t <= 14)  hp_clear = N_E5;
        else if (clr_t <= 16)  hp_clear = 11'd0;
        else if (clr_t <= 28)  hp_clear = N_G5;       // 길게
        else if (clr_t <= 30)  hp_clear = 11'd0;
        else if (clr_t <= 36)  hp_clear = N_F5;
        else if (clr_t <= 38)  hp_clear = 11'd0;
        else if (clr_t <= 44)  hp_clear = N_A5;
        else if (clr_t <= 46)  hp_clear = 11'd0;
        else if (clr_t <= 52)  hp_clear = N_G5;
        else if (clr_t <= 54)  hp_clear = 11'd0;
        else if (clr_t <= 64)  hp_clear = N_B5;       // 길게
        else if (clr_t <= 66)  hp_clear = 11'd0;
        else                   hp_clear = trill[2] ? N_E6 : N_C6;   // 4프레임마다 번갈아
    end
    wire        fanfare   = (clr_t != 0);
    wire        sound     = !mute && (fanfare ? (hp_clear != 0) : (jump_cnt != 0 || state == 2'd1));
    wire [10:0] hp        = fanfare ? hp_clear : (jump_cnt != 0) ? hp_jump : hp_charge;

    always @(posedge clk) begin
        if (rst) begin
            state_d  <= 0;
            jump_cnt <= 0;
            clr_t    <= 0;
            cnt      <= 0;
            piezo    <= 1'b0;
        end else begin
            if (tick) begin
                state_d <= state;
                if (state_d == 2'd1 && state == 2'd2) jump_cnt <= 4'd10;
                else if (jump_cnt != 0)               jump_cnt <= jump_cnt - 4'd1;
                if (state_d != 2'd3 && state == 2'd3) clr_t <= 7'd1;
                else if (clr_t == FAN_LEN)            clr_t <= 7'd0;
                else if (clr_t != 0)                  clr_t <= clr_t + 7'd1;
            end
            if (!sound) begin
                cnt   <= 0;
                piezo <= 1'b0;
            end else if (tick_us) begin
                if (cnt >= hp - 11'd1) begin
                    cnt   <= 0;
                    piezo <= ~piezo;
                end else
                    cnt <= cnt + 11'd1;
            end
        end
    end
endmodule
