require 'minitest/autorun'
$LOAD_PATH.unshift File.expand_path('../src', __dir__)
require 'ya_profiles/joints'
require 'ya_profiles/mpr'
J = YahyaA::ProFiles::Joints
M = YahyaA::ProFiles::Mpr

def box(id, min, max) = { id: id, name: id, min: min, max: max }

# 600 W x 560 D x 720 H carcase: x = width, y = depth, z = height.
CAB = [
  box('SideL', [0, 0, 0], [18, 560, 720]),
  box('SideR', [582, 0, 0], [600, 560, 720]),
  box('Bottom', [18, 0, 0], [582, 560, 18]),
  box('Top', [18, 0, 702], [582, 560, 720]),
  box('Shelf', [18, 20, 351], [582, 560, 369]),
  box('Back', [18, 560, 0], [582, 568, 720]) # 8 mm back on the rear: not a Rastex joint
].freeze

class TestDrilling < Minitest::Test
  def setup
    @holes, @notes = J.holes(CAB)
  end

  def of(board, what) = @holes.select { |h| h[:board] == board && h[:what] == what }

  def test_positions
    assert_equal [69.0, 491.0], J.positions(0, 560, J::RASTEX_18)
    assert_equal [50.0], J.positions(0, 100, J::RASTEX_18)
    p = J.positions(0, 1200, J::RASTEX_18) # 69 .. 1131 = 1062 > 500 -> 4 rows
    assert_equal 4, p.size
    assert_in_delta 354.0, p[1] - p[0], 0.01
  end

  def test_bottom_holes
    cams = of('Bottom', 'cam')
    assert_equal 4, cams.size # 2 per side
    left = cams.select { |h| h[:point][0] < 300 }.sort_by { |h| h[:point][1] }
    assert_equal [[52.0, 69.0, 18.0], [52.0, 491.0, 18.0]], left.map { |h| h[:point] }
    assert(left.all? { |h| h[:axis] == 2 && h[:dir] == -1 && h[:dia] == 15 && h[:depth] == 15 })
    bolts = of('Bottom', 'bolt').select { |h| h[:point][0] < 300 }
    assert(bolts.all? { |h| h[:point][0] == 18 && h[:point][2] == 9 && h[:axis] == 0 && h[:dir] == 1 && h[:depth] == 34 })
  end

  def test_top_cams_inside
    assert(of('Top', 'cam').all? { |h| h[:point][2] == 702 && h[:dir] == 1 })
  end

  def test_sockets_meet_bolts
    sl = of('SideL', 'socket')
    assert_equal 6, sl.size # bottom, top, shelf
    assert(sl.all? { |h| h[:point][0] == 18 && h[:dir] == -1 && h[:depth] == 14.5 })
    bolts = @holes.select { |h| h[:what] == 'bolt' }.map { |h| h[:point] }.sort
    socks = @holes.select { |h| h[:what] == 'socket' }.map { |h| h[:point] }.sort
    assert_equal bolts, socks
    # the shelf (set back 20 from the front) gets its rows from its own front edge
    assert_equal [89.0, 491.0], of('SideL', 'socket').select { |h| h[:point][2] == 360 }.map { |h| h[:point][1] }.sort
  end

  def test_back_and_thickness_notes
    assert_empty of('Back', 'cam')
    assert_empty @notes # the 8 mm back is face-to-edge on the boards' rear: no joint found
    _, notes = J.holes([box('A', [0, 0, 0], [16, 400, 700]), box('B', [16, 0, 0], [500, 400, 16])])
    assert_equal "B -> A: A is 16 mm - socket depth for boards under 17.5 mm not set, not drilled", notes.first
  end

  def test_bottom_program
    prog = M.programs(CAB[2], of('Bottom', 'cam') + of('Bottom', 'bolt'))
    a = prog['A']
    assert_nil prog['B']
    assert_includes a, "_BSX=564.000000\r\n_BSY=560.000000\r\n_BSZ=18.000000"
    assert_equal 4, a.scan('<102 \\BohrVert\\').size
    assert_equal 4, a.scan('<103 \\BohrHoriz\\').size
    assert_includes a, %(XA="34"\r\nYA="69"\r\nDU="15"\r\nTI="15")
    assert_includes a, %(XA="530"\r\nYA="491"\r\nDU="15")
    assert_includes a, %(XA="0"\r\nYA="69"\r\nZA="9"\r\nWI="0"\r\nDU="8"\r\nTI="34"\r\nBM="XP")
    assert_includes a, %(XA="l"\r\nYA="491"\r\nZA="9"\r\nWI="180"\r\nDU="8"\r\nTI="34"\r\nBM="XM")
    assert a.end_with?("!\r\n")
  end

  def test_top_rolled_over_cams_on_face_a
    prog = M.programs(CAB[3], of('Top', 'cam') + of('Top', 'bolt'))
    assert_nil prog['B']
    assert_equal 4, prog['A'].scan('BohrVert').size
    # rolled about X: Y = w - y, the bolts still mid-thickness
    assert_includes prog['A'], %(YA="69")
    assert_includes prog['A'], %(ZA="9")
  end

  def test_right_side_sockets_on_face_a
    prog = M.programs(CAB[1], of('SideR', 'socket'))
    assert_nil prog['B']
    assert_equal 6, prog['A'].scan('BohrVert').size
    assert_includes prog['A'], %(TI="14.5")
  end

  def test_frame_never_mirrored
    CAB.each do |b|
      f = M.frame(b)
      ex, ey = [0, 1].map { |i| v = [0, 0, 0]; v[f[:ax][i]] = i == 1 ? f[:ys] : 1; v }
      ez = [0, 0, 0]; ez[f[:ax][2]] = 1
      cross = [ex[1] * ey[2] - ex[2] * ey[1], ex[2] * ey[0] - ex[0] * ey[2], ex[0] * ey[1] - ex[1] * ey[0]]
      assert_equal ez, cross, "#{b[:id]} frame is a mirror image"
    end
  end

  def test_both_faces_gives_b_program
    b = box('Mid', [0, 0, 0], [500, 300, 18])
    hs = [{ board: 'Mid', what: 'x', point: [100, 50, 18], axis: 2, dir: -1, dia: 8, depth: 12 },
          { board: 'Mid', what: 'x', point: [200, 50, 0], axis: 2, dir: 1, dia: 5, depth: 10 }]
    prog = M.programs(b, hs)
    refute_nil prog['B']
    assert_includes prog['B'], %(XA="200"\r\nYA="250"\r\nDU="5") # face B: Y mirrored
  end
end

class TestMinifix < Minitest::Test
  def test_minifix_18_and_19
    hs, notes = J.holes(CAB, J::MINIFIX_15)
    assert_empty notes
    cams = hs.select { |h| h[:what] == 'cam' }
    assert_equal 12, cams.size
    assert(cams.all? { |h| h[:depth] == 13.5 && h[:dia] == 15 })
    assert_equal [52.0, 69.0, 18.0], cams.select { |h| h[:board] == 'Bottom' }.min_by { |h| [h[:point][0], h[:point][1]] }[:point]
    c19 = [box('S', [0, 0, 0], [19, 500, 700]), box('B', [19, 0, 0], [519, 500, 19])]
    h19, = J.holes(c19, J::MINIFIX_15)
    assert(h19.select { |h| h[:what] == 'cam' }.all? { |h| h[:depth] == 14.0 })
    assert(h19.select { |h| h[:what] == 'bolt' }.all? { |h| h[:point][2] == 9.5 }) # dim. A = 9.5
    _, n16 = J.holes([box('S', [0, 0, 0], [16, 500, 700]), box('B', [16, 0, 0], [516, 500, 16])], J::MINIFIX_15)
    assert_match(/socket depth for boards under 17.5 mm not set/, n16.first)
  end

  def test_rastex_unchanged
    assert_equal 15.0, J.cam_depth(J::RASTEX_18, 18.0)
    assert_equal 15.0, J.cam_depth(J::RASTEX_18, 19.0)
    assert_equal 12.7, J.cam_depth(J::RASTEX_18, 16.0) # Hettich 71948
    assert_equal 15.7, J.cam_depth(J::RASTEX_18, 22.0) # Hettich 71952
    assert_nil J.cam_depth(J::RASTEX_18, 25.0)
  end

  def test_other_thicknesses
    # 16 mm shelf into 18 mm sides: Rastex housing 12.7 deep, bolt 8 from the cam face
    hs, notes = J.holes([box('S', [0, 0, 0], [18, 500, 700]), box('B', [18, 0, 300], [518, 500, 316])])
    assert_empty notes
    assert(hs.select { |h| h[:what] == 'cam' }.all? { |h| h[:depth] == 12.7 && h[:point][2] == 316 })
    assert(hs.select { |h| h[:what] == 'bolt' }.all? { |h| h[:point][2] == 308 })
    # 25 mm board, Minifix "from 23": 16.5 deep, A 11.5 from the cam face (not the middle)
    h25, n25 = J.holes([box('S', [0, 0, 0], [25, 500, 700]), box('B', [25, 0, 0], [525, 500, 25])], J::MINIFIX_15)
    assert_empty n25
    assert(h25.select { |h| h[:what] == 'cam' }.all? { |h| h[:depth] == 16.5 && h[:point][2] == 25 })
    assert(h25.select { |h| h[:what] == 'bolt' }.all? { |h| h[:point][2] == 13.5 })
    _, nr = J.holes([box('S', [0, 0, 0], [25, 500, 700]), box('B', [25, 0, 0], [525, 500, 25])])
    assert_match(/25 mm board - no Rastex 15 housing/, nr.first)
  end
end
