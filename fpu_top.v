module fpu_top (
    input  wire         clk,
    input  wire         rst_n,
    input  wire [31:0]  op_a_in,
    input  wire [31:0]  op_b_in,
    input  wire [1:0]   opcode_in,
    input  wire         valid_in,
    output reg         ready_out,
    output reg [31:0]  result_out,
    output wire         valid_out
);

    wire add_ready_out, mul_ready_out, div_ready_out;
    wire add_valid_out, mul_valid_out, div_valid_out;
    wire [31:0] add_result, mul_result, div_result;

    wire add_en = (opcode_in == 2'b00) && valid_in && add_ready_out;
    wire mul_en = (opcode_in == 2'b01) && valid_in && mul_ready_out;
    wire div_en = (opcode_in == 2'b10) && valid_in && div_ready_out;


    fp32_addsub_4stage adder_inst (
        .clk(clk),
        .rst_n(rst_n),
        .a(op_a_in),
        .b(op_b_in),
        .sub_en(1'b0), // <-- Add this line
        .valid_in(add_en),
        .ready_out(add_ready_out),
        .result(add_result),
        .valid_out(add_valid_out)
    );

    fp32_multiplier_5stage mul_inst (
        .clk(clk),
        .rst_n(rst_n),
        .a(op_a_in),
        .b(op_b_in),
        .valid_in(mul_en),
        .ready_out(mul_ready_out),
        .result(mul_result),
        .valid_out(mul_valid_out)
    );

    fp32_div_iterative div_inst (
        .clk(clk),
        .rst_n(rst_n),
        .a(op_a_in),
        .b(op_b_in),
        .valid_in(div_en),
        .ready_out(div_ready_out),
        .result(div_result),
        .valid_out(div_valid_out)
    );

    always @(*) begin
        case (opcode_in)
            2'b00: ready_out = add_ready_out;
            2'b01: ready_out = mul_ready_out;
            2'b10: ready_out = div_ready_out;
            default: ready_out = 1'b0;
        endcase
    end

    assign valid_out = add_valid_out | mul_valid_out | div_valid_out;
    
    always @(*) begin
        if (add_valid_out) begin
            result_out = add_result;
        end else if(mul_valid_out) begin
            result_out = mul_result;
        end else if(div_valid_out) begin
            result_out = div_result;
        end else begin
            result_out = 32'd0;
        end
    end 
endmodule
