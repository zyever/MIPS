//结构对齐附录2；与附录2 的差异（32 位扩展）：
//   * 指令寄存器 IR 一次取 32 位（附录2 8位版是 4 个 8 位 flopen 分 4 拍）
//   * src2 从 4 路扩到 5 路（加零扩展立即数给 andi）
//   * 写数据 wd 从 2 路扩到 4 路（加 PC+4 给 jal、低字节零扩展给 lbu）
//   * pcmux 的 d3 从 CONST_ZERO 改成 a（给 jr）
//   * regdst/memtoreg 从 1 位扩到 2 位（支持 $31 写回）
// ============================================================




module datapath#(parameter WIDTH =32,REGBITS=5)
(
    input        clk, reset,
    input  [WIDTH-1:0] memdata,
    input        alusrca, iord, pcen, regwrite,
    input  [1:0] memtoreg, regdst, pcsource,
    input  [2:0] alusrcb,
    input        irwrite,
    input  [2:0] alucont,
    output       zero,
    output [31:0] instr,          // 指令寄存器，供控制器译码
    output [WIDTH-1:0] adr, writedata);
 wire [REGBITS-1:0] ra1, ra2, wa;
    wire [WIDTH-1:0] pc, nextpc, md, rd1, rd2, wd, a, src1, src2, aluresult, aluout;
    wire [WIDTH-1:0] signimm, zeroimm, signimmx4, jumptarget;

    // ---- 立即数（32 位：立即数字段是 instr[15:0]）----
    assign signimm    = {{16{instr[15]}}, instr[15:0]};  // 符号扩展
    assign zeroimm    = {16'b0, instr[15:0]};            // 零扩展（andi）
    assign signimmx4  = signimm << 2;                    // 分支偏移 <<2
    assign jumptarget = {pc[31:28], instr[25:0], 2'b00}; // 跳转目标（j/jal）

    // ---- 寄存器地址（REGBITS=5 时是标准 MIPS 位段，公式沿用附录2）----
    assign ra1 = instr[REGBITS+20:21];   // rs = instr[25:21]
    assign ra2 = instr[REGBITS+15:16];   // rt = instr[20:16]
    // 写地址：rt / rd / $31（regdst 扩成 2 位支持 jal 的 $31）
    assign wa  = (regdst == 2'b00) ? instr[REGBITS+15:16] :   // rt
                 (regdst == 2'b01) ? instr[REGBITS+10:11] :   // rd
                 5'd31;   
flopen #(32) ir(clk, irwrite, memdata, instr);  //这是指令寄存器，供控制器译码
    flopenr #(WIDTH) pcreg(clk, reset, pcen, nextpc, pc);
   flop #(WIDTH) mdr(clk,memdata,md);
      flop    #(WIDTH) areg(clk, rd1, a);            // 操作数 A
    flop    #(WIDTH) wrd(clk, rd2, writedata);     // 操作数 B（也是写内存数据）//两种情况数据来源都是寄存器堆的读端口2（rt寄存器），区别是写内存时直接写入，写寄存器时经过选择器选择
flop    #(WIDTH) res(clk, aluresult, aluout);  // ALU 结果缓冲

 mux2 #(WIDTH) adrmux(pc, aluout, iord, adr);          // 0=pc(取指) 1=aluout(访存)
    mux2 #(WIDTH) src1mux(pc, a, alusrca, src1);          // 0=pc 1=a
assign src2 = (alusrcb == 3'b000) ? writedata :   // B
                  (alusrcb == 3'b001) ? 32'd4 :       // 4
                  (alusrcb == 3'b010) ? signimm :     // 符号扩展立即数
                  (alusrcb == 3'b011) ? signimmx4 :   // 立即数<<2
                                        zeroimm;      // 零扩展立即数(andi)
mux4 #(WIDTH) pcmux(aluresult, aluout, jumptarget, a, pcsource, nextpc);
    mux4 #(WIDTH) wdmux(aluout, md, aluresult, {24'b0, md[7:0]}, memtoreg, wd);
regfile #(WIDTH, REGBITS) rf(clk, regwrite, ra1, ra2, wa, wd, rd1, rd2);
    alu #(WIDTH) alunit(src1, src2, instr[10:6], alucont, aluresult); // shamt 来自 IR[10:6]
    zerodetect #(WIDTH) zd(aluresult, zero);
endmodule

//对于操作数A,B  这里有一个注意点，按照课件设计篇里的注意点，既然 R 型指令占了大多数，不妨在每条指令的译码节拍都先将 rs、rt 取出。
//这里的实现是将寄存器堆的读端口1、2的输出分别送到 A、B 寄存器，A、B 寄存器在译码节拍就已经取出 rs、rt 的值了。这样在执行节拍就可以直接使用 A、B 寄存器的值了，而不需要再去访问寄存器堆。
//不过要注意这里的flop，没有使能，也就是说，每个时钟上升沿都在锁存rd1  rd2