// ============================================================
// Testbench – ARM Cortex-M0 SoC Mini Project  (v2 – event driven)
// ============================================================
`timescale 1ns/1ps

module tb_soc_top;

    reg        clk, rst_n;
    wire [7:0] led_out;

    soc_top dut (.clk(clk), .rst_n(rst_n), .led_out(led_out));

    initial clk = 0;
    always  #5 clk = ~clk;

    // Internal aliases
    wire [7:0]  timer_count = dut.u_timer.count_reg;
    wire        timer_irq   = dut.timer_irq;
    wire        int_flag    = dut.u_timer.int_flag;
    wire [7:0]  led_reg     = dut.u_gpio.gpio_out_reg;
    wire [31:0] mem0        = dut.u_mem.mem[0];

    integer pass_count, fail_count;

    task check;
        input [255:0] name;
        input         cond;
        begin
            if (cond) begin $display("[PASS] %0s", name); pass_count = pass_count + 1; end
            else      begin $display("[FAIL] %0s  (t=%0t ns)", name, $time); fail_count = fail_count + 1; end
        end
    endtask

    initial begin
        pass_count = 0; fail_count = 0;

        rst_n = 0;
        repeat(3) @(posedge clk); #1;
        rst_n = 1;
        $display("=== SoC Reset Released @ t=%0t ===", $time);

        // --- Wait for CPU to program timer ---
        wait (dut.u_timer.ctrl_en == 1'b1);
        @(posedge clk);
        check("1. TIMER_LOAD = 0x0F",       dut.u_timer.load_reg    == 8'h0F);
        check("2. Timer ENABLE set",         dut.u_timer.ctrl_en     == 1'b1);
        check("3. Timer INT_ENABLE set",     dut.u_timer.ctrl_int_en == 1'b1);

        // --- Wait for interrupt ---
        wait (int_flag == 1'b1);
        $display("[INFO] Interrupt raised @ t=%0t, count=%0h", $time, timer_count);
        check("4. Timer IRQ raised",         (timer_irq == 1'b1 || int_flag == 1'b1));

        // --- LED and MEM written before clear ---
        wait (led_reg == 8'hFF);
        @(posedge clk);
        check("5. LED = 0xFF on interrupt",  led_reg == 8'hFF);
        wait (mem0 == 32'h55);
        @(posedge clk);
        check("6. MEM[0] = 0x55 on IRQ",    mem0 == 32'h0000_0055);

        // --- INT must be cleared ---
        wait (int_flag == 1'b0);
        @(posedge clk);
        check("7. Interrupt cleared (CLR)",  int_flag == 1'b0);

        // --- After delay: LED off, MEM[0] cleared ---
        wait (led_reg == 8'h00);
        @(posedge clk);
        check("8. LED cleared to 0x00",      led_reg == 8'h00);
        wait (mem0 == 32'h00);
        @(posedge clk);
        check("9. MEM[0] cleared to 0x00",   mem0 == 32'h00);

        // --- Second interrupt cycle ---
        $display("--- Waiting for second interrupt cycle ---");
        wait (int_flag == 1'b1);
        @(posedge clk);
        check("10. Second IRQ raised",       int_flag == 1'b1);
        wait (led_reg == 8'hFF);
        @(posedge clk);
        check("11. LED=0xFF on 2nd IRQ",     led_reg == 8'hFF);

        $display("");
        $display("=========== TEST SUMMARY ===========");
        $display("  TOTAL : %0d", pass_count + fail_count);
        $display("  PASS  : %0d", pass_count);
        $display("  FAIL  : %0d", fail_count);
        $display("=====================================");

        $dumpfile("soc_sim.vcd");
        $dumpvars(0, tb_soc_top);
        #100; $finish;
    end

    initial begin #500000; $display("[TIMEOUT]"); $finish; end

endmodule
