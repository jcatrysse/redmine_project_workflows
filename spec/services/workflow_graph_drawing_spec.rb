# frozen_string_literal: true

require_relative '../spec_helper'

# UX-25. What the server hands the browser to draw: the boxes with their words,
# the arrows with their kind, two-way pairs merged, and which statuses a new
# issue cannot reach. Where the boxes go is ELK's, in the browser, and
# dev/check-graph-js.mjs asserts that half on the fixtures this file pins.
#
# The input is built by hand, as the WP9 layout spec built it: the class is a
# pure function of the query's result and a hash of words, and every shape worth
# asserting is a nuisance to arrange as workflow rows.
describe RedmineProjectWorkflows::Services::WorkflowGraphDrawing do
  let(:query) { RedmineProjectWorkflows::Services::WorkflowGraphQuery }

  def node(status_id, mentioned: true)
    query::Node.new(status_id: status_id, status: nil, mentioned: mentioned)
  end

  def edge(from, to, conditions: ['always'], fallback: false)
    query::Edge.new(old_status_id: from, old_status: nil, new_status_id: to, new_status: nil,
                    conditions: conditions, roles: [], fallback: fallback)
  end

  def graph(nodes, edges, role_states: [:own])
    states = role_states.each_with_index.map do |state, index|
      query::RoleState.new(role: Struct.new(:id, :name).new(index + 1, "Role #{index + 1}"), state: state)
    end
    query::Result.new(nodes: nodes, edges: edges, role_states: states)
  end

  def labels_for(nodes)
    nodes.to_h { |n| [n.status_id, n.status_id.zero? ? 'New issue' : "Status #{n.status_id}"] }
  end

  def drawing_for(nodes, edges, labels: nil, **options)
    described_class.new(graph(nodes, edges, **options), labels: labels || labels_for(nodes)).result
  end

  def pairs_of(drawing)
    drawing.edges.map { |drawn| [drawn.source, drawn.target, drawn.kind, drawn.both?] }
  end

  describe 'two-way pairs' do
    it 'draws A -> B and B -> A of the same kind as one line with both ends' do
      drawing = drawing_for([node(0), node(1), node(2)], [edge(0, 1), edge(1, 2), edge(2, 1)])

      expect(pairs_of(drawing)).to eq([['s0', 's1', :solid, false], ['s1', 's2', :solid, true]])
    end

    it 'keeps the two directions apart when only one of them is conditional' do
      drawing = drawing_for([node(0), node(1), node(2)],
                            [edge(0, 1), edge(1, 2), edge(2, 1, conditions: ['author'])])

      expect(pairs_of(drawing)).to eq([['s0', 's1', :solid, false], ['s1', 's2', :solid, false],
                                       ['s2', 's1', :conditional, false]])
    end

    it 'keeps the move the query lists first as the forward one, and the other for its title' do
      first = edge(1, 2)
      back = edge(2, 1)
      drawing = drawing_for([node(0), node(1), node(2)], [edge(0, 1), first, back])

      expect(drawing.edges.last.edge).to be(first)
      expect(drawing.edges.last.back_edge).to be(back)
    end
  end

  describe 'the kinds of arrow' do
    it "tells an ordinary move, one only the author or assignee may make, and core's fallback apart" do
      drawing = drawing_for([node(0), node(1), node(2)],
                            [edge(0, 1, fallback: true, conditions: []), edge(1, 2, conditions: %w[author assignee])])

      expect(drawing.edges.map(&:kind)).to eq(%i[fallback conditional])
    end
  end

  # The band of WP9 is a dashed box now: the first diagnostic still needs to know
  # which statuses a new issue cannot reach, and that is the server's to say.
  describe 'statuses a new issue cannot reach' do
    it 'marks a status with no path from the entry node' do
      drawing = drawing_for([node(0), node(1), node(2), node(3)], [edge(0, 1), edge(2, 3), edge(3, 1)])

      expect(drawing.outside_nodes.map(&:id)).to eq(%w[s2 s3])
    end

    it 'marks a status no rule mentions' do
      drawing = drawing_for([node(0), node(1), node(2, mentioned: false)], [edge(0, 1)])

      expect(drawing.outside_nodes.map(&:id)).to eq(%w[s2])
    end

    it 'marks nothing when everything is reachable, through a cycle too' do
      drawing = drawing_for([node(0), node(1), node(2)], [edge(0, 1), edge(1, 2), edge(2, 1)])

      expect(drawing.outside_nodes).to be_empty
    end
  end

  describe 'an own empty workflow' do
    it 'draws as the entry node and nothing else' do
      drawing = drawing_for([node(0), node(1), node(2)], [])

      expect(drawing.nodes.map(&:id)).to eq(%w[s0])
      expect(drawing.edges).to be_empty
    end

    it "keeps what core's fallback still touches" do
      drawing = drawing_for([node(0), node(1), node(2)], [edge(0, 1, fallback: true, conditions: [])])

      expect(drawing.nodes.map(&:id)).to eq(%w[s0 s1])
    end

    it 'is empty when no role takes part in a workflow at all' do
      expect(drawing_for([], [])).to be_empty
    end
  end

  describe 'the text in a box' do
    it 'wraps a long name onto two lines' do
      nodes = [node(0), node(1)]
      drawing = drawing_for(nodes, [edge(0, 1)], labels: { 0 => 'New issue', 1 => 'Waiting for the customer' })

      expect(drawing.nodes.last.lines).to eq(['Waiting for the', 'customer'])
      expect(drawing.nodes.last.truncated).to be(false)
    end

    it 'truncates beyond two lines and says so' do
      nodes = [node(0), node(1)]
      drawing = drawing_for(nodes, [edge(0, 1)], labels: { 0 => 'New issue', 1 => 'Abcdefghijklmnopqrstuvwxyz' })

      expect(drawing.nodes.last.lines.last).to end_with('…')
      expect(drawing.nodes.last.truncated).to be(true)
    end

    it 'falls back to the status id when no label was passed' do
      drawing = described_class.new(graph([node(0), node(7)], [edge(0, 7)]), labels: { 0 => 'New issue' }).result

      expect(drawing.nodes.last.lines).to eq(['#7'])
    end
  end

  describe 'determinism' do
    it 'gives the same result for the same input twice' do
      nodes = [node(0), node(1), node(2), node(3)]
      edges = [edge(0, 1), edge(1, 2), edge(2, 1), edge(2, 3), edge(3, 1, conditions: ['assignee'])]

      first = drawing_for(nodes, edges)
      second = drawing_for(nodes, edges)
      expect(first.to_h.inspect).to eq(second.to_h.inspect)
    end
  end
end

# The two shapes the browser half is checked on: the hub-shaped workflow of the
# walk (test/walkthrough/seed.rb, project Delta, tracker WT Hub) and a small
# chain. The data is the helper's own output, so the fixtures dev/check-graph-js.mjs
# reads are exactly what the page hands the script -- not a hand-made imitation.
# `REGENERATE_GRAPH_FIXTURES=1` rewrites them after a deliberate change.
describe ProjectWorkflowGraphsHelper, type: :helper do
  let(:query) { RedmineProjectWorkflows::Services::WorkflowGraphQuery }

  before do
    helper.extend(ProjectWorkflowsHelper)
    helper.extend(ProjectWorkflowMapsHelper)
  end

  def status(id, name)
    IssueStatus.new(name: name).tap { |s| s.id = id }
  end

  # Ids follow the order the seed creates the statuses in after Redmine's
  # default data, so the query's own sort is reproduced.
  def hub
    names = { 1 => 'New', 5 => 'Closed', 7 => 'In Review', 8 => 'Active', 9 => 'Assigned', 10 => 'Reopened' }
    (1..6).each { |i| names[10 + i] = "Side #{i}" }
    statuses = names.transform_values.with_index { |name, _| name }.to_h { |id, name| [id, status(id, name)] }
    moves = { 0 => [1], 1 => [7, 8], 7 => [8, 11, 12], 8 => [5, 9, 11, 12, 13, 14, 15, 16], 9 => [5, 8],
              5 => [10], 10 => [5, 8] }
    (11..16).each { |side| moves[side] = [5, 8] }
    build(statuses, moves)
  end

  def chain
    statuses = { 1 => status(1, 'New'), 2 => status(2, 'In Progress'), 3 => status(3, 'Resolved'),
                 5 => status(5, 'Closed') }
    build(statuses, { 0 => [1], 1 => [2], 2 => [3], 3 => [5, 2] })
  end

  # Every kind of arrow and a status a new issue cannot reach: core's fallback
  # into New, a two-way pair, a move only the author may make, and Orphan.
  def kinds
    statuses = { 1 => status(1, 'New'), 2 => status(2, 'Assigned'), 3 => status(3, 'Resolved'),
                 5 => status(5, 'Closed'), 6 => status(6, 'Orphan') }
    build(statuses, { 0 => [1], 1 => [2], 2 => [1, 3], 3 => [5], 6 => [5] },
          special: { [0, 1] => { conditions: [], fallback: true }, [2, 3] => { conditions: ['author'] } })
  end

  def build(statuses, moves, special: {})
    nodes = [query::Node.new(status_id: 0, status: nil, mentioned: true)] +
            statuses.keys.sort.map { |id| query::Node.new(status_id: id, status: statuses[id], mentioned: true) }
    plain = { conditions: ['always'], fallback: false }
    edges = moves.keys.sort.flat_map do |from|
      moves[from].sort.map do |to|
        query::Edge.new(old_status_id: from, old_status: statuses[from], new_status_id: to, new_status: statuses[to],
                        roles: [], **plain, **special.fetch([from, to], {}))
      end
    end
    role = query::RoleState.new(role: Struct.new(:id, :name).new(3, 'Developer'), state: :own)
    query::Result.new(nodes: nodes, edges: edges, role_states: [role])
  end

  def fixture(name, graph)
    path = File.expand_path("../../test/graph/#{name}.json", __dir__)
    data = I18n.with_locale(:en) { helper.project_workflow_graph_data(helper.project_workflow_graph_drawing(graph)) }
    json = "#{JSON.pretty_generate(JSON.parse(data.to_json))}\n"
    File.write(path, json) if ENV['REGENERATE_GRAPH_FIXTURES']
    [json, File.read(path)]
  end

  it 'hands the browser the hub workflow the fixture holds, 31 moves on 23 lines' do
    built, committed = fixture('hub', hub)
    expect(built).to eq(committed)

    data = JSON.parse(built)
    expect(data['nodes'].size).to eq(13)
    expect(data['edges'].size).to eq(23)
    expect(data['edges'].count { |e| e['both'] }).to eq(8)
  end

  it 'hands the browser the small chain the fixture holds' do
    built, committed = fixture('chain', chain)
    expect(built).to eq(committed)
  end

  it 'hands the browser every kind of arrow, and the status nobody reaches, as the fixture holds' do
    built, committed = fixture('kinds', kinds)
    expect(built).to eq(committed)

    data = JSON.parse(built)
    expect(data['edges'].map { |e| [e['kind'], e['both']] })
      .to eq([['fallback', false], ['solid', true], ['conditional', false], ['solid', false], ['solid', false]])
    expect(data['nodes'].select { |n| n['outside'] }.map { |n| n['title'] }).to eq(['Orphan'])
  end
end
