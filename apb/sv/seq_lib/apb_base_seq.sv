// Class co so cua cac sequence APB.

`ifndef APB_BASE_SEQ_SV
`define APB_BASE_SEQ_SV

class apb_base_seq extends uvm_sequence #(apb_seq_item);

  `uvm_object_utils(apb_base_seq)

  apb_agent_cfg cfg;   // cau hinh cua agent (lay tu sequencer)

  function new(string name = "apb_base_seq");
    super.new(name);
  endfunction

  // Cau hinh cua agent ma sequencer cua no dang chay sequence nay (null neu khong co)
  function apb_agent_cfg get_cfg();
    apb_master_sequencer msqr;
    apb_slave_sequencer  ssqr;
    if (cfg == null && m_sequencer != null) begin
      if ($cast(msqr, m_sequencer))      cfg = msqr.cfg;
      else if ($cast(ssqr, m_sequencer)) cfg = ssqr.cfg;
    end
    return cfg;
  endfunction

  function int unsigned data_width();
    return (get_cfg() == null) ? 32 : cfg.data_width;
  endfunction

  // PSTRB bat tat ca byte lane cua bus
  function bit [APB_MAX_STRB_WIDTH-1:0] full_strb();
    return (1 << (data_width() / 8)) - 1;
  endfunction

  // Item theo kich thuoc bus cua agent (constraint can dia chi va PSTRB)
  function apb_seq_item new_item(string name = "item");
    apb_seq_item it = apb_seq_item::type_id::create(name);
    it.data_width = data_width();
    if (get_cfg() != null) it.addr_width = cfg.addr_width;
    return it;
  endfunction

endclass : apb_base_seq

`endif // APB_BASE_SEQ_SV
