module data_buffer(
input logic clk, 
input llogic rstn,

// Signals from Read Path
input  logic [31:0] read_data_in,      // Data from Read Operation
input  logic        read_data_valid,          // Valid data sent to Buffer
output logic        read_data_ready,          // Buffer ready to accept data

// Signals to Write Path
output logic [31:0] write_data_out,     // Data for Write Operation
output logic        write_data_valid,          // Valid Data
input  logic        write_data_ready,          // Write block ready for Data

// Buffer Status
output logic      buffer_full,
output logic      buffer_empty

);

parameter DEPTH = 16;
logic [31:0] data_mem [0:DEPTH-1];      // 16 memory locations (32 bits each)

logic[$clog2(DEPTH):0] write_ptr;       // 4 bit pointer to write address 
logic[$clog2(DEPTH):0] read_ptr;        // 4 bit pointer to read  address 

logic [$clog2(DEPTH):0] count;

assign buffer_empty =(count==0);
assign buffer_full = (count==DEPTH);

assign read_data_ready  = ~buffer_full;
assign write_data_valid = ~buffer_empty;

// Write data to buffer (from Read Handler)
always_ff @(posedge clk or negedge rstn) begin
  if(~rstn) begin
    write_ptr <= 4'd0;
    for(int i=0; i<DEPTH; i++) begin
        data_mem[i]<=32'h0;
    end 
  end else begin
      if(read_data_ready &&  read_data_valid) begin
        data_mem[write_ptr[$clog2(DEPTH)-1:0]] <= read_data_in;
        write_ptr <= write_ptr+1;
      end
  end
end

// Read data From buffer for Write bLock

always_ff @(posedge clk or negedge rstn) begin
  if(~rstn) begin
    read_ptr <= 4'd0;
    write_data_out<= 32'h0;
  end else begin
      if(write_data_ready &&  write_data_valid) begin
        write_data_out <= data_mem[read_ptr[$clog2(DEPTH)-1:0]];
        read_ptr       <= read_ptr+1;
      end
      else
        write_data_out <= data_mem[read_ptr[$clog2(DEPTH)-1:0]];
  end
end

// Count Management 
always_ff @(posedge clk or negedge rstn) begin
    if (~rstn) begin
      count <=4'd0;
    end else begin
      case({read_data_valid && read_data_ready, write_data_valid && write_data_ready})
      2'b00: count = count + 1;  // write into buffer
      2'b01: count = count - 1;  // Read from buffer
      2'b10: count = count;      // Do Nothing
      2'b11: count =count;       // Do Nothing
      endcase
    end
end

endmodule 