// ============================================================
// ARM Cortex-M0 Behavioural Model (Simplified for Simulation)
// ARM Cortex-M0 SoC Mini Project
//
// In a real FPGA flow this would be replaced by the Cortex-M0
// soft-core IP (DesignStart). Here we model the CPU behaviour
// as an FSM that drives the APB bus to implement the firmware
// described in the specification.
//
// Firmware behaviour:
//   1. Initialise timer : load=0x0F, CTRL=EN|INT_EN
//   2. Poll TIMER_INT until high
//   3. Clear interrupt (write TIMER_CLR)
//   4. Write 0xFF to GPIO_OUT  → LEDs ON
//   5. Write 0x55 to MEM[0]
//   6. Delay ~16 cycles
//   7. Write 0x00 to GPIO_OUT  → LEDs OFF
//   8. Write 0x00 to MEM[0]
//   9. Go back to step 2
// ============================================================
module cortex_m0_model (
    input  wire        clk,
    input  wire        rst_n,
    input  wire        timer_irq,  // interrupt line from timer

    // APB Master Interface
    output reg  [31:0] paddr,
    output reg         psel,
    output reg         penable,
    output reg         pwrite,
    output reg  [31:0] pwdata,
    input  wire [31:0] prdata,
    input  wire        pready
);

    // ---- Address constants ----
    localparam TIMER_LOAD  = 32'h4000_0000;
    localparam TIMER_CTRL  = 32'h4000_0008;
    localparam TIMER_CLR   = 32'h4000_000C;
    localparam TIMER_INT   = 32'h4000_0010;
    localparam GPIO_OUT    = 32'h4000_1000;
    localparam MEM_ADDR0   = 32'h4000_2000;

    // ---- FSM states ----
    localparam S_IDLE        = 5'd0;
    localparam S_INIT_LOAD   = 5'd1;
    localparam S_INIT_CTRL   = 5'd2;
    localparam S_POLL_INT    = 5'd3;
    localparam S_CLR_INT     = 5'd4;
    localparam S_LED_ON      = 5'd5;
    localparam S_MEM_WRITE55 = 5'd6;
    localparam S_DELAY       = 5'd7;
    localparam S_LED_OFF     = 5'd8;
    localparam S_MEM_WRITE00 = 5'd9;
    // APB 2-phase handshake sub-states
    localparam S_APB_SETUP   = 5'd10;
    localparam S_APB_ACCESS  = 5'd11;

    reg [4:0]  state, next_state, return_state;
    reg [4:0]  delay_cnt;

    // Latched APB transaction parameters
    reg [31:0] apb_addr_lat;
    reg        apb_wr_lat;
    reg [31:0] apb_data_lat;

    // Helper task replacement: we pipeline state into APB sub-states
    // return_state tells us where to go after the APB cycle completes.

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state        <= S_IDLE;
            return_state <= S_INIT_LOAD;
            paddr        <= 32'h0;
            psel         <= 1'b0;
            penable      <= 1'b0;
            pwrite       <= 1'b0;
            pwdata       <= 32'h0;
            delay_cnt    <= 5'h0;
        end else begin
            case (state)
                // --------------------------------------------------
                S_IDLE: begin
                    psel         <= 1'b0;
                    penable      <= 1'b0;
                    return_state <= S_INIT_LOAD;
                    state        <= S_INIT_LOAD;
                end

                // --------------------------------------------------
                // Initialise: write 0x0F to TIMER_LOAD
                S_INIT_LOAD: begin
                    apb_addr_lat <= TIMER_LOAD;
                    apb_wr_lat   <= 1'b1;
                    apb_data_lat <= 32'h0000_000F;
                    return_state <= S_INIT_CTRL;
                    state        <= S_APB_SETUP;
                end

                // Initialise: write 0x03 to TIMER_CTRL (EN|INT_EN)
                S_INIT_CTRL: begin
                    apb_addr_lat <= TIMER_CTRL;
                    apb_wr_lat   <= 1'b1;
                    apb_data_lat <= 32'h0000_0003;
                    return_state <= S_POLL_INT;
                    state        <= S_APB_SETUP;
                end

                // --------------------------------------------------
                // Poll: read TIMER_INT, stay here until irq is high
                S_POLL_INT: begin
                    if (timer_irq) begin
                        state <= S_CLR_INT;
                    end else begin
                        // keep reading INT register
                        apb_addr_lat <= TIMER_INT;
                        apb_wr_lat   <= 1'b0;
                        apb_data_lat <= 32'h0;
                        return_state <= S_POLL_INT;
                        state        <= S_APB_SETUP;
                    end
                end

                // Clear interrupt (write any value to TIMER_CLR)
                S_CLR_INT: begin
                    apb_addr_lat <= TIMER_CLR;
                    apb_wr_lat   <= 1'b1;
                    apb_data_lat <= 32'h0000_0001;
                    return_state <= S_LED_ON;
                    state        <= S_APB_SETUP;
                end

                // --------------------------------------------------
                // ISR: LED = 0xFF
                S_LED_ON: begin
                    apb_addr_lat <= GPIO_OUT;
                    apb_wr_lat   <= 1'b1;
                    apb_data_lat <= 32'h0000_00FF;
                    return_state <= S_MEM_WRITE55;
                    state        <= S_APB_SETUP;
                end

                // ISR: MEM[0] = 0x55
                S_MEM_WRITE55: begin
                    apb_addr_lat <= MEM_ADDR0;
                    apb_wr_lat   <= 1'b1;
                    apb_data_lat <= 32'h0000_0055;
                    return_state <= S_DELAY;
                    state        <= S_APB_SETUP;
                end

                // Delay ~16 clock cycles
                S_DELAY: begin
                    psel    <= 1'b0;
                    penable <= 1'b0;
                    if (delay_cnt == 5'd15) begin
                        delay_cnt <= 5'h0;
                        state     <= S_LED_OFF;
                    end else begin
                        delay_cnt <= delay_cnt + 5'h1;
                    end
                end

                // LED = 0x00
                S_LED_OFF: begin
                    apb_addr_lat <= GPIO_OUT;
                    apb_wr_lat   <= 1'b1;
                    apb_data_lat <= 32'h0000_0000;
                    return_state <= S_MEM_WRITE00;
                    state        <= S_APB_SETUP;
                end

                // MEM[0] = 0x00
                S_MEM_WRITE00: begin
                    apb_addr_lat <= MEM_ADDR0;
                    apb_wr_lat   <= 1'b1;
                    apb_data_lat <= 32'h0000_0000;
                    return_state <= S_POLL_INT;  // loop back
                    state        <= S_APB_SETUP;
                end

                // --------------------------------------------------
                // APB SETUP phase
                S_APB_SETUP: begin
                    paddr   <= apb_addr_lat;
                    pwrite  <= apb_wr_lat;
                    pwdata  <= apb_data_lat;
                    psel    <= 1'b1;
                    penable <= 1'b0;
                    state   <= S_APB_ACCESS;
                end

                // APB ACCESS phase
                S_APB_ACCESS: begin
                    penable <= 1'b1;
                    if (pready) begin
                        psel    <= 1'b0;
                        penable <= 1'b0;
                        state   <= return_state;
                    end
                end

                default: state <= S_IDLE;
            endcase
        end
    end

endmodule
