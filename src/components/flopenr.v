//带复位，使能的寄存器
//reset为1时，输出为0；en为1时，输出为输入d
//pc就是使用这个实现的：flopenr pcreg(clk,reset,pcen,nextpc,pc);




module flopenr #(parameter WIDTH = 32)(
    input  clk, reset, en,
    input  [WIDTH-1:0] d,
    output reg [WIDTH-1:0] q);
    always @(posedge clk)
        if (reset)      q <= 0;
        else if (en)    q <= d;
endmodule