// 附录2 的 exmemory 是字节寻址 RAM；这里简化成字寻址（程序里 lbu/sb
// 只用于 I/O，数组是字对齐的 lw/sw），并加入拨码/按键/LED/显示缓冲。
// 地址映射：
//   ROM     0x0000-0x0fff（1024 字，$readmemh 装 quicksort.hex）
//   RAM     0x1000-0x1fff（1024 字）
//   显示缓冲 0x1040-0x104c（4 个字：符号/百/十/个）
//   拨码     0xfffe / 按键 0xfffb / LED 0xfff9、0xfffa
// 读为组合逻辑（地址进，数据出），写为时钟上升沿。



module exmemory(
input clk,
input [31:0] adr,
input [31:0] writedata,
input memwrite,
output [31:0] memdata,
//外设
input[7:0] sw,
input[7:0] btn,
output reg[15:0] led,
//显示缓冲
output[31:0] disp_sign,disp_h,disp_t,disp_u);
reg [31:0] rom [0:1023];
    reg [31:0] ram [0:1023];
    reg [31:0] disp [0:3];




 integer i;
    initial begin
        for (i = 0; i < 1024; i = i + 1) begin
            rom[i] = 32'h00000000;
            ram[i] = 32'h00000000;
        end
//rom和ram初始化为0


        for (i = 0; i < 4; i = i + 1) disp[i] = 32'd11;  // 11=熄灭（正数无符号）seg的初始化

        led = 16'h0000;
        $readmemh("quicksort.hex", rom);//读取快排的机器指令
    end
//读  组合逻辑
 reg [31:0] memdata_r;
    always @(*) begin
     case (adr[15:12])
      4'h0: memdata_r = rom[adr[11:2]];                  // ROM
      4'h1: begin
    if (adr[11:2] >= 10'd16 && adr[11:2] <= 10'd19)
  memdata_r = disp[adr[3:2]];                // 显示缓冲
   else
  memdata_r = ram[adr[11:2]];                // RAM
            end
  default: begin
                if (adr[15:0] == 16'hfffe)      memdata_r = {24'b0, sw};   // 拨码
  else if (adr[15:0] == 16'hfffb) memdata_r = {27'b0, btn};  // 按键
                else                      memdata_r = 32'h00000000;//防止非法地址时出现未知值
            end
        endcase
    end
    assign memdata = memdata_r;
//写   时钟沿上升时
 always @(posedge clk) begin
        if (memwrite) begin
            if (adr[15:12] == 4'h1) begin
                if (adr[11:2] >= 10'd16 && adr[11:2] <= 10'd19)
                    disp[adr[3:2]] <= writedata;               // 显示缓冲
                else
                    ram[adr[11:2]] <= writedata;               // RAM
            end
            else if (adr[15:0] == 16'hfff9)  led[7:0]  <= writedata[7:0];
            else if (adr[15:0] == 16'hfffa)  led[15:8] <= writedata[7:0];
        end
    end

    // ---- 显示缓冲输出（供 seg7）----
    assign disp_sign = disp[0];   // 0x1040 符号码
    assign disp_h    = disp[1];   // 0x1044 百位
    assign disp_t    = disp[2];   // 0x1048 十位
    assign disp_u    = disp[3];   // 0x104c 个位


endmodule
//LED 写一次就保持，所以能直连；数码管要靠连续扫描才能显示，而 CPU 无法持续扫描，所以必须用"显示缓冲 + 独立 seg7 模块"
//这里存在一个问题  首先需要理解的是这里内存地址只取了有效地址的低16位。这16位地址中，低2位是字节偏移，高14位是字地址。 
//低两位省略是因为这里的内存是按字寻址的，所以低两位总是0。高14位则用于索引 ROM、RAM 和显示缓冲区。
//然而在计算地址时，比如lbu指令，他是立即数符号位扩展后加上寄存器的值，得到32位的地址。这里判定区域时，直接比较了32位的地址（例如 if (adr == 32'hfffe) ），这是不对的，这里的32位是直接0扩展得到的，他不等于计算偏移得到的地址。
//这会导致写入LED和读取拨码开关时出现问题，因为地址比较不匹配。解决方法是将地址比较改为只比较低16位，即 if (adr[15:0] == 16'hfffe) 。不过你要记得这个的解决办法，并不是直接改成符号扩展，当寄存器中的值是0时，确实是正确的，但是当寄存器的值不是0时，imm符号扩展后相加就不等于低16位的值在符号扩展
/*15       12  11        2  1   0
+-----------+-----------+-----+
| 区域选择  |  字索引    |字节 |
+-----------+-----------+-----+
  4 位       10 位       2 位   */