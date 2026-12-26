# Pure Ruby: a board + its holes (world mm) -> woodWOP MPR text.
# Program frame: X along the board's length, Y along its width, Z up from the
# face on the table (face B); never a mirror image of the board.
module YahyaA
  module ProFiles
    module Mpr
      EVEN = [[0, 1, 2], [1, 2, 0], [2, 0, 1]].freeze

      module_function

      def fmt(v)
        v = (v.to_f * 1000).round / 1000.0
        v == v.round ? v.round.to_s : v.to_s
      end

      # Local frame of a board: { l:, w:, t:, map: ->(point) [x, y, z], dir: ->(axis, sign) [axis', sign'] }
      def frame(b)
        s = Array.new(3) { |i| b[:max][i] - b[:min][i] }
        ax = [0, 1, 2].sort_by { |i| [-s[i], i] }
        ys = EVEN.include?(ax) ? 1 : -1 # flip Y when (L, W, T) would be left-handed
        { ax: ax, ys: ys, l: s[ax[0]], w: s[ax[1]], t: s[ax[2]], min: b[:min], max: b[:max] }
      end

      def to_local(f, p)
        a, b, c = f[:ax]
        y = f[:ys] > 0 ? p[b] - f[:min][b] : f[:max][b] - p[b]
        [p[a] - f[:min][a], y, p[c] - f[:min][c]]
      end

      def dir_local(f, axis, dir)
        i = f[:ax].index(axis)
        [i, i == 1 ? dir * f[:ys] : dir]
      end

      # Holes in program coordinates; the board is rolled over (about X) when
      # that puts more of its face holes on face A.
      def local_holes(b, holes)
        f = frame(b)
        hs = holes.map do |h|
          x, y, z = to_local(f, h[:point])
          i, d = dir_local(f, h[:axis], h[:dir])
          h.merge(x: x, y: y, z: z, i: i, d: d)
        end
        up = hs.count { |h| h[:i] == 2 && h[:d] < 0 }
        down = hs.count { |h| h[:i] == 2 && h[:d] > 0 }
        if down > up
          hs = hs.map { |h| h.merge(y: f[:w] - h[:y], z: f[:t] - h[:z], d: h[:i].zero? ? h[:d] : -h[:d]) }
        end
        [f, hs]
      end

      HEADER = <<~H.freeze
        [H
        VERSION="4.0 Alpha"
        OP="1"
        FM="1"
        MAT="HOMAG"
        INCH="0"
        VIEW="NOMIRROR"
        ANZ="1"
        MATERIAL="%<mat>s"
        ARTICLE="%<name>s"
        _BSX=%<l>s
        _BSY=%<w>s
        _BSZ=%<t>s
        _FNX=0.000000
        _FNY=0.000000
        _RNX=0.000000
        _RNY=0.000000
        _RNZ=0.000000
        _RX=%<l>s
        _RY=%<w>s

        [001
        l="%<li>s"
        KM="Length in X"
        w="%<wi>s"
        KM="Width in Y"
        t="%<ti>s"
        KM="Thickness in Z"

        <100 \\WerkStck\\
        LA="l"
        BR="w"
        DI="t"
        FNX="0"
        FNY="0"
        AX="0"
        AY="0"
      H

      def vert(x, y, h, ori)
        ['<102 \\BohrVert\\', %(XA="#{fmt(x)}"), %(YA="#{fmt(y)}"), %(DU="#{fmt(h[:dia])}"), %(TI="#{fmt(h[:depth])}"),
         'BM="LS"', 'AN="1"', 'KAT="Bohren vertikal"', 'MNM="Vertical drilling"', %(ORI="#{ori}"), 'KO="00"', '']
      end

      SIDE = { [0, 1] => ['XP', 0], [0, -1] => ['XM', 180], [1, 1] => ['YP', 90], [1, -1] => ['YM', 270] }.freeze

      def horiz(h, ori)
        bm, wi = SIDE.fetch([h[:i], h[:d]])
        xs = { 'XP' => '0', 'XM' => 'l' }.fetch(bm, fmt(h[:x]))
        ys = { 'YP' => '0', 'YM' => 'w' }.fetch(bm, fmt(h[:y]))
        ['<103 \\BohrHoriz\\', %(XA="#{xs}"), %(YA="#{ys}"), %(ZA="#{fmt(h[:z])}"), %(WI="#{wi}"), %(DU="#{fmt(h[:dia])}"),
         %(TI="#{fmt(h[:depth])}"), %(BM="#{bm}"), 'AN="1"', 'KAT="Horizontalbohren"', 'MNM="Horizontal drilling"',
         %(ORI="#{ori}"), 'KO="00"', '']
      end

      def text(name, mat, f, lines)
        head = format(HEADER, mat: mat.to_s.tr('"', "'"), name: name.to_s.tr('"', "'"),
                              l: format('%.6f', f[:l]), w: format('%.6f', f[:w]), t: format('%.6f', f[:t]),
                              li: fmt(f[:l]), wi: fmt(f[:w]), ti: fmt(f[:t]))
        (head.split("\n") + [''] + lines + ['!']).join("\r\n") + "\r\n"
      end

      # Program operations, ready for any writer:
      # { f:, a: vertical on face A, b: vertical on face B (Y mirrored), h: horizontal }
      def ops(b, holes)
        f, hs = local_holes(b, holes)
        out = { f: f, a: [], b: [], h: [] }
        hs.sort_by { |h| [h[:i] == 2 ? 0 : 1, h[:x].round(1), h[:y].round(1)] }.each do |h|
          if h[:i] == 2
            if h[:d] < 0 then out[:a] << h
            else out[:b] << h.merge(y: f[:w] - h[:y])
            end
          else
            out[:h] << h.merge(bm: SIDE.fetch([h[:i], h[:d]])[0])
          end
        end
        out
      end

      # => { 'A' => text, 'B' => text or nil }
      def programs(b, holes, name: b[:name], material: '')
        o = ops(b, holes)
        ori = 0
        a_ops = o[:a].flat_map { |h| vert(h[:x], h[:y], h, ori += 1) } + o[:h].flat_map { |h| horiz(h, ori += 1) }
        b_ops = o[:b].flat_map { |h| vert(h[:x], h[:y], h, ori += 1) }
        { 'A' => text(name, material, o[:f], a_ops), 'B' => (b_ops.empty? ? nil : text("#{name}_B", material, o[:f], b_ops)) }
      end
    end
  end
end
