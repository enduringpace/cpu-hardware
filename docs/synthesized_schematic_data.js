(function () {
  const mappedCore = {
    id: 'mapping',
    label: '全核资源',
    width: 1850,
    height: 574,
    nodes: [
      { id: 'pc_select', type: 'mux', x: 127, y: 125, w: 43, h: 75, name: 'pc_select', caption: 'MUX',
        pins: { left: [['seq', '0', 18], ['target', '1', 54]], right: [['out', 'Y', 31]], top: [['sel', 'S', 24]] } },
      { id: 'pc_reg', type: 'reg', x: 204, y: 122, w: 82, h: 77, name: 'pc_reg', caption: 'FDRE × 32',
        pins: { left: [['d', 'D', 34], ['en', 'CE', 58]], right: [['q', 'Q', 34]], top: [['clk', 'C', 33]] } },
      { id: 'pc_increment', type: 'block', x: 339, y: 86, w: 106, h: 31, name: 'pc_plus4', caption: 'LUT + CARRY',
        pins: { left: [['pc', 'PC', 15]], right: [['sum', 'Σ', 15]] } },
      { id: 'imem', type: 'ram', x: 339, y: 156, w: 106, h: 75, name: 'imem', caption: 'BRAM',
        pins: { left: [['addr', 'ADDR', 24], ['en', 'EN', 49]], right: [['instr', 'DO', 24]], top: [['clk', 'CLK', 30]] } },
      { id: 'req_pc', type: 'reg', x: 339, y: 265, w: 106, h: 76, name: 'req_pc_reg', caption: 'FDRE × 32',
        pins: { left: [['d', 'D', 25], ['en', 'CE', 50]], right: [['q', 'Q', 25]], top: [['clk', 'C', 30]] } },
      { id: 'fetch_queue', type: 'reg', x: 493, y: 152, w: 101, h: 98, name: 'fetch_queue', caption: 'FDRE + LUT',
        pins: { left: [['instr', 'IR', 28], ['pc', 'PC', 54]], right: [['q', 'IR', 28], ['pc_out', 'PC', 58]],
          top: [['clk', 'C', 30]] } },
      { id: 'decoder', type: 'block', x: 639, y: 152, w: 82, h: 86, name: 'if_id_decode', caption: 'FDRE + LUT',
        pins: { left: [['instr', 'IR', 28], ['pc', 'PC', 58]], right: [['ctl', 'CTL', 28], ['pc_out', 'PC', 58]],
          top: [['clk', 'C', 36]], bottom: [['raddr', 'RA', 36]] } },
      { id: 'forward_ctl', type: 'lut', x: 631, y: 277, w: 91, h: 65, name: 'fwd_select', caption: 'LUT',
        pins: { left: [['deps', 'MATCH', 30]], right: [['sel', 'SEL', 32]] } },
      { id: 'regfile', type: 'ram', x: 630, y: 390, w: 107, h: 99, name: 'gpr', caption: 'LUTRAM / FDRE',
        pins: { left: [['wr', 'WD', 25]], right: [['rd', 'RD', 45]], top: [['raddr', 'RA', 45], ['clk', 'CLK', 74]] } },
      { id: 'forward_mux', type: 'mux', x: 799, y: 312, w: 61, h: 160, name: 'src_select', caption: 'MUX × 2',
        pins: { left: [['ex', 'EX', 24], ['mem', 'MEM', 57], ['wb', 'WB', 90], ['rf', 'RF', 123]],
          right: [['out', 'Y', 70]], top: [['sel', 'S', 29]] } },
      { id: 'id_ex', type: 'reg', x: 897, y: 130, w: 110, h: 101, name: 'id_ex_reg', caption: 'FDRE bank',
        pins: { left: [['ctl', 'CTL', 26], ['src', 'SRC', 55], ['pc', 'PC', 70]], right: [['q', 'Q', 26]], top: [['clk', 'C', 30]],
          bottom: [['mdu_sel', 'MDU', 73]] } },
      { id: 'branch', type: 'lut', x: 1087, y: 76, w: 103, h: 56, name: 'branch_ctl', caption: 'LUT + CARRY',
        pins: { left: [['ex', 'EX', 8], ['fire', 'FIRE', 32]], right: [['target', 'TGT', 6], ['link', 'LINK', 17],
          ['redirect', 'REDIR', 28], ['is_link', 'LINK_EN', 39], ['next_pc', 'NEXT', 50]] } },
      { id: 'alu', type: 'block', x: 1087, y: 161, w: 103, h: 61, name: 'alu', caption: 'LUT + CARRY',
        pins: { left: [['ex', 'OP', 16]], right: [['y', 'Y', 16]] } },
      { id: 'mdu', type: 'block', x: 1087, y: 298, w: 105, h: 90, name: 'mdu_iter', caption: 'LUT + FDRE + CARRY',
        pins: { left: [['ex', 'REQ', 39]], right: [['y', 'RSP', 39]], top: [['clk', 'C', 30]] } },
      { id: 'ex_result', type: 'mux', x: 1238, y: 145, w: 48, h: 100, name: 'ex_result', caption: 'MDU > LINK > ALU',
        pins: { left: [['alu', 'ALU', 32], ['link', 'LINK', 53], ['mdu', 'MDU', 76]], right: [['y', 'Y', 38]],
          top: [['link_sel', 'L', 24]], bottom: [['sel', 'M', 24]] } },
      { id: 'ex_mem', type: 'reg', x: 1316, y: 131, w: 89, h: 102, name: 'ex_mem_reg', caption: 'FDRE bank',
        pins: { left: [['d', 'RES', 52]], right: [['q', 'RES', 52], ['next_pc_out', 'NEXT', 74]],
          top: [['clk', 'C', 34], ['next_pc', 'NEXT', 64]], bottom: [['load', 'LD', 69]] } },
      { id: 'dmem', type: 'ram', x: 1316, y: 311, w: 102, h: 96, name: 'dmem', caption: 'BRAM',
        pins: { left: [['addr', 'ADDR', 35], ['ctl', 'DI/EN/WE', 65]], right: [['rd', 'DO', 40]], top: [['clk', 'CLK', 56]] } },
      { id: 'wb_mux', type: 'mux', x: 1481, y: 145, w: 54, h: 102, name: 'wb_select', caption: 'MUX',
        pins: { left: [['alu', '0', 38], ['load', '1', 74]], right: [['y', 'Y', 38]], bottom: [['sel', 'S', 24]] } },
      { id: 'mem_wb', type: 'reg', x: 1559, y: 131, w: 100, h: 101, name: 'mem_wb_reg', caption: 'FDRE bank',
        pins: { left: [['d', 'D', 52]], right: [['q', 'Q', 52], ['next_pc_out', 'NEXT', 78]],
          top: [['clk', 'C', 40], ['next_pc', 'NEXT', 76]] } }
    ],
    ports: [
      { id: 'clk', x: 102, y: 27, side: 'in', label: 'clk' },
      { id: 'pc_enable', x: 102, y: 219, side: 'in', label: 'pc_ce' },
      { id: 'i_req', x: 102, y: 242, side: 'in', label: 'i_req_fire' },
      { id: 'match', x: 605, y: 307, side: 'in', label: 'hazard_terms' },
      { id: 'ex_fire', x: 1020, y: 108, side: 'in', label: 'ex_fire' },
      { id: 'dmem_ctl', x: 1205, y: 426, side: 'in', label: 'DMEM DI / EN / WE' },
      { id: 'wb_port', x: 1710, y: 183, side: 'out', label: 'wb_data' },
      { id: 'retire_next_pc', x: 1710, y: 209, side: 'out', label: 'retire_next_pc' }
    ],
    nets: [
      { id: 'clk', paths: [
        ['clk', [1599, 27], 'mem_wb.clk'],
        [[237, 27], 'pc_reg.clk'],
        [[322, 27], [322, 138], [369, 138], 'imem.clk'],
        [[322, 138], [322, 248], [369, 248], 'req_pc.clk'],
        [[523, 27], 'fetch_queue.clk'],
        [[751, 27], [751, 363], [704, 363], 'regfile.clk'],
        [[751, 117], [675, 117], 'decoder.clk'],
        [[927, 27], 'id_ex.clk'],
        [[1068, 27], [1068, 276], [1117, 276], 'mdu.clk'],
        [[1350, 27], 'ex_mem.clk'],
        [[1462, 27], [1462, 302], 'dmem.clk']
      ], junctions: [[237, 27], [322, 27], [322, 138], [523, 27], [751, 27], [751, 117], [927, 27], [1068, 27], [1350, 27], [1462, 27]] },
      { id: 'pc_ce', paths: [['pc_enable', [183, 219], [183, 180], 'pc_reg.en']] },
      { id: 'i_req_fire', paths: [
        ['i_req', [317, 242], [317, 205], 'imem.en'],
        [[317, 242], [317, 315], 'req_pc.en']
      ], junctions: [[317, 242]] },
      { id: 'pc[31:0]', bus: true, paths: [
        ['pc_reg.q', [306, 156], [306, 180], 'imem.addr'],
        [[306, 156], [306, 101], 'pc_increment.pc'],
        [[306, 180], [306, 290], 'req_pc.d']
      ], junctions: [[306, 156], [306, 180]] },
      { id: 'pc_plus4[31:0]', bus: true, paths: [
        ['pc_increment.sum', [470, 101], [470, 68], [91, 68], [91, 143], 'pc_select.seq']
      ], labels: [[210, 81, 'PC + 4']] },
      { id: 'pc_target[31:0]', bus: true, paths: [
        ['branch.target', [1225, 82], [1225, 43], [102, 43], [102, 179], 'pc_select.target']
      ], labels: [[527, 40, 'target_pc[31:0]']] },
      { id: 'redirect', paths: [
        ['branch.redirect', [1240, 104], [1240, 58], [151, 58], 'pc_select.sel']
      ], labels: [[808, 55, 'redirect']] },
      { id: 'next_pc[31:0]', bus: true, paths: [['pc_select.out', 'pc_reg.d']] },
      { id: 'instr[31:0]', bus: true, paths: [['imem.instr', 'fetch_queue.instr']] },
      { id: 'req_pc[31:0]', bus: true, paths: [['req_pc.q', [472, 290], [472, 206], 'fetch_queue.pc']] },
      { id: 'if_instr[31:0]', bus: true, paths: [['fetch_queue.q', 'decoder.instr']] },
      { id: 'if_pc[31:0]', bus: true, paths: [['fetch_queue.pc_out', 'decoder.pc']] },
      { id: 'decoded_payload', bus: true, paths: [['decoder.ctl', [774, 180], [774, 156], 'id_ex.ctl']] },
      { id: 'id_pc[31:0]', bus: true, paths: [['decoder.pc_out', [850, 210], [850, 200], 'id_ex.pc']] },
      { id: 'gpr_addr', bus: true, paths: [['decoder.raddr', [675, 255], [740, 255], [740, 370], [675, 370], 'regfile.raddr']] },
      { id: 'hazard_terms', bus: true, paths: [['match', 'forward_ctl.deps']] },
      { id: 'src_select', bus: true, paths: [['forward_ctl.sel', [768, 309], [768, 281], [828, 281], 'forward_mux.sel']] },
      { id: 'reg_operands', bus: true, paths: [['regfile.rd', 'forward_mux.rf']] },
      { id: 'id_operands', bus: true, paths: [['forward_mux.out', [883, 382], [883, 185], 'id_ex.src']] },
      { id: 'execute_payload_with_ex_pc', bus: true, paths: [
        ['id_ex.q', [1047, 156], [1047, 177], 'alu.ex'],
        [[1047, 156], [1047, 84], 'branch.ex'],
        [[1047, 177], [1047, 337], 'mdu.ex']
      ], junctions: [[1047, 156], [1047, 177]] },
      { id: 'ex_fire', paths: [['ex_fire', 'branch.fire']] },
      { id: 'alu_result[31:0]', bus: true, paths: [['alu.y', 'ex_result.alu']] },
      { id: 'ex_link_value[31:0]', bus: true, paths: [['branch.link', [1208, 93], [1208, 198], 'ex_result.link']],
        labels: [[1213, 90, 'EX PC + 4']] },
      { id: 'mdu_result[31:0]', bus: true, paths: [['mdu.y', [1220, 337], [1220, 221], 'ex_result.mdu']] },
      { id: 'is_link', paths: [['branch.is_link', [1262, 115], 'ex_result.link_sel']],
        labels: [[1209, 112, 'BL / JIRL']] },
      { id: 'mdu_en', paths: [['id_ex.mdu_sel', [970, 265], [1262, 265], 'ex_result.sel']] },
      { id: 'ex_next_pc[31:0]', bus: true, paths: [
        ['branch.next_pc', [1276, 126], [1276, 112], [1380, 112], 'ex_mem.next_pc']
      ], labels: [[1286, 109, 'next_pc[31:0]']] },
      { id: 'ex_result[31:0]', bus: true, paths: [
        ['ex_result.y', 'ex_mem.d'],
        [[1305, 183], [1305, 478], [775, 478], [775, 336], 'forward_mux.ex']
      ], junctions: [[1305, 183]], labels: [[961, 473, 'ex_fwd_data[31:0]']] },
      { id: 'mem_next_pc[31:0]', bus: true, paths: [
        ['ex_mem.next_pc_out', [1450, 205], [1450, 104], [1635, 104], 'mem_wb.next_pc']
      ] },
      { id: 'retire_next_pc[31:0]', bus: true, paths: [['mem_wb.next_pc_out', 'retire_next_pc']] },
      { id: 'mem_ex_result[31:0]', bus: true, paths: [
        ['ex_mem.q', 'wb_mux.alu'],
        [[1432, 183], [1432, 279], [1297, 279], [1297, 346], 'dmem.addr']
      ], junctions: [[1432, 183]] },
      { id: 'dmem_write_data_and_enables', bus: true, paths: [
        ['dmem_ctl', [1288, 426], [1288, 376], 'dmem.ctl']
      ] },
      { id: 'load_select', paths: [['ex_mem.load', [1385, 265], [1505, 265], 'wb_mux.sel']] },
      { id: 'dmem_data[31:0]', bus: true, paths: [['dmem.rd', [1452, 351], [1452, 219], 'wb_mux.load']] },
      { id: 'mem_fwd_data[31:0]', bus: true, paths: [
        ['wb_mux.y', 'mem_wb.d'],
        [[1550, 183], [1550, 497], [780, 497], [780, 369], 'forward_mux.mem']
      ], junctions: [[1550, 183]], labels: [[961, 492, 'mem_fwd_data[31:0]']] },
      { id: 'wb_data[31:0]', bus: true, paths: [
        ['mem_wb.q', 'wb_port'],
        [[1685, 183], [1685, 523], [600, 523], [600, 415], 'regfile.wr'],
        [[785, 523], [785, 402], 'forward_mux.wb']
      ], junctions: [[1685, 183], [785, 523]], labels: [[961, 518, 'wb_fwd / gpr_wdata[31:0]']] }
    ]
  };

  const mappedIdEx = {
    id: 'stage',
    label: 'ID/EX 原语',
    width: 1296,
    height: 528,
    nodes: [
      { id: 'allow', type: 'lut', x: 374, y: 98, w: 118, h: 95, name: 'ex_allowin_lut', caption: "LUT3 · INIT 8'hD5",
        pins: { left: [['i0', 'I0', 22], ['i1', 'I1', 45], ['i2', 'I2', 68]], right: [['o', 'O', 45]] } },
      { id: 'fire', type: 'lut', x: 374, y: 276, w: 118, h: 145, name: 'id_fire_lut', caption: "LUT5 · INIT 32'h00004000",
        pins: { left: [['i0', 'I0', 22], ['i1', 'I1', 46], ['i2', 'I2', 70], ['i3', 'I3', 94], ['i4', 'I4', 118]],
          right: [['o', 'O', 70]] } },
      { id: 'valid', type: 'reg', x: 813, y: 100, w: 116, h: 126, name: 'ex_valid_reg', caption: 'FDRE',
        pins: { left: [['d', 'D', 24], ['en', 'CE', 48], ['rst', 'R', 72], ['clk', 'C', 96]], right: [['q', 'Q', 24]] } },
      { id: 'payload', type: 'reg', x: 813, y: 314, w: 145, h: 141, name: 'ex_payload_reg', caption: 'FDRE × N',
        pins: { left: [['d', 'D[N-1:0]', 26], ['en', 'CE', 54], ['rst', 'R', 82], ['clk', 'C', 110]],
          right: [['q', 'Q[N-1:0]', 26]] } }
    ],
    ports: [
      { id: 'clk', x: 176, y: 47, side: 'in', label: 'clk' },
      { id: 'ex_ready_go', x: 176, y: 143, side: 'in', label: 'ex_ready_go' },
      { id: 'mem_allowin', x: 176, y: 166, side: 'in', label: 'mem_allowin' },
      { id: 'rst', x: 176, y: 298, side: 'in', label: 'rst' },
      { id: 'id_valid', x: 176, y: 322, side: 'in', label: 'id_valid' },
      { id: 'id_ready_go', x: 176, y: 346, side: 'in', label: 'id_ready_go' },
      { id: 'redirect', x: 176, y: 394, side: 'in', label: 'redirect' },
      { id: 'issue_payload', x: 718, y: 340, side: 'in', label: 'issue_payload[N-1:0]' },
      { id: 'ground', x: 718, y: 396, side: 'in', label: "1'b0" },
      { id: 'ex_valid', x: 1154, y: 124, side: 'out', label: 'ex_valid' },
      { id: 'ex_payload', x: 1154, y: 340, side: 'out', label: 'ex_payload[N-1:0]' }
    ],
    nets: [
      { id: 'clk', paths: [
        ['clk', [690, 47], [690, 196], 'valid.clk'],
        [[690, 196], [690, 424], 'payload.clk']
      ], junctions: [[690, 196]] },
      { id: 'ex_valid', paths: [
        ['valid.q', 'ex_valid'],
        [[974, 124], [974, 68], [344, 68], [344, 120], 'allow.i0']
      ], junctions: [[974, 124]], labels: [[572, 63, 'ex_valid']] },
      { id: 'ex_ready_go', paths: [['ex_ready_go', 'allow.i1']] },
      { id: 'mem_allowin', paths: [['mem_allowin', 'allow.i2']] },
      { id: 'ex_allowin', paths: [
        ['allow.o', [566, 143], [566, 148], 'valid.en'],
        [[566, 148], [566, 247], [331, 247], [331, 370], 'fire.i3']
      ], junctions: [[566, 148]], labels: [[581, 144, 'ex_allowin']] },
      { id: 'rst', paths: [
        ['rst', 'fire.i0'],
        [[250, 298], [250, 211], [769, 211], [769, 172], 'valid.rst']
      ], junctions: [[250, 298]] },
      { id: 'id_valid', paths: [['id_valid', 'fire.i1']] },
      { id: 'id_ready_go', paths: [['id_ready_go', 'fire.i2']] },
      { id: 'redirect', paths: [['redirect', 'fire.i4']] },
      { id: 'id_fire', paths: [
        ['fire.o', [619, 346], [619, 124], 'valid.d'],
        [[619, 346], [619, 368], 'payload.en']
      ], junctions: [[619, 346]], labels: [[734, 363, 'id_fire']] },
      { id: 'issue_payload[N-1:0]', bus: true, paths: [['issue_payload', 'payload.d']] },
      { id: 'ground', paths: [['ground', 'payload.rst']] },
      { id: 'ex_payload[N-1:0]', bus: true, paths: [['payload.q', 'ex_payload']] }
    ]
  };

  window.LA32_MAPPED_SHEETS = [mappedCore, mappedIdEx];
}());
