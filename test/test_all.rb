require 'minitest/autorun'
# --- minimal SketchUp / Geom mocks -------------------------------------
module Geom
  class Vector3d
    attr_reader :a
    def initialize(x, y, z) = @a = [x, y, z]
    def transform(t) = Vector3d.new(*@a.each_with_index.map { |v, i| v * t.s[i] })
    def length = Math.sqrt(@a.sum { |v| v * v })
    def to_a = @a
  end
  class Point3d
    def initialize(*a) = @a = a
    def transform(t) = Point3d.new(*@a.each_with_index.map { |v, i| v * t.s[i] + t.o[i] })
    def to_a = @a
  end
  class Transformation   # scale + move mock (no rotation)
    attr_reader :s, :o
    def initialize(s = [1, 1, 1], o = [0, 0, 0]) = (@s, @o = s, o)
    def *(b) = Transformation.new(@s.zip(b.s).map { |x, y| x * y }, (0..2).map { |i| @s[i] * b.o[i] + @o[i] })
  end
end
module Sketchup
  Bounds = Struct.new(:width, :height, :depth) do
    def corner(i) = Geom::Point3d.new(i & 1 == 0 ? 0 : width, i & 2 == 0 ? 0 : height, i & 4 == 0 ? 0 : depth)
  end
  Mat = Struct.new(:display_name)
  class Face; attr_accessor :material; end
  class Definition
    attr_accessor :entities, :name, :bounds
    def initialize(ents, name, b) = (@entities, @name, @bounds = ents, name, b)
  end
  class ComponentInstance
    attr_accessor :definition, :name, :material, :transformation, :attrs
    def initialize(d, name: '', mat: nil, tr: Geom::Transformation.new, edges: nil)
      @definition, @name, @material, @transformation = d, name, mat, tr
      @attrs = edges ? { 'edges' => edges } : {}
    end
    def hidden? = false
    def get_attribute(_d, k, df = nil) = @attrs.fetch(k, df)
  end
  class Group < ComponentInstance; end
end
$LOAD_PATH.unshift File.expand_path('../src', __dir__)
require 'ya_profiles/cutlist'
require 'ya_profiles/collect'
CL = YahyaA::ProFiles::CutList
CO = YahyaA::ProFiles::Collect
MM = 1 / 25.4

def board(l, w, t, name: '', mat: nil, edges: nil, tr: Geom::Transformation.new, cls: Sketchup::Group)
  d = Sketchup::Definition.new([Sketchup::Face.new], name, Sketchup::Bounds.new(l * MM, w * MM, t * MM))
  cls.new(d, name: name, mat: mat, tr: tr, edges: edges)
end

class TestProFiles < Minitest::Test
  def test_lwt_and_rounding
    assert_equal({ l: 720.0, w: 560.0, t: 18.0 }, CL.lwt([18.0001, 720.04, 559.96]))
  end

  def test_grouping_and_csv
    white = Sketchup::Mat.new('White 18')
    side = board(720, 560, 18, name: 'Side', mat: white, edges: 'l1')
    cab = Sketchup::Group.new(Sketchup::Definition.new([side, board(720, 560, 18, name: 'Side', mat: white, edges: 'L1'),
                                                        board(564, 560, 18, name: 'Bottom')], 'Cab', nil))
    rows = CL.rows(CO.boards([cab]))
    assert_equal 2, rows.size
    s = rows.find { |r| r[:part] == 'Side' }
    assert_equal [720.0, 560.0, 18.0, 2, 'White 18', 'L1'], s.values_at(:l, :w, :t, :qty, :material, :edges)
    b = rows.find { |r| r[:part] == 'Bottom' }
    assert_equal '(no material)', b[:material]
    csv = CL.to_csv(rows)
    assert_includes csv, "Side,720,560,18,2,White 18,L1\r\n"
  end

  def test_parent_scale_and_inherited_material
    oak = Sketchup::Mat.new('Oak, 18')
    inner = board(500, 400, 18, name: 'Shelf')
    parent = Sketchup::Group.new(Sketchup::Definition.new([inner], 'P', nil), mat: oak,
                                 tr: Geom::Transformation.new([1.2, 1, 1]))
    r = CL.rows(CO.boards([parent])).first
    assert_equal [600.0, 400.0, 18.0], r.values_at(:l, :w, :t)
    assert_includes CL.to_csv([r]), '"Oak, 18"'
  end

  def test_component_name_falls_back_to_definition
    r = CL.rows(CO.boards([board(300, 200, 16, name: 'Door', cls: Sketchup::ComponentInstance).tap { |c| c.name = '' }]))
    assert_equal 'Door', r.first[:part]
  end

  def test_world_box
    b = CO.boards([board(720, 560, 18)]).first
    assert_equal [0, 0, 0], b[:min].map(&:round)
    assert_equal [720, 560, 18], b[:max].map(&:round)
    assert b[:square]
  end

  def test_edges_clean
    assert_equal 'L1 W1 W2', CL.clean_edges('w2, l1 ; W1 x')
  end
end
