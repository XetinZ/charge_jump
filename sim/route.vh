// route.vh — tools/find_route.py 가 만든 클리어 경로 (손으로 고치지 않는다)
localparam integer NJ = 20;
reg [7:0] r_ch [0:NJ-1];
reg [7:0] r_an [0:NJ-1];
task load_route;
    begin
        r_ch[0] = 51; r_an[0] = 75;
        r_ch[1] = 59; r_an[1] = 60;
        r_ch[2] = 59; r_an[2] = 60;
        r_ch[3] = 59; r_an[3] = 60;
        r_ch[4] = 59; r_an[4] = 70;
        r_ch[5] = 59; r_an[5] = 65;
        r_ch[6] = 55; r_an[6] = 60;
        r_ch[7] = 55; r_an[7] = 110;
        r_ch[8] = 59; r_an[8] = 115;
        r_ch[9] = 59; r_an[9] = 60;
        r_ch[10] = 59; r_an[10] = 60;
        r_ch[11] = 63; r_an[11] = 55;
        r_ch[12] = 63; r_an[12] = 125;
        r_ch[13] = 63; r_an[13] = 125;
        r_ch[14] = 59; r_an[14] = 100;
        r_ch[15] = 63; r_an[15] = 60;
        r_ch[16] = 59; r_an[16] = 120;
        r_ch[17] = 63; r_an[17] = 125;
        r_ch[18] = 63; r_an[18] = 125;
        r_ch[19] = 47; r_an[19] = 80;
    end
endtask
