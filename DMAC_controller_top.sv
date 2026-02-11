module dmac_controller_top(
input logic clk,
input logic rstn,

//=======================================
// -----------CPU Interface--------------
//=======================================

input   logic [31:0] cpu_src_add,
input   logic [31:0] cpu_dest_add,
input   logic [1:0]  trans_func,
input   logic        cpu_cmd_valid,
output  logic        cpu_cmd_ready,

//=======================================
// ----AXI read Slave to Peripheral -----
//=======================================

output logic [31:0] AR_ADDER_PERIPH,
input  logic        AR_READY_PERIPH,
output logic        AR_VALID_PERIPH,

input  logic [31:0] R_DATA_PERIPH,
output logic        R_READY_PERIPH,
input  logic        R_VALID_PERIPH,
input  logic [1:0]  RRESP_PERIPH,

//=======================================
// ----AXI Write Slave to Memory--------
//=======================================

output logic [31:0]  AW_ADDR_RAM,
output logic         AW_VALID_RAM,
input  logic         AW_READY_RAM,

output logic [31:0]  W_DATA_RAM,
output logic         W_VALID_RAM,
input  logic         W_READY_RAM,

input  logic [1:0]  B_RESP_RAM,
input  logic        B_VALID_RAM,
output logic        B_READY_RAM,

//=======================================
//-------Status Signals-----------------
//=======================================

output logic        transfer_active,
output logic        transfer_complete,
output logic        transfer_error

);

 // ========================================================================
    // Internal Signal Declarations
    // ========================================================================

//CMD Buffer to DMAC Read
 logic [31:0] cmd_to_read_addr;
 logic        cmd_to_read_valid;
 logic        cmd_to_read_ready;

 //CMD Buffer to DMAC Write
 logic [31:0] cmd_to_write_addr;
 logic        cmd_to_write_valid;
 logic        cmd_to_write_ready;

 //transfer function

 logic [1:0] trans_func;

 //Read Request Generator to Read initiator

 logic [31:0] read_req_to_init_addr;
 logic        read_req_to_init_valid;
 logic        read_req_to_init_ready;

 // Read Initiator to AXI Read Slave (Peripheral)
 logic [31:0] read_init_ARADDER;
 logic        read_init_ARVALID;
 logic        read_init_ARREADY;

 // AXI Read Slave  to Read Handle
 logic [31:0] axi_read_RDATA;
 logic        axi_read_RVALID;
 logic  [1:0] axi_read_RRESP;
 logic        axi_read_RREADY;

 //Read Handle to DATA Buffer
logic [31:0]  read_handle_to_buf_data;
logic         read_handle_to_buf_ready;
logic         read_handle_to_buf_valid;

 //DATA buffer to Write Request Generator
logic [31:0]  data_buf_to_write_req_data;
logic         data_buf_to_write_req_valid;  
logic         data_buf_to_write_req_ready;  


 // Write Request Generator to Write Initiator 
logic [31:0] write_req_to_init_addr;
logic [31:0] write_req_to_init_data;
logic        write_req_to_init_valid;
logic        write_req_to_init_ready;


 //Write Initiator to AXI Write Slave (RAM)
logic [31:0]  write_init_AWADDR;
logic         write_init_AWVALID;
logic         write_init_AWREADY;

logic [31:0]  write_init_WDATA;
logic         write_init_WVALID;
logic         write_init_WREADY;



 // AXI Write Slave (RAM) to Write Handle

logic [1:0]  axi_BRESP;
logic        axi_BREADY;
logic        axi_BVALID;

 // Write Handle Status

logic        write_complete_sig;
logic        write_error_sig;

 // Buffer Status
logic  buffer_full;
logic buffer_empty;


//========================================
//--------Module Instantiation------------
//========================================

    // ------------------------------------------------------------------------
    // DMAC BUFFER STAGE
    // ------------------------------------------------------------------------

cmd_buffer inst_cmd_buffer(
    .clk(clk),
    .rstn(rstn),
    .cpu_src_add(cpu_src_add),
    .cpu_dest_add(cpu_dest_add),
    .cpu_trans_func(trans_func),
    .cpu_cmd_valid(cpu_cmd_valid),
    .cpu_cmd_ready(cpu_cmd_ready),
    .src_add_out(cmd_to_read_addr),
    .src_add_valid(cmd_to_read_valid),
    .src_add_ready(cmd_to_read_ready),
    .dest_add_out(cmd_to_write_addr),
    .dest_add_valid(cmd_to_write_valid),
    .dest_add_ready(cmd_to_write_ready),
    .trans_func_out(trans_func)

);

data_buffer  inst_data_buffer(
    .clk(clk),
    .rstn(rstn),
    .read_data_in(read_handle_to_buf_data),
    .read_data_valid(read_handle_to_buf_valid),
    .read_data_ready(read_handle_to_buf_ready),
    .write_data_out(data_buf_to_write_req_data),
    .write_data_valid(data_buf_to_write_req_valid),
    .write_data_ready(data_buf_to_write_req_ready),
    .buffer_full(buffer_full),
    .buffer_empty(buffer_empty)


);
    // ------------------------------------------------------------------------
    // DMAC Read Path
    // ------------------------------------------------------------------------

DMAC_read_req_gen inst_read_req_gen(
        .clk(clk),
        .rstn(rstn),
        .src_add_in(cmd_to_read_addr),
        .src_add_ready(cmd_to_read_ready),
        .src_add_valid(cmd_to_read_valid),
        .trans_func(trans_func),
        .read_add_out(read_req_to_init_addr),
        .read_add_ready(read_req_to_init_ready),
        .read_add_valid(read_req_to_init_valid)
);

DMAC_read_initiator inst_read_initiator(
        .clk(clk),
        .rstn(rstn),
        .read_add_in(read_req_to_init_addr),
        .read_req_ready(read_req_to_init_ready),
        .read_req_valid(read_req_to_init_valid),
        .ARADDER(read_init_ARADDER),
        .ARREADY(read_init_AREADY),
        .ARVALID(read_init_ARVALID)

);

DMAC_read_handle  inst_read_handle(
        .clk(clk),
        .rstn(rstn),
        .RDATA(axi_read_RDATA),
        .RVALID(axi_read_RVALID),
        .RREADY(axi_read_RREADY),
        .RRESP(axi_read_RRESP),
        .data_out(read_handle_to_buf_data),
        .data_ready(read_handle_to_buf_ready),
        .data_valid(read_handle_to_buf_valid)

);
    // ------------------------------------------------------------------------
    // DMAC WRITE PATH
    // ------------------------------------------------------------------------


DMAC_write_req_gen inst_write_req_gen(
        .clk(clk),
        .rstn(rstn),
        .trans_func(trans_func),
        .dest_add_in(cmd_to_write_addr),
        .dest_add_ready(cmd_to_write_ready),
        .dest_add_valid(cmd_to_write_valid),
        .write_data_in(data_buf_to_write_req_data),
        .write_data_valid(data_buf_to_write_req_valid),
        .write_data_ready(data_buf_to_write_req_ready),
        .write_data_out(write_req_to_init_data),
        .write_add_out(write_req_to_init_addr),
        .write_req_ready(write_req_to_init_ready),
        .write_req_valid(write_req_to_init_valid)

);

DMAC_write_initiator inst_write_initiator(
    .clk(clk),
    .rstn(rstn),
    .write_add_in(write_req_to_init_addr),
    .write_data_in(write_req_to_init_data),
    .write_req_valid(write_req_to_init_valid),
    .write_req_ready(write_req_to_init_ready),
    .trans_func(trans_func),
    .AWADDER(write_init_AWADDR),
    .AWREADY(write_init_AWREADY),
    .AWVALID(write_init_AWVALID),
    .WDATA(write_init_WDATA),
    .WREADY(write_init_WREADY),
    .WVALID(write_init_WVALID),

);

DMAC_write_handle  inst_write_handle(

    .clk(clk),
    .rstn(rstn),
    .BRESP(axi_BRESP),
    .BVALID(axi_BVALID),
    .BREADY(axi_BREADY),
    .write_complete(write_complete_sig),
    .write_error(write_error_sig)
);

   // ========================================================================
    // AXI Interface Connections to External Modules
    // ========================================================================

// AXI read to Peripheral
assign AR_ADDER_PERIPH = read_init_ARADDER;
assign read_init_ARREADY = AR_READY_PERIPH;
assign AR_ADDER_PERIPH = read_init_ARADDER;

assign axi_read_RDATA   = R_DATA_PERIPH;
assign axi_read_RVALID  = R_VALID_PERIPH;
assign axi_read_RRESP   = R_RESP_PERIPH;
assign R_READY_PERIPH   = axi_read_RREADY;

// Write Interface to RAM
assign AW_ADDR_RAM       = write_init_AWADDR;
assign AW_VALID_RAM      = write_init_AWVALID;
assign write_init_AWREADY = AW_READY_RAM;

assign W_DATA_RAM        = write_init_WDATA;
assign W_VALID_RAM       = write_init_WVALID;
assign write_init_WREADY = W_READY_RAM;

assign axi_write_BVALID  = B_VALID_RAM;
assign axi_write_BRESP   = B_RESP_RAM;
assign B_READY_RAM       = axi_write_BREADY;

//Status Signal

assign transfer_active   = !buffer_empty || cmd_to_read_valid || cmd_to_write_valid;
assign transfer_complete = write_complete_sig;
assign transfer_error    = write_error_sig;

endmodule