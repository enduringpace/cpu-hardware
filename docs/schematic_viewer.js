(() => {
  'use strict';

  const svgNS = 'http://www.w3.org/2000/svg';

  function draw(parent, tag, attributes, content) {
    const element = document.createElementNS(svgNS, tag);
    for (const [key, value] of Object.entries(attributes)) element.setAttribute(key, value);
    if (content !== undefined) element.textContent = content;
    parent.append(element);
    return element;
  }

  function text(parent, x, y, value, className, anchor = 'start') {
    return draw(parent, 'text', { x, y, class: className, 'text-anchor': anchor }, value);
  }

  function button(parent, label, action) {
    const element = document.createElement('button');
    element.type = 'button';
    element.textContent = label;
    element.addEventListener('click', action);
    parent.append(element);
    return element;
  }

  function pinGeometry(node, side, offset) {
    const { x, y, w, h } = node;
    if (side === 'left') return { body: [x, y + offset], end: [x - 9, y + offset] };
    if (side === 'right') return { body: [x + w, y + offset], end: [x + w + 9, y + offset] };
    if (side === 'top') return { body: [x + offset, y], end: [x + offset, y - 9] };
    return { body: [x + offset, y + h], end: [x + offset, y + h + 9] };
  }

  function logicShape({ type, w, h }) {
    switch (type) {
      case 'mux':
        return `M0 0 L${w} ${h * .22} V${h * .78} L0 ${h} Z`;
      case 'and':
        return `M0 0 H${w * .48} Q${w} 0 ${w} ${h / 2} Q${w} ${h} ${w * .48} ${h} H0 Z`;
      case 'or':
        return `M0 0 Q${w * .68} 0 ${w} ${h / 2} Q${w * .68} ${h} 0 ${h} Q${w * .25} ${h / 2} 0 0 Z`;
      case 'not':
        return `M0 0 L${w - 6} ${h / 2} L0 ${h} Z M${w - 6} ${h / 2} a3 3 0 1 0 6 0 a3 3 0 1 0 -6 0`;
      default:
        return `M0 0 H${w} V${h} H0 Z`;
    }
  }

  function drawPart(layer, node, onSelect) {
    const { x, y, w, h, type, name, caption } = node;
    const hit = draw(layer, 'g', { class: 'part', 'aria-label': name });
    const group = draw(hit, 'g', { transform: `translate(${x} ${y})` });
    draw(group, 'title', {}, caption ? `${name} (${caption})` : name);
    const shape = logicShape(node);
    draw(group, 'path', { d: shape, class: 'part-shadow', transform: 'translate(2 2)' });
    draw(group, 'path', { d: shape, class: 'part-shape' });
    if (type === 'ram') draw(group, 'path', { d: `M${w - 5} 0 V${h}`, class: 'pin' });
    text(group, w / 2, -6, name, 'part-name', 'middle');
    if (caption) text(group, w / 2, h + 12, caption, 'part-caption', 'middle');

    const pins = draw(hit, 'g', {});
    const gate = ['and', 'or', 'not', 'mux'].includes(type);
    for (const [side, definitions] of Object.entries(node.pins)) {
      for (const [, label, offset] of definitions) {
        const { body: [px, py], end: [ex, ey] } = pinGeometry(node, side, offset);
        const clock = ['reg', 'ram'].includes(type) && /^c(?:lk)?$/i.test(label);
        const fraction = offset / h;
        const orLead = type === 'or' && side === 'left' ? w * .5 * fraction * (1 - fraction) : 0;
        let muxLead = 0;
        if (type === 'mux' && side === 'top') muxLead = h * .22 * offset / w;
        if (type === 'mux' && side === 'bottom') muxLead = -h * .22 * offset / w;
        draw(pins, 'path', { d: `M${px + orLead} ${py + muxLead} L${ex} ${ey}`, class: 'pin' });
        if (clock && side === 'left') draw(pins, 'path', { d: `M${px} ${py - 4} l6 4 -6 4`, class: 'pin' });
        if (clock && side === 'top') draw(pins, 'path', { d: `M${px - 4} ${py} l4 6 4 -6`, class: 'pin' });
        if (clock && side === 'bottom') draw(pins, 'path', { d: `M${px - 4} ${py} l4 -6 4 6`, class: 'pin' });
        if (!label) continue;
        if (side === 'left') {
          text(pins, px + (gate ? -3 : clock ? 8 : 4), py + (gate ? -3 : 3), label, 'pin-label', gate ? 'end' : 'start');
        } else if (side === 'right') {
          text(pins, px + (gate ? 3 : -4), py + (gate ? -3 : 3), label, 'pin-label', gate ? 'start' : 'end');
        } else {
          const labelY = side === 'top' ? (gate ? py - 13 : py + 11) : py + muxLead - 5;
          text(pins, px + (clock ? 6 : 3), labelY, label, 'pin-label');
        }
      }
    }
    hit.addEventListener('click', () => onSelect(node.id));
    return hit;
  }

  function drawPort(layer, port, onSelect) {
    const { id, x, y, side, label, edge = side === 'in' ? 'left' : 'right' } = port;
    const group = draw(layer, 'g', { class: 'terminal-shape' });
    const input = side === 'in';
    const onLeft = edge === 'left';
    const direction = input === onLeft ? 1 : -1;
    const shape = `M${input ? -14 : 0} -4 h9 l5 4 -5 4 h-9 Z`;
    draw(group, 'path', { d: shape, class: 'terminal', transform: `translate(${x} ${y}) scale(${direction} 1)` });
    text(group, x + (onLeft ? -19 : 19), y + 3.5, label, 'terminal-label', onLeft ? 'end' : 'start');
    group.addEventListener('click', () => onSelect(id));
    return group;
  }

  function drawSheet(diagram, sheet, onSelect, onNetSelect) {
    diagram.replaceChildren();
    diagram.setAttribute('viewBox', `0 0 ${sheet.width} ${sheet.height}`);
    draw(diagram, 'title', { id: 'schematic-title' }, sheet.label);
    const pins = new Map();
    const parts = new Map();
    const wires = new Map();
    const connections = new Map();
    const positions = new Map();

    for (const node of sheet.nodes) {
      positions.set(node.id, [node.x + node.w / 2, node.y + node.h / 2]);
      for (const [side, definitions] of Object.entries(node.pins)) {
        for (const [id, , offset] of definitions) {
          pins.set(`${node.id}.${id}`, { owner: node.id, point: pinGeometry(node, side, offset).end });
        }
      }
    }
    for (const port of sheet.ports) {
      positions.set(port.id, [port.x, port.y]);
      pins.set(port.id, { owner: port.id, point: [port.x, port.y] });
    }

    const netLayer = draw(diagram, 'g', {});
    for (const net of sheet.nets) {
      const netElement = draw(netLayer, 'g', {});
      wires.set(net.id, netElement);
      for (const route of net.paths) {
        const points = route.map(point => {
          if (Array.isArray(point)) return point.join(',');
          const pin = pins.get(point);
          if (!pin) throw new Error(`Unknown pin '${point}' on '${net.id}'`);
          if (!connections.has(pin.owner)) connections.set(pin.owner, new Set());
          connections.get(pin.owner).add(net.id);
          return pin.point.join(',');
        }).join(' ');
        draw(netElement, 'polyline', { points, class: net.bus ? 'wire bus' : 'wire' });
        const target = draw(netElement, 'polyline', { points, class: 'line-target' });
        target.addEventListener('click', () => onNetSelect(net.id));
      }
      for (const [cx, cy] of net.junctions ?? []) draw(netElement, 'circle', { cx, cy, r: 2.35, class: 'joint' });
      for (const [x, y, label] of net.labels ?? []) text(netElement, x, y, label, 'net-label');
    }

    const blockLayer = draw(diagram, 'g', {});
    for (const node of sheet.nodes) parts.set(node.id, drawPart(blockLayer, node, onSelect));
    for (const port of sheet.ports) parts.set(port.id, drawPort(blockLayer, port, onSelect));
    return { parts, wires, connections, positions };
  }

  function mount(sheets) {
    const canvas = document.getElementById('drawing');
    const diagram = document.getElementById('diagram');
    const sidebar = document.getElementById('sidebar');
    const hierarchy = document.getElementById('hierarchy');
    const tabs = document.getElementById('sheets');
    const status = document.getElementById('selection');
    const zoomOut = document.getElementById('zoom-out');
    const zoomIn = document.getElementById('zoom-in');
    const zoomLabel = document.getElementById('zoom-value');
    const sidebarToggle = document.getElementById('sidebar-toggle');
    const tabButtons = [];
    let navigatorButtons = new Map();
    let sheet;
    let drawn;
    let scale = 1;
    let fitted = true;

    function setZoom(value) {
      scale = Math.min(2.8, Math.max(.18, value));
      diagram.style.width = `${Math.round(sheet.width * scale)}px`;
      diagram.style.height = `${Math.round(sheet.height * scale)}px`;
      zoomLabel.value = `${Math.round(scale * 100)}%`;
      zoomOut.disabled = scale <= .18;
      zoomIn.disabled = scale >= 2.8;
    }

    function fit() {
      fitted = true;
      const width = canvas.clientWidth / sheet.width;
      const height = canvas.clientHeight / sheet.height;
      setZoom(Math.min(width, height, 1.25));
      canvas.scrollTo(0, 0);
    }

    function stepZoom(factor) {
      fitted = false;
      const x = (canvas.scrollLeft + canvas.clientWidth / 2) / Math.max(canvas.clientWidth, sheet.width * scale);
      const y = (canvas.scrollTop + canvas.clientHeight / 2) / Math.max(canvas.clientHeight, sheet.height * scale);
      setZoom(scale * factor);
      canvas.scrollTo(Math.max(0, x * sheet.width * scale - canvas.clientWidth / 2), Math.max(0, y * sheet.height * scale - canvas.clientHeight / 2));
    }

    function highlight(id, connectedNets, label) {
      for (const [key, part] of drawn.parts) part.classList.toggle('is-selected', key === id);
      for (const [key, wire] of drawn.wires) wire.classList.toggle('is-selected', connectedNets.has(key));
      for (const [key, item] of navigatorButtons) item.setAttribute('aria-pressed', String(key === id));
      status.value = label;
    }

    function select(id, reveal = false) {
      const item = sheet.nodes.find(node => node.id === id) ?? sheet.ports.find(port => port.id === id);
      highlight(id, drawn.connections.get(id) ?? new Set(), item.name ?? item.label);
      if (reveal) {
        const [x, y] = drawn.positions.get(id);
        canvas.scrollTo(Math.max(0, x * scale - canvas.clientWidth / 2), Math.max(0, y * scale - canvas.clientHeight / 2));
      }
    }

    function addGroup(name, items, className) {
      const group = document.createElement('details');
      group.open = true;
      const summary = document.createElement('summary');
      summary.textContent = `${name} (${items.length})`;
      const list = document.createElement('ul');
      list.className = `objects ${className}`;
      for (const item of items) {
        const row = document.createElement('li');
        const nodeButton = button(row, item.name ?? item.label, () => select(item.id, true));
        nodeButton.title = item.name ?? item.label;
        nodeButton.setAttribute('aria-pressed', 'false');
        navigatorButtons.set(item.id, nodeButton);
        list.append(row);
      }
      group.append(summary, list);
      hierarchy.append(group);
    }

    function open(index) {
      sheet = sheets[index];
      tabButtons.forEach((entry, i) => entry.setAttribute('aria-pressed', String(i === index)));
      drawn = drawSheet(diagram, sheet, select, id => highlight(null, new Set([id]), id));
      navigatorButtons = new Map();
      hierarchy.replaceChildren();
      addGroup('单元', sheet.nodes, 'units');
      addGroup('端口', sheet.ports, 'ports');
      status.value = sheet.label;
      fit();
    }

    sheets.forEach((item, index) => tabButtons.push(button(tabs, item.label, () => open(index))));
    zoomOut.addEventListener('click', () => stepZoom(.8));
    zoomIn.addEventListener('click', () => stepZoom(1.25));
    document.getElementById('zoom-fit').addEventListener('click', fit);
    sidebarToggle.addEventListener('click', () => {
      sidebar.hidden = !sidebar.hidden;
      sidebarToggle.setAttribute('aria-pressed', String(!sidebar.hidden));
      if (fitted) fit();
    });
    window.addEventListener('resize', () => { if (fitted) fit(); });
    open(0);
  }

  window.LA32SchematicViewer = { mount };
})();
