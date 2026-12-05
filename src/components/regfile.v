module regfile #(parameter WIDTH = 32,REGBITS=5)(
input               clk,
input               regwrite,
input [REGBITS-1:0]   ra1,ra2,wa,
input [WIDTH-1:0]   wd,
output [WIDTH-1:0]  rd1,rd2);
reg [WIDTH-1:0] RAM[(1<<REGBITS)-1:0];
integer i;
initial for (i = 0; i < (1<<REGBITS); i = i + 1) RAM[i] = 0;
always @(posedge clk ) begin
if(regwrite&&wa!=0)
RAM[wa] <= wd;
end

assign rd1=ra1?RAM[ra1]:0;
assign rd2=ra2?RAM[ra2]:0;//如果是0就固定输出0
endmodule   
//参考的是ppt设计篇 第七页  更改为32个 32位的寄存器
//多加了一个 wa != 0 保护（$0 恒为 0，写不进）
