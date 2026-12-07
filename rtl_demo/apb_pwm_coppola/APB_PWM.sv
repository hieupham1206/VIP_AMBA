module APB_PWM
(
  input logic         PCLK,
  input logic         PRESETn,
  input logic [31:0]  PADDR,
  input logic         PSEL,
  input logic         PENABLE,
  input logic         PWRITE,
  input logic [31:0]  PWDATA,

  output logic        PREADY,
  output logic [31:0] PRDATA,
  output logic        PSLAVEERR,

  output logic [7:0]  PWM
);

  logic [31:0] period, pulse, enable, size;
  logic en0, en1, en2, en3;

  assign PREADY = 1'b1;

  always_ff @(posedge PCLK or negedge PRESETn) begin
    if (!PRESETn) period <= 32'd0;
    else if (en0) period <= PWDATA;
  end

  always_ff @(posedge PCLK or negedge PRESETn) begin
    if (!PRESETn) pulse <= 32'd0;
    else if (en1) pulse <= PWDATA;
  end

  always_ff @(posedge PCLK or negedge PRESETn) begin
    if (!PRESETn) size <= 32'd0;
    else if (en2) size <= {24'd0, PWDATA[7:0]};
  end

  always_ff @(posedge PCLK or negedge PRESETn) begin
    if (!PRESETn) enable <= 32'd0;
    else if (en3) enable <= {31'd0, PWDATA[0]};
  end

  always_comb begin
    case (PADDR[3:0])
      4'b0000: PRDATA = period;
      4'b0100: PRDATA = pulse;
      4'b1000: PRDATA = size;
      4'b1100: PRDATA = enable;
      default: PRDATA = 32'd0;
    endcase
  end

  always_comb begin
    en0 = 1'b0;
    en1 = 1'b0;
    en2 = 1'b0;
    en3 = 1'b0;
    PSLAVEERR = 1'b0;
    if (PSEL && PENABLE && PWRITE) begin
      case (PADDR[3:0])
        4'b0000: en0 = 1'b1;
        4'b0100: en1 = 1'b1;
        4'b1000: en2 = 1'b1;
        4'b1100: en3 = 1'b1;
        default: ;
      endcase
    end
  end

  PWM pwm(
    .PCLK(PCLK),
    .PRESETn(PRESETn),
    .period(period),
    .pulse(pulse),
    .size(size),
    .enable(enable),
    .PWM(PWM)
  );

endmodule
