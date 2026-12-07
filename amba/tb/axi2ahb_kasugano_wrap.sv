// Phan noi byte lane giua bus 32 bit va bridge AXI->AHB 64 bit cua KasuganoSoraaa.

`ifndef AXI2AHB_KASUGANO_WRAP_SV
`define AXI2AHB_KASUGANO_WRAP_SV

module axi2ahb_kasugano_wrap #(
  parameter int ID_WIDTH = 4    // <= 8 (ID cua bridge la 8 bit)
)(
  input  logic                clk,
  input  logic                rst_n,
  // AXI4 slave, du lieu 32 bit
  input  logic [ID_WIDTH-1:0] awid,
  input  logic [31:0]         awaddr,
  input  logic [7:0]          awlen,
  input  logic [2:0]          awsize,
  input  logic [1:0]          awburst,
  input  logic                awvalid,
  output logic                awready,
  input  logic [31:0]         wdata,
  input  logic [3:0]          wstrb,
  input  logic                wlast,
  input  logic                wvalid,
  output logic                wready,
  output logic [ID_WIDTH-1:0] bid,
  output logic [1:0]          bresp,
  output logic                bvalid,
  input  logic                bready,
  input  logic [ID_WIDTH-1:0] arid,
  input  logic [31:0]         araddr,
  input  logic [7:0]          arlen,
  input  logic [2:0]          arsize,
  input  logic [1:0]          arburst,
  input  logic                arvalid,
  output logic                arready,
  output logic [ID_WIDTH-1:0] rid,
  output logic [31:0]         rdata,
  output logic [1:0]          rresp,
  output logic                rlast,
  output logic                rvalid,
  input  logic                rready,
  // AHB-Lite master, du lieu 32 bit
  output logic [31:0]         haddr,
  output logic [1:0]          htrans,
  output logic                hwrite,
  output logic [2:0]          hsize,
  output logic [2:0]          hburst,
  output logic [3:0]          hprot,
  output logic                hmastlock,
  output logic [31:0]         hwdata,
  input  logic [31:0]         hrdata,
  input  logic                hready,
  input  logic                hresp
);

  typedef struct { logic [31:0] addr; logic [7:0] len; logic [2:0] size; logic [1:0] burst; logic [7:0] id; } ax_t;

  // dia chi beat i cua burst (AXI4 A3.4.1)
  function automatic logic [31:0] beat_addr(ax_t a, int unsigned i);
    int unsigned nb = 1 << a.size;
    logic [31:0] al = (a.addr / nb) * nb;
    case (a.burst)
      2'b00:   return a.addr;
      2'b10: begin
        int unsigned wb   = nb * (a.len + 1);
        logic [31:0] base = (a.addr / wb) * wb;
        return base + ((al - base + i * nb) % wb);
      end
      default: return (i == 0) ? a.addr : al + i * nb;
    endcase
  endfunction

  // dat lane 32 <-> 64 bit phia AXI
  ax_t         aw_q[$], ar_q[$];
  int unsigned wbeat, rbeat;
  logic        w_have, w_hi_r, r_hi_r;
  logic [7:0]  w_id_r;

  always @(posedge clk) begin
    if (!rst_n) begin
      aw_q.delete();  ar_q.delete();
      wbeat = 0;  rbeat = 0;
    end else begin
      if (awvalid && awready) aw_q.push_back('{awaddr, awlen, awsize, awburst, 8'(awid)});
      if (arvalid && arready) ar_q.push_back('{araddr, arlen, arsize, arburst, 8'(arid)});
      if (wvalid && wready) begin
        if (wlast) begin void'(aw_q.pop_front()); wbeat = 0; end else wbeat++;
      end
      if (rvalid && rready && ar_q.size() > 0) begin
        if (rlast) begin void'(ar_q.pop_front()); rbeat = 0; end else rbeat++;
      end
    end
    w_have <= rst_n && aw_q.size() > 0;
    if (aw_q.size() > 0) begin w_hi_r <= beat_addr(aw_q[0], wbeat) >> 2; w_id_r <= aw_q[0].id; end
    if (ar_q.size() > 0) r_hi_r <= beat_addr(ar_q[0], rbeat) >> 2;
  end

  // beat W doi AW cua burst cua no
  wire        w_hi  = w_hi_r;
  wire [7:0]  w_id  = w_id_r;
  wire        br_wvalid = wvalid && w_have;
  wire        br_wready;
  assign wready = br_wready && w_have;
  wire [63:0] br_wdata = w_hi ? {wdata, 32'h0} : {32'h0, wdata};
  wire [7:0]  br_wstrb = w_hi ? {wstrb, 4'h0}  : {4'h0, wstrb};
  wire [63:0] br_rdata;
  wire [7:0]  br_bid, br_rid;
  assign rdata = r_hi_r ? br_rdata[63:32] : br_rdata[31:0];
  assign bid   = br_bid[ID_WIDTH-1:0];
  assign rid   = br_rid[ID_WIDTH-1:0];

  // lane 64 -> 32 bit phia AHB
  wire [63:0] br_hwdata;
  wire [1:0]  br_htrans;
  logic       dp_hi;
  always @(posedge clk)
    if (!rst_n) dp_hi <= 1'b0;
    else if (hready && br_htrans[1]) dp_hi <= haddr[2];
  assign htrans = br_htrans;
  assign hwdata = dp_hi ? br_hwdata[63:32] : br_hwdata[31:0];
  assign hprot  = 4'b0001;   // truy cap du lieu (bridge khong co output HPROT)

  axi2ahb_bridge_top u_bridge (
    .aclk(clk), .aresetn(rst_n), .hclk(clk), .hresetn(rst_n),
    .awid(8'(awid)), .awaddr(awaddr), .awlen(awlen), .awsize(awsize), .awburst(awburst),
    .awvalid(awvalid), .awready(awready),
    .wid(w_id), .wdata(br_wdata), .wstrb(br_wstrb), .wlast(wlast), .wvalid(br_wvalid), .wready(br_wready),
    .arid(8'(arid)), .araddr(araddr), .arlen(arlen), .arsize(arsize), .arburst(arburst),
    .arvalid(arvalid), .arready(arready),
    .bid(br_bid), .bresp(bresp), .bvalid(bvalid), .bready(bready),
    .rid(br_rid), .rdata(br_rdata), .rresp(rresp), .rlast(rlast), .rvalid(rvalid), .rready(rready),
    .haddr(haddr), .htrans(br_htrans), .hwrite(hwrite), .hsize(hsize), .hburst(hburst),
    .hwdata(br_hwdata), .hbusreq(), .hlock(hmastlock),
    .hrdata({hrdata, hrdata}), .hready(hready), .hresp({1'b0, hresp}), .hgrant(1'b1), .hmaster(4'b0000)
  );

endmodule : axi2ahb_kasugano_wrap

`endif // AXI2AHB_KASUGANO_WRAP_SV
