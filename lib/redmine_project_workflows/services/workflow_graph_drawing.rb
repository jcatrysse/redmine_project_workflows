# frozen_string_literal: true

module RedmineProjectWorkflows
  module Services
    # What the browser needs to draw a workflow (UX-25, Jan's decision of
    # 2026-12-16): the boxes with their words, and the arrows with their kind.
    # A pure function of a WorkflowGraphQuery::Result and the words the caller
    # passes in -- no database, no I18n -- so it can be specified exactly and the
    # same input gives the same output.
    #
    # **Where the boxes go is no longer decided here.** WP9 laid the drawing out
    # in Ruby (WorkflowGraphLayout, -Ranking, -Extent), and the walk of
    # 2026-12-16 showed what a home-grown layered layout does to a hub-shaped
    # workflow: 22 of 31 arrowheads on shared points, arrows through boxes, every
    # two-way pair as two curves (UX-25). The layout is now ELK's (elkjs,
    # vendored under assets/javascripts), run in the browser by
    # project_workflow_graph.js; dev/check-graph-js.mjs asserts the readability
    # properties on its output. What stays on the server is everything about the
    # *workflow*: which statuses and moves there are (the query), whether the
    # workflow is too dense to draw (the query's fold rule), and this -- which
    # statuses a new issue can reach, which moves go both ways, and how a name
    # fits in a box.
    class WorkflowGraphDrawing
      # A box is a fixed size, so that the drawing does not reflow when somebody
      # renames a status; WorkflowGraphText fits the name into it.
      NODE_WIDTH = 132
      NODE_HEIGHT = 44

      # +outside+ is a status a new issue cannot reach from the entry node -- the
      # first diagnostic, drawn with a dashed box.
      Node = Struct.new(:node, :lines, :truncated, :outside, keyword_init: true) do
        def id
          "s#{node.status_id}"
        end
      end

      # One arrow. +both+ is a two-way pair of the same kind, drawn as one line
      # with an arrowhead at each end; +back_edge+ is the move the other way
      # round, kept for its title. +kind+ is :solid, :conditional (only the
      # author or the assignee may make it) or :fallback (core's own arrow from
      # the entry node to the tracker's default status, not a rule).
      Edge = Struct.new(:edge, :back_edge, :kind, keyword_init: true) do
        def both?
          !back_edge.nil?
        end

        def source
          "s#{edge.old_status_id}"
        end

        def target
          "s#{edge.new_status_id}"
        end
      end

      Result = Struct.new(:nodes, :edges, keyword_init: true) do
        delegate :empty?, to: :nodes

        def outside_nodes
          nodes.select(&:outside)
        end
      end

      # +labels+ maps a status id to the name to draw, which is how the name of
      # core's "new issue" pseudo-status arrives without I18n. A missing entry
      # falls back to the status's own name.
      def initialize(graph, labels: {})
        @graph = graph
        @labels = labels
      end

      def result
        nodes = drawn_status_nodes
        return Result.new(nodes: [], edges: []) if nodes.empty?

        ids = nodes.to_set(&:status_id)
        edges = @graph.edges.select { |edge| ids.include?(edge.old_status_id) && ids.include?(edge.new_status_id) }
        reachable = reachable_status_ids(edges)
        Result.new(nodes: nodes.map { |node| drawn_node(node, reachable) }, edges: pairs(edges))
      end

      private

      # An own empty workflow draws as the entry node and whatever core's
      # fallback still touches -- not as a frame holding every status the tracker
      # uses under some other role (decided autonomously, 2026-08-28; carried
      # over unchanged from WorkflowGraphLayout).
      def drawn_status_nodes
        return @graph.nodes unless @graph.empty_workflow?

        touched = @graph.edges.flat_map { |edge| [edge.old_status_id, edge.new_status_id] }.to_set
        @graph.nodes.select { |node| node.entry? || touched.include?(node.status_id) }
      end

      def drawn_node(node, reachable)
        lines, truncated = WorkflowGraphText.fit(
          @labels[node.status_id] || node.status&.name || "##{node.status_id}", NODE_WIDTH
        )
        Node.new(node: node, lines: lines, truncated: truncated, outside: reachable.exclude?(node.status_id))
      end

      # Breadth first from the entry node, over every move including core's
      # fallback: what the fallback leads to is reachable, because that is
      # where Redmine starts a new issue when no rule says.
      def reachable_status_ids(edges)
        out = edges.each_with_object({}) { |edge, map| (map[edge.old_status_id] ||= []) << edge.new_status_id }
        entry = @graph.entry_status_id
        seen = Set[entry]
        queue = [entry]
        out.fetch(queue.shift, []).each { |target| queue << target if seen.add?(target) } until queue.empty?
        seen
      end

      # One arrow per move, except that A -> B and B -> A of the same kind become
      # one line with two arrowheads: half the lines on a workflow full of
      # returns, and no two arrowheads on the same point. The query's own order
      # decides which of the two is drawn forwards, so the result does not depend
      # on anything but the input.
      def pairs(edges)
        by_key = edges.index_by { |edge| [edge.old_status_id, edge.new_status_id] }
        taken = Set.new
        edges.filter_map do |edge|
          key = [edge.old_status_id, edge.new_status_id]
          next if taken.include?(key)

          taken << key
          back = by_key[key.reverse]
          back = nil if back.nil? || key.first == key.last || kind_of(back) != kind_of(edge)
          taken << key.reverse if back
          Edge.new(edge: edge, back_edge: back, kind: kind_of(edge))
        end
      end

      def kind_of(edge)
        return :fallback if edge.fallback
        return :conditional if Array(edge.conditions).exclude?('always')

        :solid
      end
    end
  end
end
