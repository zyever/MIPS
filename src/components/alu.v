// 附录2 的 ALU 编码保留：000=and 010=add 110=sub 111=slt
// 为支持快速排序新增：011=xor 100=sll 101=sra




module alu #(parameter WIDTH = 32)(
input [WIDTH-1:0] a,b,
input [4:0] shamt,
input [2:0] alucont,
output reg [WIDTH-1:0] result,);

always@(*) begin
    case(alucont)
        3'b000: result = a & b;                          // and
            3'b001: result = a | b;                          // or 
            3'b010: result = a + b;                          // add
            3'b011: result = a ^ b;                          // xor
            3'b100: result = b << shamt;                     // sll
            3'b101: result = $signed(b) >>> shamt;           // sra   算数右移 补的是符号位，而不是0
            3'b110: result = a - b;                          // sub
            3'b111: result = ($signed(a) < $signed(b)) ? 32'd1 : 32'd0; // slt  有符号比较
            default: result = 32'b0;

    endcase
end



endmodule
