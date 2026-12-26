require 'sketchup.rb'
require 'fileutils'
require_relative 'collect'
require_relative 'package'

module YahyaA
  module ProFiles
    PREFS = 'YahyaA_ProFiles'.freeze

    module_function

    def scope_entities(model)
      sel = model.selection.to_a.select { |e| Collect.container?(e) }
      sel.empty? ? model.active_entities : sel
    end

    def boards_or_warn(model)
      boards = Collect.boards(scope_entities(model))
      UI.messagebox('No boards found. Make every board a Group or Component.') if boards.empty?
      boards
    end

    def title_of(model)
      t = File.basename(model.path.to_s, '.skp')
      t.empty? ? 'ProFiles' : t
    end

    def export_cut_list
      model = Sketchup.active_model
      boards = boards_or_warn(model)
      return if boards.empty?
      rows = CutList.rows(boards)
      path = UI.savepanel('Save cut list', '', "#{title_of(model)} - cut list.csv")
      return unless path
      File.write(path, CutList.to_csv(rows))
      UI.messagebox("Cut list saved: #{rows.size} lines, #{boards.size} boards.\n" \
                    "L = longest side (grain assumed along L) - check before cutting.")
    end

    def connector
      c = Sketchup.read_default(PREFS, 'connector', 'Rastex 15').to_s
      Joints::RULES.key?(c) ? c : 'Rastex 15'
    end

    def set_connector(c)
      Sketchup.write_default(PREFS, 'connector', c)
      UI.messagebox("Connector: #{c}")
    end

    def gcode_settings
      {
        tools: Gcode.parse_tools(Sketchup.read_default(PREFS, 'tools', '')),
        safe_z: Sketchup.read_default(PREFS, 'safe_z', 20.0).to_f,
        r_plane: Sketchup.read_default(PREFS, 'r_plane', 5.0).to_f,
        feed: Sketchup.read_default(PREFS, 'feed', 1500).to_i,
        rpm: Sketchup.read_default(PREFS, 'rpm', 6000).to_i,
        tool_change: Sketchup.read_default(PREFS, 'tool_change', 'Yes') == 'Yes'
      }
    end

    def edit_gcode_settings
      s = gcode_settings
      prompts = ['Tools: diameter=tool no. (e.g. 35=4, 15=1, 8=2, 5=3)', 'Safe Z (mm)', 'R plane above the board (mm)',
                 'Feed (mm/min)', 'Spindle (rpm)', 'Tool change (T M6)']
      tools = s[:tools].map { |d, t| "#{Mpr.fmt(d)}=#{t}" }.join(', ')
      res = UI.inputbox(prompts, [tools, s[:safe_z], s[:r_plane], s[:feed], s[:rpm], s[:tool_change] ? 'Yes' : 'No'],
                        ['', '', '', '', '', 'Yes|No'], 'ProFiles - G-code settings (your machine)')
      return false unless res
      %w[tools safe_z r_plane feed rpm tool_change].each_with_index { |k, i| Sketchup.write_default(PREFS, k, res[i].to_s) }
      true
    end

    # Everything in one folder: cut list (xlsx + csv), MPR, DXF, G-code, labels, NOTES.
    def export_production_files
      model = Sketchup.active_model
      boards = boards_or_warn(model)
      return if boards.empty?
      dir = UI.select_directory(title: 'Folder for the production files')
      return unless dir
      res = Package.build(boards, title: title_of(model), gcode: gcode_settings, connector: connector)
      res[:files].each do |rel, txt|
        path = File.join(dir, rel)
        FileUtils.mkdir_p(File.dirname(path))
        File.binwrite(path, txt)
      end
      UI.messagebox("#{res[:files].size} files saved: #{res[:programs]} programs, #{res[:holes]} holes.\n" \
                    "#{res[:notes].size} note(s) - see NOTES.txt.\nVerify the first piece on your machine.")
    end

    def selected
      Sketchup.active_model.selection.to_a.select { |e| Collect.container?(e) }
    end

    # One Undo step for every change to the model.
    def tag(key, value, op)
      items = selected
      return UI.messagebox('Select one or more boards first.') if items.empty?
      model = Sketchup.active_model
      model.start_operation("ProFiles: #{op}", true)
      items.each { |e| e.set_attribute(Collect::DICT, key, value) }
      model.commit_operation
    end

    def set_edge_band
      items = selected
      return UI.messagebox('Select one or more boards first.') if items.empty?
      cur = items.first.get_attribute(Collect::DICT, 'edges', '')
      res = UI.inputbox(['Edge band sides (L1 L2 W1 W2)'], [cur], 'ProFiles - Edge band')
      tag('edges', CutList.clean_edges(res[0]), 'Edge band') if res
    end

    unless file_loaded?(__FILE__)
      menu = UI.menu('Extensions').add_submenu('ProFiles')
      menu.add_item('Export production files...') { export_production_files }
      menu.add_item('Export cut list (CSV)...') { export_cut_list }
      menu.add_separator if menu.respond_to?(:add_separator)
      menu.add_item('Edge band for selected boards...') { set_edge_band }
      menu.add_item('Door: hinges on the left') { tag('hinge', 'left', 'Hinges left') }
      menu.add_item('Door: hinges on the right') { tag('hinge', 'right', 'Hinges right') }
      menu.add_item('Door: no hinges') { tag('hinge', '', 'No hinges') }
      menu.add_item('Shelf: loose (on pins)') { tag('shelf', 'loose', 'Loose shelf') }
      menu.add_item('Shelf: fixed (Rastex)') { tag('shelf', '', 'Fixed shelf') }
      menu.add_item('Drawer: box side (runner holes)') { tag('drawer', 'side', 'Drawer box side') }
      menu.add_item('Drawer: not a box side') { tag('drawer', '', 'Not a drawer box side') }
      menu.add_separator if menu.respond_to?(:add_separator)
      menu.add_item('Connector: Rastex 15') { set_connector('Rastex 15') }
      menu.add_item('Connector: Minifix 15') { set_connector('Minifix 15') }
      menu.add_item('G-code settings...') { edit_gcode_settings }
      UI.add_context_menu_handler do |ctx|
        if Sketchup.active_model.selection.any? { |e| Collect.container?(e) }
          sub = ctx.add_submenu('ProFiles')
          sub.add_item('Edge band...') { set_edge_band }
          sub.add_item('Door: hinges left') { tag('hinge', 'left', 'Hinges left') }
          sub.add_item('Door: hinges right') { tag('hinge', 'right', 'Hinges right') }
          sub.add_item('Door: no hinges') { tag('hinge', '', 'No hinges') }
          sub.add_item('Shelf: loose (on pins)') { tag('shelf', 'loose', 'Loose shelf') }
          sub.add_item('Shelf: fixed (Rastex)') { tag('shelf', '', 'Fixed shelf') }
          sub.add_item('Drawer: box side (runner holes)') { tag('drawer', 'side', 'Drawer box side') }
          sub.add_item('Drawer: not a box side') { tag('drawer', '', 'Not a drawer box side') }
        end
      end
      file_loaded(__FILE__)
    end
  end
end
