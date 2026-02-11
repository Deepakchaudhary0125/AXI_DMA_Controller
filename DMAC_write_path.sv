// ============================================================================
// DMAC WRITE REQUEST GENERATOR
// ============================================================================

module DMAC_write_req_gen(
  input logic clk,
  input logic rstn,


  // Command Buffer 
  input logic [31:0]    dest_add_in,
  input  logic          dest_add_valid,
  output logic          dest_add_ready,

  // from DATA Buffer
  input logic [31:0]    write_data_in,
  input logic           write_data_valid,
  output logic          write_data_ready,

  //to Write Initiator
  output logic [31:0]   write_data_out,
  output logic [31:0]   write_add_out,
  output logic          write_req_valid,
  input logic           write_req_ready,

  input  logic [1:0]    trans_func
  
);

typedef enum logic [2:0] {
          IDLE      = 3'b000,
          WAIT_ADDR = 3'b001,
          WAIT_DATA = 3'b010,
          HAVE_BOTH = 3'b011,
          FORWARD   = 3'b0100
} state_t;

state_t state;

logic [31:0] data_reg;
logic [31:0] addr_reg;
logic        have_addr;     // flag to check addr
logic        have_data;     // flag to check data


always_ff @(posedge clk or negedge rstn) begin
      if(~rstn) begin
            state            <= IDLE;
            addr_reg         <= 32'h0;
            data_reg         <= 32'h0;
            write_add_out   <= 32'h0;
            write_data_out   <= 32'h0;
            write_req_valid  <= 1'b0;
            dest_add_ready  <= 1'b0;
            write_data_ready <= 1'b0;
            have_addr        <= 1'b0;
            have_data        <= 1'b0;
      end else begin
          case(state)
            IDLE: begin
                dest_add_ready <= 1;
                write_data_ready <=1;
                have_addr        <= 1'b0;
                have_data        <= 1'b0;
                
                if(dest_add_valid && write_data_valid) begin
                  dest_add_ready   <= 1'b0;
                  write_data_ready  <= 1'b0;
                  have_data         <=1;
                  have_addr         <=1;
                  addr_reg          <=dest_add_in;
                  data_reg          <= write_data_in;
                  state             <=HAVE_BOTH;
                end else if (dest_add_valid) begin
                  dest_add_ready   <= 1'b0;
                  have_addr         <=1;
                  addr_reg          <=dest_add_in;
                  state             <= WAIT_DATA;
                end else if (write_data_valid) begin
                  write_data_ready  <= 1'b0;
                  have_data         <=1;
                  data_reg          <= write_data_in;
                  state             <= WAIT_ADDR;
                end
            end 
            WAIT_ADDR:begin
              dest_add_ready <=1;
                if(dest_add_valid) begin
                    addr_reg        <= dest_add_in;
                    have_addr       <=1;
                    dest_add_ready <=0;
                    state           <= HAVE_BOTH;
                end
            end

            WAIT_DATA:begin
              write_data_ready <=1;
                if(write_data_valid) begin
                    data_reg        <= write_data_in;
                    have_data       <=1;
                    write_data_ready<=0;
                    state           <= HAVE_BOTH;
                end
              
            end

            HAVE_BOTH:begin
                write_data_out  <= data_reg;
                write_add_out  <= addr_reg;
                write_req_valid <=  1;
                state           <=FORWARD;
            end

            FORWARD:begin
                if(write_req_ready) begin
                  write_req_valid <=  0;
                  state           <=IDLE;
                end
            end
          endcase
      end
    end

endmodule 

// ============================================================================
// DMAC WRITE Initiator 
// ============================================================================

module DMAC_write_initiator(
  input logic clk,
  input logic rstn,

  //from Write Req Gen
  input logic [31:0]  write_add_in,
  input logic [31:0]  write_data_in,
  input logic         write_req_valid,
  output logic        write_req_ready,


  // to AXI WADDR Channel
  output logic [31:0] AWADDR,
  output logic        AWVALID,
  input  logic        AWREADY,

  // to AXI WDATA Channel
  output logic [31:0] WDATA,
  output logic        WVALID,
  input  logic        WREADY,

  input  logic [1:0]  trans_func

);

typedef enum logic [2:0] { 
      IDLE          = 3'd0,
      SEND_ADDR     = 3'd1,
      WAIT_AW_READY = 3'd2,
      SEND_DATA     = 3'd3,
      WAIT_W_READY  = 3'd4,
      DONE          = 3'd5
} state_t;

logic [31:0] data_reg;
logic [31:0] addr_reg;

always_ff @(posedge clk or negedge rstn) begin
        if(~rstn) begin
          data_reg  <=32'h0;
          addr_reg  <=32'h0;
          AWADDER   <=32'h0;
          WDATA     <=32'h0;
          AWVALID   <=0;
          WVALID    <=0;
        end else begin
          case(state)
            IDLE: begin
                write_req_ready  <= 1;
                AWREADY          <=0;
                WREADY           <=0;

                if(write_req_valid) begin
                    addr_reg        <= write_add_in;
                    data_reg        <= write_data_in;
                    write_req_ready <= 0;
                    state           <= SEND_ADDR;
                end
            end

            SEND_ADDR: begin
              AWADDER   <= addr_reg;
              AWVALID   <= 1;
              state     <= WAIT_AW_READY;

            end

            WAIT_AW_READY: begin
                if(AWREADY) begin
                  AWVALID <= 0;
                  state <= SEND_DATA;
                end
            end

            SEND_DATA: begin
                WDATA  <= data_reg;
                WVALID <=1;
                state <= WAIT_W_READY;
            end


            WAIT_W_READY: begin
              if(WREADY) begin
                WVALID  <= 0;
                state   <= DONE;
              end

            end

            DONE:begin
                state            <= IDLE;
                write_req_ready  <=1;
            end
          endcase
        end
end

endmodule 

// ============================================================================
// DMAC WRITE HANDLE
// ============================================================================

module DMAC_write_handle(
  input logic         clk,
  input logic         rstn,

  //Response from AXI Channel 
  input logic         BVALID,
  input logic [1:0]   BRESP,
  output logic        BREADY,

  // status signal
  output logic        write_complete,
  output logic        write_error
);
typedef enum logic [1:0] { 
      IDLE            = 2'd0,
      WAIT_RESPONSE   = 2'd1,
      CHECK_RESPONSE  = 2'd2
} state_t;

always_ff @( posedge clk or negedge rstn ) begin 
    if(~rstn) begin
        write_complete  <=0;
        write_error    <=0;
        BREADY   <=0; 
    end else begin
        case(state)
            IDLE: begin
              BREADY  <=1;
              write_complete <= 1'b0;
              write_error    <= 1'b0;
              state<= WAIT_RESPONSE;
            end

            WAIT_RESPONSE: begin
              if(BVALID && BREADY)
              state<= CHECK_RESPONSE;
            end

            CHECK_RESPONSE: begin
              if (BRESP == 2'b00) begin  // OKAY
                write_complete <= 1'b1;
                write_error    <= 1'b0;
                $display("[INFO] Write completed successfully");
              end else begin
                  write_complete <= 1'b0;
                  write_error    <= 1'b1;
                  $display("[ERROR] Write failed with BRESP=%b", BRESP);

              end
            end
         endcase
    end
end
endmodule 