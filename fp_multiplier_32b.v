module fp32_multiplier_5stage (
    input  wire        clk,
    input  wire        rst_n,
    input wire valid_in,
    input  wire [31:0] a,
    input  wire [31:0] b,
    output reg valid_out,
    output wire ready_out,
    output reg  [31:0] result
);

    assign ready_out = 1'b1;
    
    reg v_s1, v_s2, v_s3, v_s4;
    
    reg        s1_is_zero;
    reg        s1_sign;
    reg [8:0]  s1_exp;
    reg [23:0] s1_mant_a, s1_mant_b;
    
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            s1_is_zero <= 1;
            s1_sign    <= 0;
            s1_exp     <= 0;
            s1_mant_a  <= 0;
            s1_mant_b  <= 0;
            v_s1       <= 0;
        end else begin
            v_s1 <= valid_in;
            if (valid_in) begin
                s1_is_zero <= (a[30:0] == 0) || (b[30:0] == 0);
                s1_sign    <= a[31] ^ b[31];
                s1_exp     <= a[30:23] + b[30:23] - 9'd127;
                
                s1_mant_a <= {|(a[30:23]), a[22:0]};
                s1_mant_b <= {|(b[30:23]), b[22:0]};
            end
        end
    end

    reg        s2_is_zero;
    reg        s2_sign;
    reg [8:0]  s2_exp;
    reg [23:0] s2_p0, s2_p1, s2_p2, s2_p3;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            s2_is_zero <= 1;
            s2_sign    <= 0;
            s2_exp     <= 0;
            s2_p0      <= 0;
            s2_p1      <= 0;
            s2_p2      <= 0;
            s2_p3      <= 0;
            v_s2       <= 0;
        end else begin
            v_s2 <= v_s1;
            if (v_s1) begin
                s2_is_zero <= s1_is_zero;
                s2_sign    <= s1_sign;
                s2_exp     <= s1_exp;
                s2_p0      <= s1_mant_a[11:0]  * s1_mant_b[11:0];
                s2_p1      <= s1_mant_a[23:12] * s1_mant_b[11:0];
                s2_p2      <= s1_mant_a[11:0]  * s1_mant_b[23:12];
                s2_p3      <= s1_mant_a[23:12] * s1_mant_b[23:12];
            end
        end
    end

    reg        s3_is_zero;
    reg        s3_sign;
    reg [8:0]  s3_exp;
    reg [47:0] s3_mant_prod;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            s3_is_zero      <= 1;
            s3_sign         <= 0;
            s3_exp          <= 0;
            s3_mant_prod    <= 0;
            v_s3            <= 0;
        end else begin
            v_s3 <= v_s2;
            if (v_s2) begin
                s3_is_zero   <= s2_is_zero;
                s3_sign      <= s2_sign;
                s3_exp       <= s2_exp;
                // Prod = p3*2^24 + (p1+p2)*2^12 + p0
                s3_mant_prod <= {s2_p3, 24'h0} + (({s2_p1,1'b0} + {s2_p2,1'b0}) << 11) + s2_p0;
            end
        end
    end
    
    reg        s4_is_zero;
    reg        s4_sign;
    reg [8:0]  s4_exp;
    reg [22:0] s4_mant;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            s4_is_zero  <= 1;
            s4_sign     <= 0;
            s4_exp      <= 0;
            s4_mant     <= 0;
            v_s4        <= 0;
        end else begin
            v_s4 <= v_s3;
            if (v_s3) begin
                s4_is_zero <= s3_is_zero;
                s4_sign    <= s3_sign;
                
                if (s3_mant_prod[47]) begin
                    s4_exp  <= s3_exp + 1'b1;
                    s4_mant <= s3_mant_prod[46:24];
                end else begin
                    s4_exp  <= s3_exp;
                    s4_mant <= s3_mant_prod[45:23];
                end
            end
        end
    end

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            result    <= 0;
            valid_out <= 0;
        end else begin
            valid_out <= v_s4;
            if (v_s4) begin
                if (s4_is_zero) begin
                    result <= 32'd0;
                end else if (s4_exp[8]) begin
                    result <= {s4_sign, 31'd0}; 
                end else if (s4_exp >= 255) begin
                    result <= {s4_sign, 8'hFF, 23'd0};
                end else begin
                    result <= {s4_sign, s4_exp[7:0], s4_mant};
                end
            end
        end
    end

endmodule
