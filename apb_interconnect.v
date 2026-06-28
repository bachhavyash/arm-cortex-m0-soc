// ============================================================
// APB Interconnect / Address Decoder
// ARM Cortex-M0 SoC Mini Project
//
// Memory Map (from CPU perspective):
//   0x4000_0000 – 0x4000_001F  : Timer peripheral
//   0x4000_1000 – 0x4000_100F  : GPIO/LED peripheral
//   0x4000_2000 – 0x4000_23FF  : Memory peripheral (255×32 RAM)
// ============================================================
module apb_interconnect (
    input  wire        clk,
    input  wire        rst_n,

    // Master (from CPU bridge)
    input  wire [31:0] m_paddr,
    input  wire        m_psel,
    input  wire        m_penable,
    input  wire        m_pwrite,
    input  wire [31:0] m_pwdata,
    output reg  [31:0] m_prdata,
    output wire        m_pready,

    // Slave 0 – Timer
    output wire [4:0]  s0_paddr,
    output wire        s0_psel,
    output wire        s0_penable,
    output wire        s0_pwrite,
    output wire [31:0] s0_pwdata,
    input  wire [31:0] s0_prdata,
    input  wire        s0_pready,

    // Slave 1 – GPIO/LED
    output wire [3:0]  s1_paddr,
    output wire        s1_psel,
    output wire        s1_penable,
    output wire        s1_pwrite,
    output wire [31:0] s1_pwdata,
    input  wire [31:0] s1_prdata,
    input  wire        s1_pready,

    // Slave 2 – Memory
    output wire [9:0]  s2_paddr,
    output wire        s2_psel,
    output wire        s2_penable,
    output wire        s2_pwrite,
    output wire [31:0] s2_pwdata,
    input  wire [31:0] s2_prdata,
    input  wire        s2_pready
);

    // Decode
    wire sel_timer  = (m_paddr[31:16] == 16'h4000) && (m_paddr[15:5]  == 11'h000);
    wire sel_gpio   = (m_paddr[31:16] == 16'h4000) && (m_paddr[15:4]  == 12'h100);
    wire sel_mem    = (m_paddr[31:16] == 16'h4000) && (m_paddr[15:10] == 6'h08);

    // Slave selects
    assign s0_psel    = m_psel & sel_timer;
    assign s1_psel    = m_psel & sel_gpio;
    assign s2_psel    = m_psel & sel_mem;

    assign s0_penable = m_penable;
    assign s1_penable = m_penable;
    assign s2_penable = m_penable;

    assign s0_pwrite  = m_pwrite;
    assign s1_pwrite  = m_pwrite;
    assign s2_pwrite  = m_pwrite;

    assign s0_pwdata  = m_pwdata;
    assign s1_pwdata  = m_pwdata;
    assign s2_pwdata  = m_pwdata;

    assign s0_paddr   = m_paddr[4:0];
    assign s1_paddr   = m_paddr[3:0];
    assign s2_paddr   = m_paddr[9:0];

    // Read data mux
    always @(*) begin
        if      (sel_timer) m_prdata = s0_prdata;
        else if (sel_gpio)  m_prdata = s1_prdata;
        else if (sel_mem)   m_prdata = s2_prdata;
        else                m_prdata = 32'h0;
    end

    // Ready: if no slave selected, return ready
    assign m_pready = sel_timer ? s0_pready :
                      sel_gpio  ? s1_pready :
                      sel_mem   ? s2_pready : 1'b1;

endmodule
