`timescale 1ns/1ps

module tb_quicksort;
    reg clk = 0;
    reg reset = 1;
    reg [7:0] sw = 0;
    reg [7:0] btn = 0;

    wire memread;
    wire memwrite;
    wire [31:0] adr;
    wire [31:0] writedata;
    wire [31:0] memdata;
    wire [15:0] led;
    wire [31:0] disp_sign;
    wire [31:0] disp_h;
    wire [31:0] disp_t;
    wire [31:0] disp_u;

    integer button_read = 0;
    integer cycle_count = 0;
    integer i;
    reg sign_extended_io_seen = 0;

    mips cpu(
        .clk(clk),
        .reset(reset),
        .memdata(memdata),
        .memread(memread),
        .memwrite(memwrite),
        .adr(adr),
        .writedata(writedata)
    );

    exmemory memory(
        .clk(clk),
        .adr(adr),
        .writedata(writedata),
        .memwrite(memwrite),
        .memdata(memdata),
        .sw(sw),
        .btn(btn),
        .led(led),
        .disp_sign(disp_sign),
        .disp_h(disp_h),
        .disp_t(disp_t),
        .disp_u(disp_u)
    );

    always #5 clk = ~clk;

    // The testbench models button presses, pauses, and releases as separate reads.
    always @(negedge clk) begin
        if (!reset && cpu.cont.state == 4'b0011 && adr[15:0] == 16'hfffb) begin
            if ((adr == 32'hffff_fffb) && !sign_extended_io_seen) begin
                sign_extended_io_seen = 1;
                $display("Observed sign-extended key address %08x", adr);
            end
            case (button_read)
                0, 1, 3, 4, 6, 7: btn = 8'h01; // middle press/hold
                2, 5, 8, 11:      btn = 8'h00; // middle/up release
                9, 10:            btn = 8'h02; // up press/hold
                12, 14, 16:       btn = 8'h10; // right press
                13, 15, 17:       btn = 8'h00; // right release
                18:               btn = 8'h08; // left press
                19:               btn = 8'h00; // left release
                default:          btn = 8'h00;
            endcase
            button_read = button_read + 1;
        end

        if (!reset && cpu.cont.state == 4'b0011 && adr[15:0] == 16'hfffe) begin
            case (cpu.dp.rf.RAM[16])
                0: sw = 8'd5;
                1: sw = 8'hfe; // -2 in 8-bit two's complement
                2: sw = 8'd3;
                default: sw = 8'd3;
            endcase
        end
    end

    always @(posedge clk)
        cycle_count = cycle_count + 1;

    initial begin
        // The register file has no reset input. Initialize it for deterministic RTL simulation.
        for (i = 0; i < 32; i = i + 1)
            cpu.dp.rf.RAM[i] = 32'b0;

        repeat (3) @(posedge clk);
        #1 reset = 0;

        // First output is the smallest value, -2.
        wait (disp_sign == 32'd10 && disp_h == 0 &&
              disp_t == 0 && disp_u == 32'd2);
        #1;
        if (cpu.dp.rf.RAM[16] !== 32'd3)
            $fatal(1, "Expected n=3; got %0d", cpu.dp.rf.RAM[16]);
        if (memory.ram[0] !== 32'hffff_fffe ||
            memory.ram[1] !== 32'd3 ||
            memory.ram[2] !== 32'd5)
            $fatal(1, "Sort failed: RAM[0..2]=%0d,%0d,%0d",
                   $signed(memory.ram[0]), $signed(memory.ram[1]),
                   $signed(memory.ram[2]));

        // Exercise right navigation, wrap to index zero, then left-wrap to the end.
        wait (disp_sign == 32'd11 && disp_h == 0 &&
              disp_t == 0 && disp_u == 32'd3);
        wait (disp_sign == 32'd11 && disp_h == 0 &&
              disp_t == 0 && disp_u == 32'd5);
        wait (disp_sign == 32'd10 && disp_h == 0 &&
              disp_t == 0 && disp_u == 32'd2);
        wait (disp_sign == 32'd11 && disp_h == 0 &&
              disp_t == 0 && disp_u == 32'd5);

        $display("PASS: quick-sort input, sorting, signed display, navigation, and wraparound");
        $display("Result: %0d, %0d, %0d", $signed(memory.ram[0]),
                 $signed(memory.ram[1]), $signed(memory.ram[2]));
        $finish;
    end

    initial begin
        #5000000;
        $fatal(1, "TIMEOUT: pc=%08x instr=%08x state=%0d adr=%08x key_reads=%0d sign_extended_io=%0b",
               cpu.dp.pc, cpu.dp.instr, cpu.cont.state, adr, button_read,
               sign_extended_io_seen);
    end
endmodule
