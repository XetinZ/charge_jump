// step_dial.v — 스텝 모터를 높이 다이얼로 쓴다.
//   높이[px] = 화면 번호 x 480 + (464 - y)  (0 = 맨 아래 바닥 근처)
//   목표 스텝 = 높이 / PX_PER_STEP. 모터는 일정한 속도로 목표를 따라간다.
//   올라가면 정방향, 떨어지면 역방향으로 되감긴다. 전원을 켰을 때의 위치를 시작 높이로 본다.
//   구동은 2상 여자 풀스텝 (A·B → B·/A → /A·/B → /B·A). 멈춘 뒤 0.5초가 지나면 전류를 끊는다.
module step_dial #(
    parameter integer PX_PER_STEP = 4,       // 1스텝에 해당하는 높이 [px]. 전체 맵 1440px → 360스텝
    parameter integer STEP_US     = 2500,    // 스텝 간격 [us] (400스텝/초). 탈조하면 늘린다
    parameter integer REVERSE     = 0        // 1 = 회전 방향 반대
)(
    input  wire        clk,
    input  wire        rst,
    input  wire        tick_us,              // 1MHz
    input  wire [2:0]  screen,
    input  wire signed [11:0] y_px,
    input  wire        off,                  // 1 = 움직이지 않고 전류도 끊는다
    output reg  [3:0]  coil,                 // {A, B, /A, /B}, 1 = 전류
    output wire [11:0] pos_steps             // 현재 위치 (시험·디버그용)
);
    localparam integer RELEASE_US = 500_000;

    // 목표 스텝
    wire signed [13:0] height = $signed({1'b0, screen, 9'd0}) - $signed({1'b0, screen, 5'd0})   // x 480
                              + 14'sd464 - y_px;
    wire [11:0] target = height[13] ? 12'd0 : (height[12:0] / PX_PER_STEP);

    reg [11:0] pos;
    reg        init;
    reg [1:0]  phase;
    reg [$clog2(STEP_US)-1:0]      wait_cnt;
    reg [$clog2(RELEASE_US+1)-1:0] idle_cnt;
    assign pos_steps = pos;

    wire up = (target > pos);
    wire fwd = up ^ (REVERSE != 0);

    always @(posedge clk) begin
        if (rst) begin
            pos      <= 0;
            init     <= 1'b1;
            phase    <= 0;
            wait_cnt <= 0;
            idle_cnt <= RELEASE_US;
        end else if (init) begin
            pos  <= target;                  // 켰을 때의 위치 = 시작 높이
            init <= 1'b0;
        end else if (tick_us && !off) begin
            if (wait_cnt != 0)
                wait_cnt <= wait_cnt - 1'b1;
            else if (target != pos) begin
                pos      <= up ? pos + 12'd1 : pos - 12'd1;
                phase    <= fwd ? phase + 2'd1 : phase - 2'd1;
                wait_cnt <= STEP_US - 1;
                idle_cnt <= 0;
            end else if (idle_cnt != RELEASE_US)
                idle_cnt <= idle_cnt + 1'b1;
        end
    end

    always @(posedge clk) begin
        if (rst || off || idle_cnt == RELEASE_US) coil <= 4'b0000;
        else case (phase)
            2'd0: coil <= 4'b1100;
            2'd1: coil <= 4'b0110;
            2'd2: coil <= 4'b0011;
            2'd3: coil <= 4'b1001;
        endcase
    end
endmodule
