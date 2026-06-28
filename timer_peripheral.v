// ============================================================
// Timer Peripheral - ARM Cortex-M0 SoC Mini Project
// Counts DOWN from 0x0F to 0x00, generates interrupt on 0x00
// Registers (APB-mapped):
//   Offset 0x00 : TIMER_LOAD  (write start value)
//   Offset 0x04 : TIMER_COUNT (read current count)
//   Offset 0x08 : TIMER_CTRL  [0]=EN, [1]=INT_EN
//   Offset 0x0C : TIMER_CLR   (write any value to clear interrupt)
//   Offset 0x10 : TIMER_INT   (read interrupt status)
// ============================================================
module timer_peripheral (
    input  wire        clk,
    input  wire        rst_n,

    // APB Slave Interface
    input  wire [4:0]  paddr,
    input  wire        psel,
    input  wire        penable,
    input  wire        pwrite,
    input  wire [31:0] pwdata,
    output reg  [31:0] prdata,
    output wire        pready,

    // Interrupt output to CPU
    output reg         timer_irq
);

    // Internal registers
    reg [7:0] load_reg;    // load value
    reg [7:0] count_reg;   // current count
    reg       ctrl_en;     // enable bit
    reg       ctrl_int_en; // interrupt enable bit
    reg       int_flag;    // interrupt flag

    assign pready = 1'b1;  // zero wait-state APB

    // ---- APB Write ----
    // With pready tied high, master drives SETUP (psel=1,penable=0) then
    // ACCESS (psel=1,penable=1) for one cycle. We latch on SETUP phase.
    wire apb_wr = psel && pwrite && !penable;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            load_reg    <= 8'h0F;
            ctrl_en     <= 1'b0;
            ctrl_int_en <= 1'b0;
        end else if (apb_wr) begin
            case (paddr[4:2])
                3'd0: load_reg               <= pwdata[7:0];
                3'd2: {ctrl_int_en, ctrl_en} <= pwdata[1:0];
                default: ;
            endcase
        end
    end

    // ---- Interrupt Clear ----
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            int_flag <= 1'b0;
        end else begin
            if (apb_wr && (paddr[4:2] == 3'd3))
                int_flag <= 1'b0;
            // Set when count reaches 0
            else if (ctrl_en && ctrl_int_en && (count_reg == 8'h00))
                int_flag <= 1'b1;
        end
    end

    // ---- Countdown Logic ----
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            count_reg <= 8'h0F;
        end else if (ctrl_en) begin
            if (count_reg == 8'h00)
                count_reg <= load_reg;   // reload
            else
                count_reg <= count_reg - 8'h01;
        end
    end

    // ---- IRQ output ----
    always @(*) begin
        timer_irq = int_flag & ctrl_int_en;
    end

    // ---- APB Read ----
    always @(*) begin
        case (paddr[4:2])
            3'd0: prdata = {24'h0, load_reg};
            3'd1: prdata = {24'h0, count_reg};
            3'd2: prdata = {30'h0, ctrl_int_en, ctrl_en};
            3'd3: prdata = 32'h0;           // CLR is write-only
            3'd4: prdata = {31'h0, int_flag};
            default: prdata = 32'h0;
        endcase
    end

endmodule
