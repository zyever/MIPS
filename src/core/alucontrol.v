module alucontrol(
input [5:0] funct,
input [2:0] aluop,
output reg [2:0] alucont

);

always @(*) begin
 case (aluop)
3'b000: alucont = 3'b010;   // add（地址/PC+4/addi）
3'b001: alucont = 3'b110;   // sub（beq/bne 比较）
3'b010: alucont = 3'b111;   // slt（slti）
3'b011: alucont = 3'b000;   // and（andi）
 default: begin              // R 型，看 funct
 case (funct)
6'b000000: alucont = 3'b100;   // sll
6'b000011: alucont = 3'b101;   // sra
6'b100000: alucont = 3'b010;   // add
6'b100010: alucont = 3'b110;   // sub
6'b100110: alucont = 3'b011;   // xor
6'b101010: alucont = 3'b111;   // slt
default:   alucont = 3'b010;
endcase
end
endcase
 end
endmodule

