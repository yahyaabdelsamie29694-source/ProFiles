require 'minitest/autorun'
require 'tmpdir'
$LOAD_PATH.unshift File.expand_path('../src', __dir__)
require 'ya_profiles/package'
P = YahyaA::ProFiles

def bx(id, min, max, **o) = { id: id, name: id, min: min, max: max, material: 'White 18', edges: '', square: true,
                              dims_mm: Array.new(3) { |i| max[i] - min[i] } }.merge(o)

# carcase 600 x 560 x 720, front at y = 0, door 596 x 716 x 18 in front of it (y -18 .. 0)
def cab(hinge: 'left')
  [bx('SideL', [0, 0, 0], [18, 560, 720], edges: 'L1'), bx('SideR', [582, 0, 0], [600, 560, 720], edges: 'L1'),
   bx('Bottom', [18, 0, 0], [582, 560, 18], edges: 'L1'), bx('Top', [18, 0, 702], [582, 560, 720], edges: 'L1'),
   bx('Door', [2, -18, 2], [598, 0, 718], edges: 'L1 L2 W1 W2', hinge: hinge)]
end

class TestHinges < Minitest::Test
  def test_left_hinges
    hs, notes = P::Hinges.holes(cab)
    assert_empty notes
    cups = hs.select { |h| h[:what] == 'hinge cup' }
    # viewer stands at y < 0 looking +y: left = small x
    assert_equal [[23.5, 0.0, 102.0], [23.5, 0.0, 618.0]], cups.map { |h| h[:point] }
    assert(cups.all? { |h| h[:board] == 'Door' && h[:axis] == 1 && h[:dir] == -1 && h[:dia] == 35 && h[:depth] == 13 })
    plates = hs.select { |h| h[:what] == 'hinge plate' }
    assert_equal 4, plates.size
    assert(plates.all? { |h| h[:board] == 'SideL' && h[:point][0] == 18 && h[:point][1] == 37 && h[:dir] == -1 })
    assert_equal [86.0, 118.0, 602.0, 634.0], plates.map { |h| h[:point][2] }.sort
  end

  def test_right_and_tall
    hs, = P::Hinges.holes(cab(hinge: 'right'))
    assert(hs.select { |h| h[:what] == 'hinge cup' }.all? { |h| h[:point][0] == 576.5 })
    assert(hs.select { |h| h[:what] == 'hinge plate' }.all? { |h| h[:board] == 'SideR' && h[:point][0] == 582 && h[:dir] == 1 })
    assert_equal 4, P::Hinges.rows(0, 2000, P::Hinges::RULE).size # 100 .. 1900 = 1800 > 700
  end

  def test_no_side_note
    _, notes = P::Hinges.holes([bx('Door', [0, 0, 0], [400, 18, 700], hinge: 'left')])
    assert_match(/no side panel found/, notes.first)
  end
end

class TestPackage < Minitest::Test
  def setup
    @r = P::Package.build(cab, title: 'Cab', gcode: { tools: { 15.0 => 1, 8.0 => 2, 35.0 => 4, 5.0 => 3 } })
    @f = @r[:files]
  end

  def test_files
    assert_equal ['Cab - cut list.csv', 'Cab - cut list.xlsx', 'Cab - labels.html', 'DXF/Bottom_564x560x18.dxf',
                  'DXF/Door_716x596x18.dxf', 'DXF/SideL_720x560x18.dxf', 'DXF/SideR_720x560x18.dxf', 'DXF/Top_564x560x18.dxf',
                  'GCODE/Bottom_564x560x18.nc', 'GCODE/Door_716x596x18.nc', 'GCODE/SideL_720x560x18.nc',
                  'GCODE/SideR_720x560x18.nc', 'GCODE/Top_564x560x18.nc', 'MPR/Bottom_564x560x18.mpr',
                  'MPR/Door_716x596x18.mpr', 'MPR/SideL_720x560x18.mpr', 'MPR/SideR_720x560x18.mpr',
                  'MPR/Top_564x560x18.mpr', 'NOTES.txt'], @f.keys.sort
    assert_includes @f['NOTES.txt'], 'Bottom_564x560x18: 4 horizontal hole(s) - not in the G-code'
  end

  def test_door_program
    m = @f['MPR/Door_716x596x18.mpr']
    assert_equal 2, m.scan('BohrVert').size
    assert_includes m, %(DU="35"\r\nTI="13")
  end

  def test_side_has_plates_and_sockets
    m = @f['MPR/SideL_720x560x18.mpr']
    assert_equal 4 + 4, m.scan('BohrVert').size
    assert_includes m, %(XA="86"\r\nYA="523"\r\nDU="5") # left side: Y runs from its rear, 560 - 37
  end

  def test_gcode
    g = @f['GCODE/Bottom_564x560x18.nc']
    assert_includes g, "T1 M6\r\nS6000 M3\r\nG81 X34 Y69 Z-15 R5 F1500\r\nX34 Y491\r\nX530 Y69\r\nX530 Y491\r\nG80"
    t, miss = P::Gcode.text('x', [{ x: 1, y: 2, dia: 12.0, depth: 5 }], {})
    assert_equal [12.0], miss
    assert_includes t, '(NO TOOL SET FOR D12'
    assert_equal({ 35.0 => 4, 8.0 => 2 }, P::Gcode.parse_tools('35=4, 8=2; x=1'))
  end

  def test_dxf
    d = @f['DXF/Bottom_564x560x18.dxf']
    assert_equal 4, d.scan("DRILL_V_D15_T15\r\n").size
    assert_equal 2, d.scan("DRILL_H_XP_D8_T34_Z9\r\n").size
    assert d.end_with?("EOF\r\n")
  end

  def test_edge_band_and_hardware
    rows = P::CutList.rows(cab)
    band = P::Package.edge_band(rows)
    # sides 2 x 720, bottom 564, top 564, door 2 x 716 + 2 x 596
    assert_in_delta (2 * 720 + 564 + 564 + 2 * 716 + 2 * 596) / 1000.0, band['White 18'], 0.0001
    x = @f['Cab - cut list.xlsx']
    assert_equal 'PK', x[0, 2]
    Dir.mktmpdir do |dir|
      File.binwrite(File.join(dir, 'c.xlsx'), x)
      out = `python3 -c "import zipfile,sys;z=zipfile.ZipFile(sys.argv[1]);print(z.testzip());print(z.read('xl/worksheets/sheet3.xml').decode())" #{File.join(dir, 'c.xlsx')}`
      assert_includes out, "None\n"
      assert_includes out, 'Concealed hinge</t></is></c><c r="B'
    end
  end

  def test_labels
    l = @f['Cab - labels.html']
    assert_equal 5, l.scan('<div class=l>').size
    assert_includes l, 'Door_716x596x18'
  end
end

class TestShelves < Minitest::Test
  def cab2(shelf_y: 20, gap: 0)
    [bx('SideL', [0, 0, 0], [18, 560, 720]), bx('SideR', [582, 0, 0], [600, 560, 720]),
     bx('Bottom', [18, 0, 0], [582, 560, 18]), bx('Top', [18, 0, 702], [582, 560, 720]),
     bx('Shelf', [18 + gap, shelf_y, 351], [582 - gap, 560, 369], shelf: 'loose')]
  end

  def test_loose_shelf
    hs, notes = P::Shelves.holes(cab2)
    assert_empty notes
    sup = hs.select { |h| h[:what] == 'shelf support' }
    assert_equal [[25.0, 89.0, 351.0], [25.0, 491.0, 351.0], [575.0, 89.0, 351.0], [575.0, 491.0, 351.0]],
                 sup.map { |h| h[:point] }.sort
    assert(sup.all? { |h| h[:axis] == 2 && h[:dir] == 1 && h[:dia] == 15 && h[:depth] == 14 })
    pins = hs.select { |h| h[:what] == 'shelf pin' }
    assert_equal 4, pins.size
    assert(pins.all? { |h| h[:point][2] == 360 && h[:dia] == 5 && h[:depth] == 12 })
    assert(pins.select { |h| h[:board] == 'SideL' }.all? { |h| h[:point][0] == 18 && h[:dir] == -1 })
    # no Rastex on a loose shelf
    jh, = P::Joints.holes(cab2)
    assert(jh.none? { |h| h[:board] == 'Shelf' })
  end

  def test_gap_and_small
    hs, notes = P::Shelves.holes(cab2(shelf_y: 400, gap: 1))
    assert_empty notes
    assert_equal [436.0, 524.0], hs.select { |h| h[:what] == 'shelf support' }.map { |h| h[:point][1] }.uniq.sort # 160 deep -> row 36
    assert(hs.select { |h| h[:what] == 'shelf pin' && h[:board] == 'SideL' }.all? { |h| h[:point][0] == 18 })
  end

  def test_package_counts
    r = P::Package.build(cab2, title: 'C')
    assert_includes r[:files]['MPR/Shelf_564x540x18.mpr'], %(DU="15"\r\nTI="14")
    assert_equal 4, r[:files]['MPR/Shelf_564x540x18.mpr'].scan('BohrVert').size
  end
end

class TestDrawers < Minitest::Test
  # carcase 600 x 560 x 720 (front y = 0); drawer box 16 mm sides 12.5 off the carcase sides,
  # from y 3 to 503, bottom of the box sides at z = 100
  def cab3
    [bx('SideL', [0, 0, 0], [18, 560, 720]), bx('SideR', [582, 0, 0], [600, 560, 720]),
     bx('Bottom', [18, 0, 0], [582, 560, 18]), bx('Top', [18, 0, 702], [582, 560, 720]),
     bx('BoxL', [30.5, 3, 100], [46.5, 503, 250], drawer: 'side'),
     bx('BoxR', [553.5, 3, 100], [569.5, 503, 250], drawer: 'side')]
  end

  def test_runner_holes
    hs, notes = P::Drawers.holes(cab3)
    assert_empty notes
    l = hs.select { |h| h[:board] == 'SideL' }
    assert_equal [[18.0, 37.0, 122.0], [18.0, 261.0, 122.0]], l.map { |h| h[:point] }
    assert(l.all? { |h| h[:axis] == 0 && h[:dir] == -1 && h[:dia] == 5 && h[:depth] == 13 })
    r = hs.select { |h| h[:board] == 'SideR' }
    assert(r.all? { |h| h[:point][0] == 582 && h[:dir] == 1 })
  end

  def test_front_at_the_other_end
    c = cab3.map { |b| b[:drawer] == 'side' ? b.merge(min: [b[:min][0], 57, 100], max: [b[:max][0], 557, 250]) : b }
    hs, = P::Drawers.holes(c)
    assert_equal [523.0, 299.0], hs.select { |h| h[:board] == 'SideL' }.map { |h| h[:point][1] } # front taken at y = 560
  end

  def test_no_side_and_package
    _, notes = P::Drawers.holes([bx('Box', [0, 0, 0], [16, 500, 150], drawer: 'side')])
    assert_match(/no carcase side within 30 mm/, notes.first)
    r = P::Package.build(cab3, title: 'D')
    assert_includes r[:files]['NOTES.txt'], 'Drawer runners'
    x = r[:files]['D - cut list.xlsx']
    assert_includes x, 'Drawer runner (pair)</t></is></c><c r="B5"><v>1</v>'
  end
end
