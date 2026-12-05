// 结构对齐附录2：状态寄存器 + 下一状态 + 输出逻辑 + pcen 赋值
// 与附录2 的差异：
//   * 8 位版 4 个 FETCH（分 4 字节取指令）→ 32 位版合并成 1 个 FETCH
//   * 指令从 9 条扩到 18 条，新增 MEMRD/MEMWR(原 LBRD/LBWR)、JREX
//   * alusrca 约定同附录2：0=pc，1=a


module controller(
input clk,reset,
input [5:0] op,funct,
input zero,//alu的zero标志
output reg memread,memwrite,alusrca,iord,regwrite,irwrite,
output pcen,
output reg [1:0] memtoreg,regdst,pcsource,
output reg [2:0] aluop,alusrcb
);

reg [3:0] state, nextstate;
    reg       pcwrite, pcwritecond;

 // ---- 状态编码（附录2 命名，8位版的 FETCH1~4 合并成 FETCH）----
    parameter FETCH    = 4'b0000;
    parameter DECODE   = 4'b0001;
    parameter MEMADR   = 4'b0010; //访存地址
    parameter MEMRD    = 4'b0011;   // lw/lbu 读内存
    parameter MEMWR    = 4'b0100;   // lw/lbu 写回
    parameter MEMWRITE = 4'b0101;   // sw/sb 写内存
    parameter RTYPEEX  = 4'b0110;  //执行 R类/I类算术逻辑指令
    parameter RTYPEWR  = 4'b0111;  //写回
    parameter BEQEX    = 4'b1000;   //分支
    parameter JEX      = 4'b1001;   // j/jal
    parameter JREX     = 4'b1010;   // jr

// ---- 指令类型译码 ----
    wire is_r      = (op == 6'b000000) && (funct != 6'b001000); // R 型算术（jr 除外）
    wire is_jr     = (op == 6'b000000) && (funct == 6'b001000);
    wire is_lw     = (op == 6'b100011);
    wire is_lbu    = (op == 6'b100100);
    wire is_sw     = (op == 6'b101011);
    wire is_sb     = (op == 6'b101000);
    wire is_beq    = (op == 6'b000100);
    wire is_bne    = (op == 6'b000101);
    wire is_j      = (op == 6'b000010);
    wire is_jal    = (op == 6'b000011);
    wire is_addi   = (op == 6'b001000);
    wire is_slti   = (op == 6'b001010);
    wire is_andi   = (op == 6'b001100);
    wire is_load   = is_lw | is_lbu;
    wire is_store  = is_sw | is_sb;
    wire is_branch = is_beq | is_bne;
    wire is_ialu   = is_addi | is_slti | is_andi;

// ---- 分支命中：beq 看 zero=1，bne 看 zero=0 ----
    wire branch_taken = (is_beq & zero) | (is_bne & ~zero);


 // ---- 状态寄存器 ----
    always @(posedge clk)
        if (reset) state <= FETCH;
        else       state <= nextstate;
 // ---- 下一状态 ----
    always @(*) begin
        case (state)
            FETCH: nextstate = DECODE;
            DECODE: begin
                if (is_load | is_store) nextstate = MEMADR;
                else if (is_r | is_ialu) nextstate = RTYPEEX;
                else if (is_branch)      nextstate = BEQEX;
                else if (is_j | is_jal)  nextstate = JEX;
                else                     nextstate = JREX;   // jr
            end
            MEMADR:   nextstate = is_load ? MEMRD : MEMWRITE;
            MEMRD:    nextstate = MEMWR;
            MEMWR:    nextstate = FETCH;
            MEMWRITE: nextstate = FETCH;
            RTYPEEX:  nextstate = RTYPEWR;
            RTYPEWR:  nextstate = FETCH;
            BEQEX:    nextstate = FETCH;
            JEX:      nextstate = FETCH;
            JREX:     nextstate = FETCH;
            default:  nextstate = FETCH;
        endcase
    end
//输出--------------------------------------------------------------------------
always @(*) begin

irwrite = 0; pcwrite = 0; pcwritecond = 0;
        regwrite = 0; regdst = 2'b00;
        memread = 0; memwrite = 0;
        alusrca = 0; alusrcb = 3'b000; aluop = 3'b000;
        pcsource = 2'b00; iord = 0; memtoreg = 2'b00;
 case(state)
 
 FETCH:begin
    memread=1;irwrite=1;
    alusrcb=3'b001;   // alusrcb : ALU 第二操作数：000=B，001=4，010=signimm，011=signimm<<2，100=zeroimm 此时alusrca还是0，所以alu执行的是pc+4
    pcwrite=1; pcsource=2'b00;  //pc=pc+4

 end
 DECODE:begin
alusrcb=3'b011; //让alu计算分支目标的地址    计算分支目标的地址是 pc+4+signimm<<2  pc指的是跳转指令的地址，但是译码阶段的pc已经+4了，这里要注意。
                                   // 符号扩展是因为立即数是16位的，左移2位是因为地址是字节寻址的，而指令是按字寻址的，所以要左移2位。这个立即数是指令中的偏移量，表示从当前指令的下一条指令开始的偏移量。
end                                 //也就是说这个偏移量是指令的个数

MEMADR:begin
alusrca=1; alusrcb=3'b010;  //alusrca  ALU 第一操作数：0=pc，1=a
end
 MEMRD:begin
 memread=1;iord=1; // iord  访问内存地址：0=pc（取指），1=aluout（访存）

 end
MEMWR:begin
regwrite=1;memtoreg=is_lbu?2'b11:2'b01;
//memtoreg | 2 | 写回数据：00=aluout，01=md，10=aluresult(PC+4)，11=md低字节零扩展

end
MEMWRITE:begin
memwrite=1;iord=1;   
end

RTYPEEX:begin
alusrca=1;
if(is_r)begin
    alusrcb=3'b000;aluop=3'b100;

end
else if(is_addi)begin
alusrcb=3'b010;aluop=3'b000;
end
else if(is_slti)begin
alusrcb=3'b010;aluop=3'b010;

end 
else begin
alusrcb=3'b100;aluop=3'b011;
end 
end
RTYPEWR:begin
regwrite = 1; memtoreg = 2'b00; // wd = aluout
regdst = is_r ? 2'b01 : 2'b00;  // R 型写 rd，I 型写 rt
 end

 BEQEX:begin
alusrca = 1; alusrcb = 3'b000; aluop = 3'b001; // src1=a, src2=B, sub
                pcsource = 2'b01; pcwritecond = 1; //   pcsource下一 PC：00=PC+4，01=分支(aluout)，10=跳转，11=jr(a)  pcwritecond  条件写 PC：0=不写，1=写（分支命中）
 end
JEX:begin
     alusrcb = 3'b001;              // src2 = 4，算 PC+4（返回地址）
  pcsource = 2'b10; pcwrite = 1;
if (is_jal) begin
  regwrite = 1; regdst = 2'b10; memtoreg = 2'b10; // $31 = PC+4   // regdst | 2 | 写回寄存器：00=rt，01=rd，10=$31 |
   end
end

JREX: begin
                pcsource = 2'b11; pcwrite = 1; // PC = a（jr）
            end
 
 endcase


end


assign pcen= pcwrite|(pcwritecond&branch_taken);



endmodule