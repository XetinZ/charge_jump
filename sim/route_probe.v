`timescale 1ns/1ps
// route_probe — tools/find_route.py 가 쓰는 탐색용 벤치 (시험이 아님).
// +s= +x= +y= 위치에 세워 놓고 차지·각도 격자의 점프를 모두 해 본 뒤 결과를 한 줄씩 출력한다.
module route_probe;
    localparam MAP_FILE = "map.mem";
    localparam integer T_NSCR = -1, T_SX = -1, T_SY = -1;
    `include "tb_harness.vh"
    integer s0, x0, y0, ch, ang, n, bnc, wrp, one_ch, one_ang;
    task jump_from;
        input integer c, a;
        begin
            @(negedge clk);
            dut.screen = s0; dut.x = x0 * 16; dut.y = y0 * 16; dut.state = 0; dut.vx = 0; dut.vy = 0;
            #1;
            start_jump(c, a);
            n = 0; bnc = 0; wrp = 0;
            while (state == 2'd2 && n < 3000) begin
                do_tick; n = n + 1;
                if (bounce) bnc = bnc + 1;
                if (screen == prev_scr && (px - prev_px > 320 || prev_px - px > 320)) wrp = wrp + 1;
            end
            $display("ch=%0d ang=%0d -> s=%0d x=%0d y=%0d st=%0d n=%0d b=%0d w=%0d", c, a, screen, px, py, state, n, bnc, wrp);
        end
    endtask
    initial begin
        if (!$value$plusargs("s=%d", s0)) s0 = 0;
        if (!$value$plusargs("x=%d", x0)) x0 = 80;
        if (!$value$plusargs("y=%d", y0)) y0 = 448;
        repeat (4) @(negedge clk); rst = 0;
        if ($value$plusargs("ch=%d", one_ch) && $value$plusargs("ang=%d", one_ang))
            jump_from(one_ch, one_ang);
        else
            for (ch = 3; ch <= 63; ch = ch + 4)
                for (ang = 10; ang <= 170; ang = ang + 5)
                    jump_from(ch, ang);
        $finish;
    end
endmodule
