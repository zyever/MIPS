module mux4#(parameter WIDTH=32)(
input [WIDTH-1:0] d3,d2,d1,d0,
input [1:0] s,
output reg [WIDTH-1:0] y
);
always@(*)begin
    case(s)
        2'b00: y = d0;
        2'b01: y = d1;
        2'b10: y = d2;
        2'b11: y = d3;
    endcase
end
endmodule