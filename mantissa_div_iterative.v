module mantissa_div_iterative (
    input  wire        clk,
    input  wire        rst_n,
    input  wire        start,           
    input  wire [47:0] dividend,    
    input  wire [23:0] divisor,     
    output reg         idle,            
    output reg         done,            
    output reg  [24:0] quotient_out 
);

    localparam IDLE   = 2'b00;
    localparam DIVIDE = 2'b01;
    localparam DONE   = 2'b10;

    reg [1:0] state;
    reg [4:0] count;                
    // FIXED: Increased to 49 bits to prevent losing the MSB during left shifts
    reg [48:0] partial_remainder; 
    reg [24:0] quotient;
    
    // FIXED: Compare aligned slices correctly
    wire [24:0] sub_result = partial_remainder[48:24] - {1'b0, divisor};

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state <= IDLE;
            count <= 0;
            partial_remainder <= 0;
            quotient <= 0;
            done <= 0;
            idle <= 1;
            quotient_out <= 0;
        end else begin
            case (state)
                IDLE: begin
                    done <= 0;
                    idle <= 1;
                    if (start) begin
                        idle <= 0;
                        partial_remainder <= {1'b0, dividend}; // Pad extra bit
                        quotient <= 0;
                        count <= 5'd24; 
                        state <= DIVIDE;
                    end
                end

                DIVIDE: begin
                    // FIXED: Evaluate standard Restoring Division Logic accurately
                    if (partial_remainder[48:24] >= {1'b0, divisor}) begin
                        partial_remainder <= {sub_result[23:0], partial_remainder[23:0], 1'b0};
                        quotient <= {quotient[23:0], 1'b1};
                    end else begin
                        partial_remainder <= {partial_remainder[47:0], 1'b0};
                        quotient <= {quotient[23:0], 1'b0};
                    end

                    if (count == 0) begin
                        state <= DONE;
                    end else begin
                        count <= count - 1;
                    end
                end

                DONE: begin
                    done <= 1;
                    quotient_out <= quotient;
                    state <= IDLE;
                end
                
                default: state <= IDLE;
            endcase
        end
    end
endmodule