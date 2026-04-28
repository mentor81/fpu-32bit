`timescale 1ns / 1ps

module fp32_addsub_4stage(
    input clk,
    input rst_n,
    input valid_in,
    input sub_en,
    input [31:0] a,
    input [31:0] b,
    output reg valid_out,
    output wire ready_out,
    output reg [31:0] result
);
    
    assign ready_out = 1'b1;
    
    reg v_s1;
    reg s1_sign_larger, s1_sign_smaller;
    reg [7:0] s1_exp_larger;
    reg [7:0] s1_exp_diff;
    reg [23:0] s1_mant_larger, s1_mant_smaller;
    reg s1_eff_sub;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            v_s1 <= 0;
            s1_sign_larger  <= 0;
            s1_sign_smaller <= 0;
            s1_exp_larger   <= 0;
            s1_exp_diff     <= 0;
            s1_mant_larger  <= 0;
            s1_mant_smaller <= 0;
            s1_eff_sub <= 0;
        end else begin
            v_s1 <= valid_in;
            if (valid_in) begin

                s1_eff_sub <= a[31] ^ (b[31] ^ sub_en);

                if ({a[30:0]} >= {b[30:0]}) begin
                    s1_sign_larger  <= a[31];
                    s1_sign_smaller <= b[31] ^ sub_en;
                    s1_exp_larger   <= a[30:23];
                    s1_exp_diff     <= a[30:23] - b[30:23];
                    s1_mant_larger  <= {(|a[30:23]), a[22:0]};
                    s1_mant_smaller <= {(|b[30:23]), b[22:0]};
                end else begin
                    s1_sign_larger  <= b[31] ^ sub_en;
                    s1_sign_smaller <= a[31];
                    s1_exp_larger   <= b[30:23];
                    s1_exp_diff     <= b[30:23] - a[30:23];
                    s1_mant_larger  <= {(|b[30:23]), b[22:0]};
                    s1_mant_smaller <= {(|a[30:23]), a[22:0]};
                end
            end
        end
    end

    reg v_s2;
    reg s2_sign;
    reg [7:0] s2_exp;
    reg [23:0] s2_mant_larger;
    reg [23:0] s2_mant_smaller_aligned;
    reg s2_eff_sub;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            v_s2                    <= 0;
            s2_sign                 <= 0;
            s2_exp                  <= 0;
            s2_mant_larger          <= 0;
            s2_mant_smaller_aligned <= 0;
            s2_eff_sub              <= 0;
        end else begin
            v_s2 <= v_s1;
            if (v_s1) begin
                s2_sign <= s1_sign_larger;
                s2_exp  <= s1_exp_larger;
                s2_eff_sub <= s1_eff_sub;
                s2_mant_larger <= s1_mant_larger;

                if (s1_exp_diff > 24)
                    s2_mant_smaller_aligned <= 24'd0;
                else
                    s2_mant_smaller_aligned <= s1_mant_smaller >> s1_exp_diff;
            end
        end
    end

    reg v_s3;
    reg s3_sign;
    reg [7:0] s3_exp;
    reg [24:0] s3_mant_res;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            v_s3        <= 0;
            s3_sign     <= 0;
            s3_exp      <= 0;
            s3_mant_res <= 0;
        end else begin
            v_s3 <= v_s2;
            if (v_s2) begin
                s3_sign <= s2_sign;
                s3_exp  <= s2_exp;
                if (s2_eff_sub)
                    s3_mant_res <= s2_mant_larger - s2_mant_smaller_aligned;
                else
                    s3_mant_res <= s2_mant_larger + s2_mant_smaller_aligned;
            end
        end
    end

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            valid_out <= 0;
            result <= 0;
        end else begin
            valid_out <= v_s3;
            if (v_s3) begin
                if (s3_mant_res == 0) begin
                    result <= 32'd0;
                end else if (s3_mant_res[24]) begin
                    result <= {s3_sign, s3_exp + 8'd1, s3_mant_res[23:1]};
                end else begin
                    if (s3_mant_res[23])      result <= {s3_sign, s3_exp, s3_mant_res[22:0]};
                    else if (s3_mant_res[22]) result <= {s3_sign, s3_exp - 8'd1, s3_mant_res[21:0], 1'b0};
                    else if (s3_mant_res[21]) result <= {s3_sign, s3_exp - 8'd2, s3_mant_res[20:0], 2'b0};
                    else if (s3_mant_res[20]) result <= {s3_sign, s3_exp - 8'd3, s3_mant_res[19:0], 3'b0};
                    else if (s3_mant_res[19]) result <= {s3_sign, s3_exp - 8'd4, s3_mant_res[18:0], 4'b0};
                    else result <= {s3_sign, s3_exp - 8'd5, s3_mant_res[17:0], 5'b0}; 
                end
            end
        end
    end

endmodule
