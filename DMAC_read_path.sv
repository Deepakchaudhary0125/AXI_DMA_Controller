//===========================================================================
// -----DMAC READ REQUEST GENERATOR BLOCK-> Recieves ADDRESS from CMD Buffer 
//===========================================================================

module DMAC_read_req_gen(
input logic           clk,
input logic           rstn,

// from Command Buffer

input   logic [31:0]  src_add_in,
input   logic         src_add_valid,
output  logic         src_add_ready,

input logic[1:0] trans_func,

//To read initiator

output  logic [31:0]  read_add_out,
output  logic         read_req_valid,
input   logic         read_req_ready

);
typedef enum logic [1:0] {
      IDLE    = 2'b00,
      CAPTURE = 2'b01,
      FORWARD = 2'b10
} state_t;

state_t state;

logic [31:0] addr_reg;


always_ff @(posedge clk or negedge rstn) begin
    if(~rstn) begin
        state           <= IDLE;
        addr_reg        <= 32'h0;
        read_add_out   <= 32'h0;
        src_add_ready   <= 0;
        read_req_valid  <= 0;
    end else begin
      case(state)

          IDLE: begin
            src_add_ready   <= 1'b1;
            read_req_valid  <= 0;
            if(src_add_valid) begin
                addr_reg      <= src_add_in;
                src_add_ready <= 1'b0;
                state         <= CAPTURE;
            end
          end
          CAPTURE: begin
              read_add_out   <= addr_reg;
              read_data_valid <= 1'b1;
              state<= CAPTURE;
          end

          FORWARD: begin
            if(read_req_ready)begin
              read_req_valid <=1'b0;
              state<=IDLE;
            end
          end

      endcase
    end
end

endmodule 


//===========================================================================
// -----DMAC READ INITIATOR BLOCK->  Initiates AXI Read Transaction
//===========================================================================

module DMAC_read_initiator(

//
input   logic         clk,
input   logic         rstn,

// from Read Req generator
input   logic [31:0]  read_add_in,
input   logic         read_req_valid,
output  logic         read_req_ready,

input logic[1:0] trans_func,

// AXI Read Adrdress Channel
output  logic [31:0]  ARADDER,
output  logic         ARVALID,
input   logic         ARREADY
);

typedef enum logic [1:0] {
      IDLE       =   2'b00,
      SEND_ADDR  = 2'b01,
      WAIT_READY = 2'b10
} state_t;

state_t state;

always_ff @(posedge clk or negedge rstn) begin
    if(~rstn) begin
        state          <= IDLE;
        ARADDER        <= 32'h0;
        ARVALID        <= 0;
        read_req_ready <= 1'b1;
    end else begin
    case(state) 
      IDLE: begin
        state    <= SEND_ADDR;
        ARVALID  <= 1;
        if(read_req_valid) begin
          ARADDER          <= read_add_in;
          read_req_ready   <= 0;
          state            <= SEND_ADDR;
        end
      end
      
      SEND_ADDR: begin
        ARVALID  <= 1'b1;
        state    <= WAIT_READY;
      end

      WAIT_READY: begin
        if(ARREADY) begin
          ARVALID         <=1'b0;
          read_req_ready  <=1'b1;
          state           <= IDLE;
        end
      end
    endcase
  end
end
endmodule 



//===========================================================================
// -----DMAC READ HANDLE BLOCK-> Recieves Data from AXI READ DATA Channel---
//===========================================================================


module DMAC_read_handle(
  input logic       clk,
  input logic       rstn,

  // from AXI LITE DATA Channel

  input  logic [31:0] RDATA,
  input  logic        RVALID,
  input  logic [1:0]  RRESP,
  output logic        RREADY,

  // To DATA Buffer
  output logic [31:0] data_out,
  output logic        data_valid, 
  input  logic        data_ready

);

typedef enum logic [1:0] {
      IDLE       =    2'b00,
      WAIT_DATA  =    2'b01,
      FORWARD    =    2'b10
} state_t;

state_t state;

logic [31:0] data_reg;


always_ff @(posedge clk or negedge rstn) begin
    if(~rstn) begin
        state      <=WAIT_DATA;
        data_reg   <=32'h0;
        data_out   <= 32'h0;
        RREADY     <=0;
        data_valid <=0;
    end else begin
        case(state)
          IDLE: begin
              RREADY      <= 1;
              data_valid  <= 0;
              state       <= WAIT_DATA;
          end
          WAIT_DATA: begin
              if(RREADY && RVALID) begin
                RREADY    <=0;
                data_reg  <=RDATA;
              end else begin
                  if(RRSEP==0) begin
                    state <= FORWARD;
                  end else  begin
                    $display("[ERROR]: READ Transaction Failed with RRESP=%0b",RRESP);
                    state<=IDLE;
                  end
              end
              end
          FORWARD:begin
            data_out    <= data_reg;
            data_valid  <=1;

            if (data_ready) begin
                data_ready  <= 0;
                state       <= IDLE;
            end
          end

        endcase
    end
end

endmodule 