
module cmd_buffer(

//Clock and Reset
input logic clk,
input logic rstn,

//Addresses
input logic [31:0] cpu_src_add,         //Source addr from CPU
input logic [31:0] cpu_dest_add,        // Dest. addr from CPU
input logic [1:0] cpu_trans_func,

//Commands bw CPU and Buffer
input logic       cpu_cmd_valid,         //CPU has valid command for addressses
output reg        cpu_cmd_ready,         // Command buffer is ready

//CMD to DMAC Read Block
output logic [31:0] src_add_out,         // source address given to Read_gen
output logic        src_add_valid,       // address given is valid
input logic         src_add_ready,       // read_gen is ready to accept address

// Output for DMAC Write Block
output logic [31:0] dest_add_out,       // dest address given to write_gen
output logic        dest_add_valid,     // address given is valid
input  logic        dest_add_ready,     // write_gen is ready to accept address

//Transfer function to both Read and write bloc
output logic [1:0] trans_func_out      //trans func(00 for P->M : 01 for M->P)

);

// Registers to store incoming addresses

reg [31:0] src_addr_reg;
reg [31:0] dest_addr_reg;
reg [1:0] trans_func_reg;


typedef enum logic [1:0] { 
          IDLE        = 2'b00,
          VALID_ADDR  = 2'b01,
          WAIT_ACCEPT = 2'b10 } state_t;


state_t state,next_state;


always_ff @( posedge clk or negedge rstn ) begin 
  if(~rstn) begin
    state<=IDLE;
  end else begin
    state<=next_state;
  end
end

always_comb begin 
  next_state = state;

  case(state)
      IDLE: begin
          if(cpu_cmd_valid)
          next_state= VALID_ADDR;
      end

      VALID_ADDR: begin
        next_state=WAIT_ACCEPT;
      end

      WAIT_ACCEPT: begin
        if(src_add_ready && dest_add_ready) 
          next_state= IDLE;
      end
      default:next_state= IDLE;
  endcase
end

//output logic 

  always_ff @(posedge clk or negedge rstn) begin
    if (~rstn) begin
      src_add_out     <= 32'd0;
      dest_add_out    <= 32'd0;
      trans_func_out  <= 1'b0;
      src_add_reg    <= 32'd0;
      dest_add_reg   <= 32'd0;
      trans_func_reg  <= 1'b0;
      src_add_valid   <= 1'b0;
      dest_add_valid  <= 1'b0;
      cpu_cmd_ready   <= 1'b1;
    
    end else begin
      case(state)

          IDLE: begin
            src_add_valid   <= 1'b0;
            dest_add_valid  <= 1'b0;
            cpu_cmd_ready   <= 1'b1;

              if(cpu_cmd_valid) begin
                src_add_reg    <= cpu_src_add;
                dest_add_reg   <= cpu_dest_add;
                trans_func_reg  <= trans_func_out;
                cpu_cmd_ready   <= 1'b0; // Handshaking Complete !!

              end
          end

          VALID_ADDR: begin
              src_add_out     <= src_add_reg;
              dest_add_out    <= dest_add_reg;
              trans_func_out  <= trans_func_reg;
              src_add_valid   <= 1'b1;
              dest_add_valid  <= 1'b1;
              cpu_cmd_ready   <= 1'b0;
          end

          WAIT_ACCEPT: begin
            if (src_add_ready) begin
              src_add_valid   <= 1'b0;
            end
            if(dest_add_ready) begin
              dest_add_valid  <= 1'b0;
            end

          end

      endcase
    end
  end
endmodule 


