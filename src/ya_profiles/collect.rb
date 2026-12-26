# Walks the model and turns every "board" (a group / component with no
# group or component inside it) into a Hash for CutList.
module YahyaA
  module ProFiles
    module Collect
      DICT = 'ProFiles'.freeze

      module_function

      def definition_of(e)
        e.definition
      end

      def container?(e)
        e.is_a?(Sketchup::Group) || e.is_a?(Sketchup::ComponentInstance)
      end

      def leaf?(e)
        definition_of(e).entities.none? { |c| container?(c) }
      end

      # Size of the board in mm: the definition's box scaled by the whole
      # transformation chain (parents included).
      def dims_mm(e, tr)
        bb = definition_of(e).bounds
        sx = Geom::Vector3d.new(1, 0, 0).transform(tr).length.to_f
        sy = Geom::Vector3d.new(0, 1, 0).transform(tr).length.to_f
        sz = Geom::Vector3d.new(0, 0, 1).transform(tr).length.to_f
        [bb.width.to_f * sx, bb.height.to_f * sy, bb.depth.to_f * sz].map { |inch| inch * 25.4 }
      end

      def material_name(e, inherited)
        m = e.material || inherited
        if m.nil?
          faces = definition_of(e).entities.grep(Sketchup::Face)
          m = faces.map(&:material).compact.group_by(&:itself).max_by { |_, v| v.size }&.first
        end
        m ? m.display_name : ''
      end

      def part_name(e)
        n = e.name.to_s
        n = definition_of(e).name.to_s if n.strip.empty? && e.is_a?(Sketchup::ComponentInstance)
        n
      end

      # World box in mm, and whether the board stands square to the axes
      # (only square boards are drilled).
      def world_box(e, tr)
        bb = definition_of(e).bounds
        pts = (0..7).map { |i| bb.corner(i).transform(tr) }
        mn = Array.new(3) { |k| pts.map { |p| p.to_a[k].to_f }.min * 25.4 }
        mx = Array.new(3) { |k| pts.map { |p| p.to_a[k].to_f }.max * 25.4 }
        square = [[1, 0, 0], [0, 1, 0], [0, 0, 1]].all? do |v|
          w = Geom::Vector3d.new(*v).transform(tr).to_a.map(&:to_f)
          w.count { |c| c.abs > 1e-6 } == 1
        end
        [mn, mx, square]
      end

      def boards(entities, tr = Geom::Transformation.new, mat = nil, out = [])
        entities.each do |e|
          next unless container?(e)
          next if e.respond_to?(:hidden?) && e.hidden?
          t = tr * e.transformation
          if leaf?(e)
            mn, mx, square = world_box(e, t)
            out << { id: out.size, name: part_name(e), dims_mm: dims_mm(e, t),
                     material: material_name(e, mat),
                     edges: e.get_attribute(DICT, 'edges', ''),
                     hinge: e.get_attribute(DICT, 'hinge', ''),
                     shelf: e.get_attribute(DICT, 'shelf', ''),
                     drawer: e.get_attribute(DICT, 'drawer', ''),
                     min: mn, max: mx, square: square }
          else
            boards(definition_of(e).entities, t, e.material || mat, out)
          end
        end
        out
      end
    end
  end
end
