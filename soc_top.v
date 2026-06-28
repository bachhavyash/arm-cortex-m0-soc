// ============================================================
// Top-Level SoC – ARM Cortex-M0 based SoC
// Mini Project
//
// Components:
//   1. cortex_m0_model   – CPU (behavioural FSM)
//   2. apb_interconnect  – APB bus decoder / mux
//   3. timer_peripheral  – Countdown timer with IRQ
//   4. gpio_peripheral   – 8-bit LED/GPIO port
//   5. memory_peripheral – 255×32 single-port RAM
// ============================================================
module soc_top (
    input  wire       clk,
    input  wire       rst_n,

    // Top-level LED outputs (to testbench / FPGA pins)
    output wire [7:0] led_out
);

    // ---- APB master bus (CPU → interconnect) ----
    wire [31:0] m_paddr;
    wire        m_psel;
    wire        m_penable;
    wire        m_pwrite;
    wire [31:0] m_pwdata;
    wire [31:0] m_prdata;
    wire        m_pready;

    // ---- Slave 0 – Timer ----
    wire [4:0]  s0_paddr;
    wire        s0_psel, s0_penable, s0_pwrite;
    wire [31:0] s0_pwdata, s0_prdata;
    wire        s0_pready;

    // ---- Slave 1 – GPIO ----
    wire [3:0]  s1_paddr;
    wire        s1_psel, s1_penable, s1_pwrite;
    wire [31:0] s1_pwdata, s1_prdata;
    wire        s1_pready;

    // ---- Slave 2 – Memory ----
    wire [9:0]  s2_paddr;
    wire        s2_psel, s2_penable, s2_pwrite;
    wire [31:0] s2_pwdata, s2_prdata;
    wire        s2_pready;

    // ---- Interrupt ----
    wire timer_irq;

    // ----------------------------------------------------------
    // CPU model
    // ----------------------------------------------------------
    cortex_m0_model u_cpu (
        .clk      (clk),
        .rst_n    (rst_n),
        .timer_irq(timer_irq),
        .paddr    (m_paddr),
        .psel     (m_psel),
        .penable  (m_penable),
        .pwrite   (m_pwrite),
        .pwdata   (m_pwdata),
        .prdata   (m_prdata),
        .pready   (m_pready)
    );

    // ----------------------------------------------------------
    // APB Interconnect
    // ----------------------------------------------------------
    apb_interconnect u_apb (
        .clk      (clk),  .rst_n    (rst_n),
        .m_paddr  (m_paddr),  .m_psel   (m_psel),
        .m_penable(m_penable),.m_pwrite (m_pwrite),
        .m_pwdata (m_pwdata), .m_prdata (m_prdata),
        .m_pready (m_pready),
        // Timer
        .s0_paddr (s0_paddr), .s0_psel  (s0_psel),
        .s0_penable(s0_penable),.s0_pwrite(s0_pwrite),
        .s0_pwdata(s0_pwdata), .s0_prdata(s0_prdata),
        .s0_pready(s0_pready),
        // GPIO
        .s1_paddr (s1_paddr), .s1_psel  (s1_psel),
        .s1_penable(s1_penable),.s1_pwrite(s1_pwrite),
        .s1_pwdata(s1_pwdata), .s1_prdata(s1_prdata),
        .s1_pready(s1_pready),
        // Memory
        .s2_paddr (s2_paddr), .s2_psel  (s2_psel),
        .s2_penable(s2_penable),.s2_pwrite(s2_pwrite),
        .s2_pwdata(s2_pwdata), .s2_prdata(s2_prdata),
        .s2_pready(s2_pready)
    );

    // ----------------------------------------------------------
    // Timer Peripheral
    // ----------------------------------------------------------
    timer_peripheral u_timer (
        .clk     (clk),       .rst_n   (rst_n),
        .paddr   (s0_paddr),  .psel    (s0_psel),
        .penable (s0_penable),.pwrite  (s0_pwrite),
        .pwdata  (s0_pwdata), .prdata  (s0_prdata),
        .pready  (s0_pready),
        .timer_irq(timer_irq)
    );

    // ----------------------------------------------------------
    // GPIO / LED Peripheral
    // ----------------------------------------------------------
    gpio_peripheral u_gpio (
        .clk    (clk),       .rst_n  (rst_n),
        .paddr  (s1_paddr),  .psel   (s1_psel),
        .penable(s1_penable),.pwrite (s1_pwrite),
        .pwdata (s1_pwdata), .prdata (s1_prdata),
        .pready (s1_pready),
        .led_out(led_out)
    );

    // ----------------------------------------------------------
    // Memory Peripheral (255×32 single-port RAM)
    // ----------------------------------------------------------
    memory_peripheral u_mem (
        .clk    (clk),       .rst_n  (rst_n),
        .paddr  (s2_paddr),  .psel   (s2_psel),
        .penable(s2_penable),.pwrite (s2_pwrite),
        .pwdata (s2_pwdata), .prdata (s2_prdata),
        .pready (s2_pready)
    );

endmodule
