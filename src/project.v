//MANOUSOGIORGAKIS ASTERIOS 59047, PETKARIS MILTIADIS 59069, IOANNIS POURSANIDIS 59205, SIKALIDIS NIKOLAOS 59151, STAMPOULIS IOANNIS 59077, TSAKPINIS CHRISTOS 59031

`default_nettype none

module tt_um_traffic_light (
    input  wire [7:0] ui_in,    // Dedicated inputs
    output wire [7:0] uo_out,   // Dedicated outputs
    input  wire [7:0] uio_in,   // IOs: Input path
    output wire [7:0] uio_out,  // IOs: Output path
    output wire [7:0] uio_oe,   // IOs: Enable path (active high: 0=input, 1=output)
    input  wire       ena,      // always 1 when the design is powered, so you can ignore it
    input  wire       clk,      // clock
    input  wire       rst_n     // reset_n - low to reset
);

  // Input mapping
  wire       ped_req    = ui_in[0];     // Pedestrian crossing request button
  wire       emergency  = ui_in[1];     // Emergency override (All-Red)
  wire       night_mode = ui_in[2];     // Night caution mode (Flashing Yellow)
  wire [1:0] speed_sel  = ui_in[4:3];   // Tick prescaler: 00=1, 01=8, 10=2^16, 11=2^23 cycles
  wire       ext_main   = ui_in[5];     // Heavy main road traffic (extends Main Green)

  // FSM State encoding
  localparam [2:0] S_MAIN_GREEN  = 3'd0;
  localparam [2:0] S_MAIN_YELLOW = 3'd1;
  localparam [2:0] S_ALL_RED_1   = 3'd2;
  localparam [2:0] S_SIDE_GREEN  = 3'd3;
  localparam [2:0] S_SIDE_YELLOW = 3'd4;
  localparam [2:0] S_ALL_RED_2   = 3'd5;
  localparam [2:0] S_PED_WALK    = 3'd6;

  // Internal registers
  reg [22:0] presc_cnt;
  reg [2:0]  state;
  reg [3:0]  tick_cnt;
  reg        ped_latched;
  reg        blink;

  // Prescaler tick generation
  reg tick;
  always @(*) begin
    case (speed_sel)
      2'b00:   tick = 1'b1;                           // 1 clock cycle/tick (simulation/fast test)
      2'b01:   tick = (presc_cnt[2:0] == 3'd7);       // 8 clock cycles/tick (prescaler verification)
      2'b10:   tick = (presc_cnt[15:0] == 16'hFFFF);  // 65,536 cycles/tick (~6.5 ms @ 10 MHz)
      default: tick = (presc_cnt == 23'h7FFFFF);      // 8,388,608 cycles/tick (~0.84 s @ 10 MHz)
    endcase
  end

  wire [3:0] main_green_limit = ext_main ? 4'd9 : 4'd5; // 10 ticks vs 6 ticks

  // Sequential logic: prescaler, pedestrian latch, and FSM
  always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      presc_cnt   <= 23'd0;
      state       <= S_MAIN_GREEN;
      tick_cnt    <= 4'd0;
      ped_latched <= 1'b0;
      blink       <= 1'b0;
    end else begin
      // Prescaler and blink toggle
      if (tick) begin
        presc_cnt <= 23'd0;
        blink     <= ~blink;
      end else begin
        presc_cnt <= presc_cnt + 23'd1;
      end

      // Pedestrian request latch (captures pulses even between ticks)
      if (emergency || night_mode) begin
        ped_latched <= 1'b0;
      end else if ((state == S_ALL_RED_2) && tick && ped_latched) begin
        ped_latched <= 1'b0;
      end else if (ped_req && (state != S_PED_WALK)) begin
        ped_latched <= 1'b1;
      end

      // State transitions
      if (emergency || night_mode) begin
        state    <= S_ALL_RED_2;
        tick_cnt <= 4'd0;
      end else if (tick) begin
        case (state)
          S_MAIN_GREEN: begin
            if (tick_cnt >= main_green_limit) begin
              state    <= S_MAIN_YELLOW;
              tick_cnt <= 4'd0;
            end else begin
              tick_cnt <= tick_cnt + 4'd1;
            end
          end

          S_MAIN_YELLOW: begin
            if (tick_cnt >= 4'd1) begin
              state    <= S_ALL_RED_1;
              tick_cnt <= 4'd0;
            end else begin
              tick_cnt <= tick_cnt + 4'd1;
            end
          end

          S_ALL_RED_1: begin
            state    <= S_SIDE_GREEN;
            tick_cnt <= 4'd0;
          end

          S_SIDE_GREEN: begin
            if (tick_cnt >= 4'd3) begin
              state    <= S_SIDE_YELLOW;
              tick_cnt <= 4'd0;
            end else begin
              tick_cnt <= tick_cnt + 4'd1;
            end
          end

          S_SIDE_YELLOW: begin
            if (tick_cnt >= 4'd1) begin
              state    <= S_ALL_RED_2;
              tick_cnt <= 4'd0;
            end else begin
              tick_cnt <= tick_cnt + 4'd1;
            end
          end

          S_ALL_RED_2: begin
            if (ped_latched) begin
              state <= S_PED_WALK;
            end else begin
              state <= S_MAIN_GREEN;
            end
            tick_cnt <= 4'd0;
          end

          S_PED_WALK: begin
            if (tick_cnt >= 4'd3) begin
              state    <= S_MAIN_GREEN;
              tick_cnt <= 4'd0;
            end else begin
              tick_cnt <= tick_cnt + 4'd1;
            end
          end

          default: begin
            state    <= S_MAIN_GREEN;
            tick_cnt <= 4'd0;
          end
        endcase
      end
    end
  end

  // Output mapping:
  // uo_out[0]=main_red, uo_out[1]=main_yellow, uo_out[2]=main_green
  // uo_out[3]=side_red, uo_out[4]=side_yellow, uo_out[5]=side_green
  // uo_out[6]=ped_green, uo_out[7]=ped_red
  reg [7:0] uo_out_reg;
  always @(*) begin
    uo_out_reg = 8'b1000_1001; // Default safe state: All-Red
    if (emergency) begin
      uo_out_reg = 8'b1000_1001;
    end else if (night_mode) begin
      uo_out_reg = blink ? 8'b0001_0010 : 8'b0000_0000;
    end else begin
      case (state)
        S_MAIN_GREEN:  uo_out_reg = 8'b1000_1100;
        S_MAIN_YELLOW: uo_out_reg = 8'b1000_1010;
        S_ALL_RED_1:   uo_out_reg = 8'b1000_1001;
        S_SIDE_GREEN:  uo_out_reg = 8'b1010_0001;
        S_SIDE_YELLOW: uo_out_reg = 8'b1001_0001;
        S_ALL_RED_2:   uo_out_reg = 8'b1000_1001;
        S_PED_WALK:    uo_out_reg = 8'b0100_1001;
        default:       uo_out_reg = 8'b1000_1001;
      endcase
    end
  end

  assign uo_out  = uo_out_reg;
  assign uio_out = {4'b0000, ped_latched, state};
  assign uio_oe  = 8'b0000_1111; // uio[3:0] as debug outputs, uio[7:4] unused inputs

  // Prevent unused input warnings
  wire _unused = &{ena, ui_in[7:6], uio_in, 1'b0};

endmodule
