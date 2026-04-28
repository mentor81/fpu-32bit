module fp32_div_iterative (
    input  wire        clk,
    input  wire        rst_n,
    input  wire        valid_in,
    output wire        ready_out,
    input  wire [31:0] a,
    input  wire [31:0] b,
    output reg         valid_out,
    output reg  [31:0] result
);

    reg s1_valid;
    reg s1_sign;
    reg signed [9:0] s1_exp_diff; 
    reg [47:0] s1_mant_a_shifted;
    reg [23:0] s1_mant_b;
    reg s1_div_by_zero;

    wire div_idle;
    assign ready_out = div_idle; 

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            s1_valid <= 0;
            s1_sign <= 0;
            s1_exp_diff <= 0;
            s1_mant_a_shifted <= 0;
            s1_mant_b <= 0;
            s1_div_by_zero <= 0;
        end else begin
            if (valid_in && ready_out) begin
                s1_valid <= 1;
                s1_sign <= a[31] ^ b[31];
                s1_exp_diff <= $signed({2'b0, a[30:23]}) - $signed({2'b0, b[30:23]}) + 10'sd127;
                s1_mant_a_shifted <= {1'b1, a[22:0], 24'b0}; 
                s1_mant_b <= {1'b1, b[22:0]};
                s1_div_by_zero <= (b[30:0] == 31'b0);
            end else begin
                s1_valid <= 0; 
            end
        end
    end

    // =========================================================================
    // Stage 2: Iterative Mantissa Division (Instantiated)
    // =========================================================================
    wire div_done;
    wire [24:0] div_quotient;

    mantissa_div_iterative u_divider (
        .clk(clk),
        .rst_n(rst_n),
        .start(s1_valid),              
        .dividend(s1_mant_a_shifted),
        .divisor(s1_mant_b),
        .idle(div_idle),               
        .done(div_done),               
        .quotient_out(div_quotient)
    );

    reg s2_sign;
    reg signed [9:0] s2_exp;
    reg s2_div_by_zero;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            s2_sign <= 0;
            s2_exp <= 0;
            s2_div_by_zero <= 0;
        end else if (s1_valid) begin
            s2_sign <= s1_sign;
            s2_exp <= s1_exp_diff;
            s2_div_by_zero <= s1_div_by_zero;
        end
    end

    // =========================================================================
    // Stage 3: Normalization
    // =========================================================================
    reg s3_valid;
    reg s3_sign;
    reg [7:0] s3_exp;
    reg [22:0] s3_mant;
    reg s3_div_by_zero;
    reg s3_underflow;
    reg s3_overflow;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            s3_valid <= 0;
            s3_sign <= 0;
            s3_exp <= 0;
            s3_mant <= 0;
            s3_div_by_zero <= 0;
            s3_underflow <= 0;
            s3_overflow <= 0;
        end else begin
            s3_valid <= div_done;
            if (div_done) begin
                s3_sign <= s2_sign;
                s3_div_by_zero <= s2_div_by_zero;
                
                if (div_quotient[24] == 1'b0) begin
                    s3_mant <= div_quotient[22:0]; 
                    if (s2_exp - 1 <= 0) s3_underflow <= 1;
                    else if (s2_exp - 1 >= 255) s3_overflow <= 1;
                    else s3_exp <= s2_exp[7:0] - 8'd1;
                end else begin
                    s3_mant <= div_quotient[23:1];
                    if (s2_exp <= 0) s3_underflow <= 1;
                    else if (s2_exp >= 255) s3_overflow <= 1;
                    else s3_exp <= s2_exp[7:0];
                end
            end
        end
    end

    // =========================================================================
    // Stage 4: Pack Output
    // =========================================================================
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            valid_out <= 0;
            result <= 0;
        end else begin
            valid_out <= s3_valid;
            if (s3_valid) begin
                if (s3_div_by_zero || s3_overflow) begin
                    result <= {s3_sign, 8'hFF, 23'd0}; // Infinity
                end else if (s3_underflow) begin
                    result <= {s3_sign, 8'h00, 23'd0}; // Zero
                end else begin
                    result <= {s3_sign, s3_exp, s3_mant}; // Normal
                end
            end
        end
    end
endmodule