//显示"符号 / 百 / 十 / 个"4 位，低位靠右。
// 数字编码：0-9 数字，10='-'，11=熄灭（这些值由汇编的 show 写入显示缓冲）。
// 共阴极数码管：段选/位选都是高电平有效。


module seg7(
input clk,
input [31:0] d_sign,d_h,d_t,d_u,
output reg[7:0] seg,  //段选
output reg[7:0] an   //位选


);

   // 时钟分频：100MHz → 约 1kHz 扫描
    reg [16:0] cnt = 0;
    always @(posedge clk) cnt <= cnt + 1;
    wire scan_clk = cnt[16];
    
     reg [1:0] digit = 0;
    always @(posedge scan_clk) digit <= digit + 1;

    // 当前要显示的数字编码
    reg [31:0] code;
    always @(*) begin
        case (digit)
 2'd0: code = d_u;      // 个位（最右）
   2'd1: code = d_t;      // 十位
    2'd2: code = d_h;      // 百位
    2'd3: code = d_sign;   // 符号（最左）
     default: code = 32'd11;
        endcase
    end
     // 数字编码 → 段码（共阴极，高电平点亮）
    always @(*) begin
        case (code)
            32'd0:  seg = 8'h3F;   // 0
            32'd1:  seg = 8'h06;   // 1
            32'd2:  seg = 8'h5B;   // 2
            32'd3:  seg = 8'h4F;   // 3
            32'd4:  seg = 8'h66;   // 4
            32'd5:  seg = 8'h6D;   // 5
            32'd6:  seg = 8'h7D;   // 6
            32'd7:  seg = 8'h07;   // 7
            32'd8:  seg = 8'h7F;   // 8
            32'd9:  seg = 8'h6F;   // 9
            32'd10: seg = 8'h40;   // '-'（只亮 g 段）
            default: seg = 8'h00;  // 熄灭
        endcase
    end
// 位选
    always @(*) begin
        case (digit)
            2'd0: an = 8'b0001;
            2'd1: an = 8'b0010;
            2'd2: an = 8'b0100;
            2'd3: an = 8'b1000;
            default: an = 8'b0000;
        endcase
    end
    endmodule

    //以非常快的频率，依次点亮 4 个数码管，肉眼看到的就是 4 位同时显示。现根据digit选择要显示的数字编码 code，再根据 code 选择要点亮的段码 seg。最后根据 digit 选择要点亮的数码管 an。