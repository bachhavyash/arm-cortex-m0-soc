// ============================================================
// GPIO / LED Peripheral - ARM Cortex-M0 SoC Mini Project
// Registers (APB-mapped):
//   Offset 0x00 : GPIO_OUT  (write output value, read back)
//   Offset 0x04 : GPIO_DIR  (1 = output, 0 = input)
// ============================================================
module gpio_peripheral (
    input  wire        clk,
    input  wire        rst_n,

    // APB Slave Interface
    input  wire [3:0]  paddr,
    input  wire        psel,
    input  wire        penable,
    input  wire        pwrite,
    input  wire [31:0] pwdata,
    output reg  [31:0] prdata,
    output wire        pready,

    // Physical GPIO pins (8-bit LED bus)
    output wire [7:0]  led_out
);

    reg [7:0] gpio_out_reg;
    reg [7:0] gpio_dir_reg;  // '1' = output direction

    assign pready  = 1'b1;
    assign led_out = gpio_out_reg & gpio_dir_reg;  // only drive outputs

    // ---- APB Write ----
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            gpio_out_reg <= 8'h00;
            gpio_dir_reg <= 8'hFF;  // default all outputs
        end else if (psel && pwrite && !penable) begin
            case (paddr[3:2])
                2'd0: gpio_out_reg <= pwdata[7:0];
                2'd1: gpio_dir_reg <= pwdata[7:0];
                default: ;
            endcase
        end
    end

    // ---- APB Read ----
    always @(*) begin
        case (paddr[3:2])
            2'd0: prdata = {24'h0, gpio_out_reg};
            2'd1: prdata = {24'h0, gpio_dir_reg};
            default: prdata = 32'h0;
        endcase
    end

endmodule
