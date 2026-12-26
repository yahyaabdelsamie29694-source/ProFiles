# Runs main.rb's export with SketchUp's API mocked: the menus load and a
# 5-board carcase gives its MPR files + NOTES.txt.
require 'minitest/autorun'
require 'tmpdir'
$LOAD_PATH.unshift File.expand_path('stub', __dir__)
require_relative 'test_all' # mocks + helpers (board, MM)

$loaded = {}
def file_loaded?(f) = $loaded[f]
def file_loaded(f) = $loaded[f] = true
module UI
  class Menu
    attr_reader :items
    def initialize = @items = {}
    def add_submenu(_n) = self
    def add_item(n, &b) = @items[n] = b
    def add_separator = nil
  end
  MENU = Menu.new
  class << self
    attr_accessor :dir, :said
    def menu(_n) = MENU
    def add_context_menu_handler(&_b) = nil
    def select_directory(**) = dir
    def messagebox(t) = (self.said = t)
  end
end
module Sketchup
  Model = Struct.new(:selection, :active_entities, :path)
  class << self
    attr_accessor :active_model
    def read_default(_s, _k, d = nil) = d
    def write_default(*) = true
  end
end
module YahyaA; module ProFiles; VERSION = '0.0.test'; end; end # set by the loader in SketchUp
require 'ya_profiles/main'

class TestMain < Minitest::Test
  def mv(x, y, z) = Geom::Transformation.new([1, 1, 1], [x * MM, y * MM, z * MM])

  def test_export_drilling
    parts = [board(18, 560, 720, name: 'Side', tr: mv(0, 0, 0)), board(18, 560, 720, name: 'Side', tr: mv(582, 0, 0)),
             board(564, 560, 18, name: 'Bottom', tr: mv(18, 0, 0)), board(564, 560, 18, name: 'Top', tr: mv(18, 0, 702)),
             board(564, 540, 18, name: 'Shelf', tr: mv(18, 20, 351))]
    cab = Sketchup::Group.new(Sketchup::Definition.new(parts, 'Cab', nil), tr: mv(1000, 0, 0))
    Sketchup.active_model = Sketchup::Model.new([], [cab], '')
    Dir.mktmpdir do |d|
      UI.dir = d
      UI::MENU.items.fetch('Export production files...').call
      assert_equal ['DXF', 'GCODE', 'MPR', 'NOTES.txt', 'ProFiles - cut list.csv', 'ProFiles - cut list.xlsx',
                    'ProFiles - labels.html'], Dir.children(d).sort
      assert_equal ['Bottom_564x560x18.mpr', 'Shelf_564x540x18.mpr', 'Side_720x560x18.mpr',
                    'Side_720x560x18_2.mpr', 'Top_564x560x18.mpr'], Dir.children(File.join(d, 'MPR')).sort
      assert_match(/5 programs, 36 holes/, UI.said)
      assert_includes File.binread(File.join(d, 'MPR', 'Bottom_564x560x18.mpr')), %(XA="34"\r\nYA="69"\r\nDU="15"\r\nTI="15")
    end
  end
end
