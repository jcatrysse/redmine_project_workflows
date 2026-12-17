/*
 * The workflow diagram (UX-25, Jan's decision of 2026-12-16).
 *
 * The server says what to draw -- the statuses with their words, the moves with
 * their kind, two-way pairs already merged (WorkflowGraphDrawing) -- and this
 * lays it out with ELK (elk.bundled.js, vendored beside this file, elkjs 0.12.2
 * under GPL-3.0-or-later) and draws it as inline SVG:
 *
 * - layered, left to right, with orthogonal routing; every arrow has a port of
 *   its own at each end, spread over a box side, and a box grows where more
 *   arrows meet it than fit, so no two arrowheads share a point;
 * - a two-way pair is one line with an arrowhead at each end;
 * - the boxes are filled with the page's own background and drawn above the
 *   lines;
 * - the drawing is scaled down to the width of the page, with a "full size"
 *   toggle and a sentence saying when it was scaled.
 *
 * Nothing here reads anything but the data attribute and the page background,
 * and every word from the server is escaped before it reaches the markup: the
 * status names are user input. No <foreignObject>, no <script>, no <style>.
 *
 * The functions that build the ELK graph and the SVG are pure, so
 * dev/check-graph-js.mjs runs them in Node against ELK itself and asserts the
 * readability properties the walk of 2026-12-16 measured: no arrow through a
 * box it does not touch, no two arrowheads on one point, one line per two-way
 * pair, the same drawing for the same graph, and a drawing that fits the page
 * or says it does not.
 */
(function (root) {
  'use strict';

  var OPTIONS = {
    'elk.algorithm': 'layered',
    'elk.direction': 'RIGHT',
    'elk.edgeRouting': 'ORTHOGONAL',
    'elk.layered.spacing.nodeNodeBetweenLayers': '50',
    'elk.spacing.nodeNode': '24',
    'elk.spacing.edgeNode': '12',
    'elk.spacing.edgeEdge': '8',
    'elk.layered.spacing.edgeNodeBetweenLayers': '12',
    'elk.layered.spacing.edgeEdgeBetweenLayers': '8',
    'elk.padding': '[top=12,left=12,bottom=12,right=12]',
    // ELK's own default, written down: the layout is deterministic for a fixed
    // seed, and the drawing has to be the same every time it is opened.
    'elk.randomSeed': '1'
  };

  var LINE_HEIGHT = 15;
  var MARKERS = {
    solid: 'project-workflow-graph-arrow',
    conditional: 'project-workflow-graph-arrow-conditional',
    fallback: 'project-workflow-graph-arrow-fallback'
  };

  function escapeXml(value) {
    return String(value).replace(/[&<>"']/g, function (c) {
      return { '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c];
    });
  }

  // Every line gets a port of its own at each end, and a box grows taller than
  // its minimum where more lines meet it than fit 12 px apart: that is what
  // keeps the arrowheads into a hub from landing on top of each other. ELK
  // picks the side.
  var NODE_OPTIONS = {
    'elk.portConstraints': 'FREE',
    'elk.nodeSize.constraints': 'PORTS MINIMUM_SIZE',
    'elk.spacing.portPort': '12'
  };

  function elkGraph(data) {
    var ports = {};
    data.edges.forEach(function (edge) {
      (ports[edge.source] = ports[edge.source] || []).push({ id: edge.id + ':from', width: 1, height: 1 });
      (ports[edge.target] = ports[edge.target] || []).push({ id: edge.id + ':to', width: 1, height: 1 });
    });
    return {
      id: 'root',
      layoutOptions: OPTIONS,
      children: data.nodes.map(function (node) {
        var options = { 'elk.nodeSize.minimum': '(' + node.w + ', ' + node.h + ')' };
        Object.keys(NODE_OPTIONS).forEach(function (key) { options[key] = NODE_OPTIONS[key]; });
        return { id: node.id, width: node.w, height: node.h, layoutOptions: options, ports: ports[node.id] || [] };
      }),
      edges: data.edges.map(function (edge) {
        return { id: edge.id, sources: [edge.id + ':from'], targets: [edge.id + ':to'] };
      })
    };
  }

  // Every point of an edge as ELK routed it, start to end.
  function edgePoints(edge) {
    var points = [];
    (edge.sections || []).forEach(function (section) {
      points.push(section.startPoint);
      (section.bendPoints || []).forEach(function (point) { points.push(point); });
      points.push(section.endPoint);
    });
    return points;
  }

  function num(value) {
    return String(Math.round(value * 10) / 10);
  }

  function pathData(points) {
    return points.map(function (point, index) {
      return (index === 0 ? 'M ' : 'L ') + num(point.x) + ' ' + num(point.y);
    }).join(' ');
  }

  function style(data, kind) {
    return (data.styles || {})[kind] || {};
  }

  function markers(data) {
    return Object.keys(MARKERS).map(function (kind) {
      var fill = style(data, kind).stroke || 'currentColor';
      return '<marker id="' + MARKERS[kind] + '" markerWidth="9" markerHeight="9" refX="8" refY="4" ' +
        'orient="auto-start-reverse" markerUnits="userSpaceOnUse">' +
        '<path d="M 0 0 L 9 4 L 0 8 z" fill="' + escapeXml(fill) + '"/></marker>';
    }).join('');
  }

  function edgeMarkup(data, edge, routed) {
    var look = style(data, edge.kind);
    var marker = 'url(#' + MARKERS[edge.kind] + ')';
    var attributes = ' marker-end="' + marker + '"';
    if (edge.both) { attributes += ' marker-start="' + marker + '"'; }
    if (look.stroke) { attributes += ' stroke="' + escapeXml(look.stroke) + '"'; }
    if (look.dash) { attributes += ' stroke-dasharray="' + escapeXml(look.dash) + '"'; }
    var classes = 'project-workflow-graph-edge ' + edge.kind + (edge.both ? ' both' : '');
    return '<path d="' + pathData(edgePoints(routed)) + '" class="' + classes + '"' +
      ' data-source="' + escapeXml(edge.source) + '" data-target="' + escapeXml(edge.target) + '"' +
      attributes + '><title>' + escapeXml(edge.title) + '</title></path>';
  }

  function nodeMarkup(node, placed, background) {
    var classes = 'project-workflow-graph-node' + (node.entry ? ' entry' : '') + (node.outside ? ' outside' : '');
    var centerX = placed.x + placed.width / 2;
    var first = placed.y + placed.height / 2 - ((node.lines.length - 1) * LINE_HEIGHT) / 2 + 4;
    var lines = node.lines.map(function (line, index) {
      return '<tspan x="' + num(centerX) + '" y="' + num(first + index * LINE_HEIGHT) + '">' +
        escapeXml(line) + '</tspan>';
    }).join('');
    return '<g class="' + classes + '" data-id="' + escapeXml(node.id) + '"><title>' + escapeXml(node.title) +
      '</title><rect x="' + num(placed.x) + '" y="' + num(placed.y) + '" width="' + num(placed.width) +
      '" height="' + num(placed.height) + '" rx="' + (node.entry ? num(placed.height / 2) : '4') +
      '" fill="' + escapeXml(background) + '" stroke="currentColor" stroke-width="1.5"' +
      (node.outside ? ' stroke-dasharray="5 3"' : '') + '/>' +
      '<text text-anchor="middle" fill="currentColor">' + lines + '</text></g>';
  }

  // The drawing, as markup. +background+ fills the boxes, so that they sit
  // above the lines the way a box on paper does.
  function svg(data, layout, background) {
    var placed = {};
    (layout.children || []).forEach(function (child) { placed[child.id] = child; });
    var routed = {};
    (layout.edges || []).forEach(function (edge) { routed[edge.id] = edge; });
    var width = Math.ceil(layout.width);
    var height = Math.ceil(layout.height);

    return '<svg xmlns="http://www.w3.org/2000/svg" class="project-workflow-graph-svg" role="img"' +
      ' aria-label="' + escapeXml(data.aria || '') + '" viewBox="0 0 ' + width + ' ' + height + '"' +
      ' width="' + width + '" height="' + height + '" font-size="12"' +
      ' style="max-width: 100%; height: auto;">' +
      '<defs>' + markers(data) + '</defs>' +
      '<g class="project-workflow-graph-edges" fill="none" stroke="currentColor" stroke-width="1.5">' +
      data.edges.map(function (edge) { return edgeMarkup(data, edge, routed[edge.id]); }).join('') +
      '</g><g class="project-workflow-graph-nodes">' +
      data.nodes.map(function (node) { return nodeMarkup(node, placed[node.id], background || '#ffffff'); }).join('') +
      '</g></svg>';
  }

  // Whether a drawing of this width is scaled down to fit a page this wide.
  function scaled(naturalWidth, availableWidth) {
    return availableWidth > 0 && naturalWidth > availableWidth;
  }

  // The colour behind the drawing: the first ancestor that paints one.
  function background(element) {
    for (var node = element; node && node.nodeType === 1; node = node.parentNode) {
      var colour = root.getComputedStyle(node).backgroundColor;
      if (colour && colour !== 'transparent' && !/^rgba\(.*,\s*0\)$/.test(colour)) { return colour; }
    }
    return '#ffffff';
  }

  function setFull(figure, full) {
    var drawing = figure.querySelector('svg.project-workflow-graph-svg');
    var toggle = figure.querySelector('.project-workflow-graph-size');
    if (!drawing || !toggle) { return; }
    drawing.style.maxWidth = full ? 'none' : '100%';
    toggle.textContent = toggle.getAttribute(full ? 'data-fit' : 'data-full');
    toggle.setAttribute('aria-pressed', full ? 'true' : 'false');
  }

  function render(figure, ELK) {
    var holder = figure.querySelector('.project-workflow-graph-canvas');
    var data = JSON.parse(figure.getAttribute('data-project-workflow-graph'));
    return new ELK().layout(elkGraph(data)).then(function (layout) {
      holder.innerHTML = svg(data, layout, background(holder));
      var note = figure.querySelector('.project-workflow-graph-scaled');
      var toggle = figure.querySelector('.project-workflow-graph-size');
      var fits = !scaled(layout.width, holder.clientWidth);
      if (note) { note.style.display = fits ? 'none' : ''; }
      if (toggle) {
        toggle.style.display = fits ? 'none' : '';
        toggle.onclick = function (event) {
          event.preventDefault();
          setFull(figure, toggle.getAttribute('aria-pressed') !== 'true');
        };
        setFull(figure, false);
      }
      figure.setAttribute('data-project-workflow-graph-drawn', 'true');
    });
  }

  function start() {
    if (typeof root.ELK !== 'function') { return; }
    var figures = root.document.querySelectorAll('.project-workflow-graph[data-project-workflow-graph]');
    Array.prototype.forEach.call(figures, function (figure) {
      // Drawn when it is first seen: a figure folded away behind <details> has
      // no width until it is opened.
      if (figure.closest && figure.closest('details:not([open])')) {
        var details = figure.closest('details');
        details.addEventListener('toggle', function once() {
          details.removeEventListener('toggle', once);
          render(figure, root.ELK);
        });
      } else {
        render(figure, root.ELK);
      }
    });
  }

  var api = { OPTIONS: OPTIONS, elkGraph: elkGraph, edgePoints: edgePoints, svg: svg, scaled: scaled };
  root.ProjectWorkflowGraph = api;
  if (typeof module === 'object' && module.exports) { module.exports = api; }

  if (root.document) {
    if (root.document.readyState === 'loading') {
      root.document.addEventListener('DOMContentLoaded', start);
    } else {
      start();
    }
  }
})(typeof window !== 'undefined' ? window : this);
