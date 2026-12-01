`timescale 1ns/1ps
// tb_play — 실제 맵(map.mem)을 정해진 점프 순서로 시작부터 클리어까지 3회 연속 플레이한다.
// 맵이나 물리 상수를 바꾸면 python tools/find_route.py 로 경로(sim/route.vh)를 다시 만든다.
module tb_play;
    localparam MAP_FILE = "map.mem";
    localparam integer T_NSCR = -1, T_SX = -1, T_SY = -1;     // params.vh 값 사용
    `include "tb_harness.vh"

    `include "route.vh"                        // tools/find_route.py 가 만든 경로 (NJ, r_ch, r_an, load_route)
    integer run, j, n;

    initial begin
        load_route;
        repeat (4) @(negedge clk); rst = 0;
        do_tick;
        for (run = 1; run <= 3; run = run + 1) begin
            expect_eq("start: idle", state, 0);
            expect_eq("start: screen 0", screen, 0);
            for (j = 0; j < NJ; j = j + 1) begin
                start_jump(r_ch[j], r_an[j]);
                fly(n);
                $display("  run %0d jump %0d: charge %0d angle %0d -> screen %0d (%0d, %0d) state %0d",
                         run, j + 1, r_ch[j], r_an[j], screen, px, py, state);
            end
            expect_eq("clear", state, 3);
            expect_eq("clear: screen", screen, 2);
            repeat (20) do_tick;
            expect_eq("clear persists", state, 3);
            pulse_reset;
        end
        // ---- 디버그 스테이지 이동: 리셋 버튼이 다음 스테이지의 발판 위로 (3 다음은 1) ----
        b_dbg = 1;
        for (j = 1; j <= 3; j = j + 1) begin
            pulse_reset;
            expect_eq("stage warp: screen", screen, j % 3);
            expect_eq("stage warp: idle", state, 0);
            expect_eq("stage warp: standing on a platform", is_solid(screen, px, py + 16) && is_solid(screen, px + 15, py + 16), 1);
            repeat (5) do_tick;                          // check_box 가 타일 침범이 없는지 본다
            expect_eq("stage warp: stays put", state, 0);
        end
        expect_eq("stage warp: back at start x", px, dut.INIT_X);
        start_jump(20, 90); fly(n);                      // 이동 뒤에도 정상 플레이
        expect_eq("stage warp: can jump after", state, 0);
        b_dbg = 0; pulse_reset;
        expect_eq("normal reset still goes to start", screen * 10000 + py, dut.INIT_Y);
        finish_tb;
    end
endmodule
