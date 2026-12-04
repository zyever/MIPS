module mips #(parameter WIDTH = 32, REGBITS = 5)(
    input        clk, reset,
    input  [WIDTH-1:0] memdata,      // 来自 exmemory 的读数据
    output       memread, memwrite,
    output [WIDTH-1:0] adr, writedata);
    wire [31:0] instr;
    wire        zero, alusrca, iord, pcen, regwrite, irwrite;
    wire [1:0]  memtoreg, regdst, pcsource;
    wire [2:0]  aluop, alusrcb, alucont;
    // 控制器（op=funct=instr 的位段）
    controller cont(
        .clk(clk), .reset(reset),
        .op(instr[31:26]), .funct(instr[5:0]), .zero(zero),
        .memread(memread), .memwrite(memwrite), .alusrca(alusrca), .iord(iord),
        .memtoreg(memtoreg), .regdst(regdst), .pcen(pcen), .regwrite(regwrite),
        .pcsource(pcsource), .alusrcb(alusrcb), .aluop(aluop), .irwrite(irwrite)
    );
    // ALU 译码
    alucontrol ac(.aluop(aluop), .funct(instr[5:0]), .alucont(alucont));
    // 数据通路
    datapath #(WIDTH, REGBITS) dp(
        .clk(clk), .reset(reset),
        .memdata(memdata), .alusrca(alusrca), .iord(iord), .pcen(pcen),
        .regwrite(regwrite), .memtoreg(memtoreg), .regdst(regdst),
        .pcsource(pcsource), .alusrcb(alusrcb), .irwrite(irwrite),
        .alucont(alucont), .zero(zero), .instr(instr),
        .adr(adr), .writedata(writedata)
    );
endmodule