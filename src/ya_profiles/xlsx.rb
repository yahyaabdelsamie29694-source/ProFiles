# Pure Ruby: a minimal .xlsx writer (no gems - SketchUp ships none).
# sheets = [[name, rows]] where a row is an Array of String / Numeric.
require 'zlib'

module YahyaA
  module ProFiles
    module Xlsx
      module_function

      def esc(s)
        s.to_s.gsub('&', '&amp;').gsub('<', '&lt;').gsub('>', '&gt;').gsub('"', '&quot;')
      end

      def col(i)
        s = ''
        i += 1
        while i > 0
          i, r = (i - 1).divmod(26)
          s = (65 + r).chr + s
        end
        s
      end

      def sheet_xml(rows)
        body = rows.each_with_index.map do |row, r|
          cells = row.each_with_index.map do |v, c|
            ref = "#{col(c)}#{r + 1}"
            st = r.zero? ? ' s="1"' : ''
            if v.is_a?(Numeric)
              %(<c r="#{ref}"#{st}><v>#{v}</v></c>)
            else
              %(<c r="#{ref}" t="inlineStr"#{st}><is><t xml:space="preserve">#{esc(v)}</t></is></c>)
            end
          end
          %(<row r="#{r + 1}">#{cells.join}</row>)
        end
        '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>' \
          '<worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">' \
          "<sheetData>#{body.join}</sheetData></worksheet>"
      end

      def parts(sheets)
        n = sheets.size
        files = {}
        files['[Content_Types].xml'] =
          '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>' \
          '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">' \
          '<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>' \
          '<Default Extension="xml" ContentType="application/xml"/>' \
          '<Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/>' \
          '<Override PartName="/xl/styles.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.styles+xml"/>' +
          (1..n).map { |i| %(<Override PartName="/xl/worksheets/sheet#{i}.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/>) }.join +
          '</Types>'
        files['_rels/.rels'] =
          '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>' \
          '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">' \
          '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="xl/workbook.xml"/>' \
          '</Relationships>'
        files['xl/workbook.xml'] =
          '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>' \
          '<workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" ' \
          'xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships"><sheets>' +
          sheets.each_with_index.map { |(name, _), i| %(<sheet name="#{esc(name[0, 31])}" sheetId="#{i + 1}" r:id="rId#{i + 1}"/>) }.join +
          '</sheets></workbook>'
        files['xl/_rels/workbook.xml.rels'] =
          '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>' \
          '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">' +
          (1..n).map { |i| %(<Relationship Id="rId#{i}" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet" Target="worksheets/sheet#{i}.xml"/>) }.join +
          %(<Relationship Id="rId#{n + 1}" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/styles" Target="styles.xml"/>) +
          '</Relationships>'
        files['xl/styles.xml'] =
          '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>' \
          '<styleSheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">' \
          '<fonts count="2"><font><sz val="11"/><name val="Calibri"/></font><font><b/><sz val="11"/><name val="Calibri"/></font></fonts>' \
          '<fills count="2"><fill><patternFill patternType="none"/></fill><fill><patternFill patternType="gray125"/></fill></fills>' \
          '<borders count="1"><border><left/><right/><top/><bottom/><diagonal/></border></borders>' \
          '<cellStyleXfs count="1"><xf numFmtId="0" fontId="0" fillId="0" borderId="0"/></cellStyleXfs>' \
          '<cellXfs count="2"><xf numFmtId="0" fontId="0" fillId="0" borderId="0" xfId="0"/>' \
          '<xf numFmtId="0" fontId="1" fillId="0" borderId="0" xfId="0" applyFont="1"/></cellXfs>' \
          '<cellStyles count="1"><cellStyle name="Normal" xfId="0" builtinId="0"/></cellStyles>' \
          '</styleSheet>'
        sheets.each_with_index { |(_, rows), i| files["xl/worksheets/sheet#{i + 1}.xml"] = sheet_xml(rows) }
        files
      end

      # Stored (uncompressed) zip.
      def zip(files)
        out = ''.b
        central = ''.b
        files.each do |name, data|
          data = data.to_s.dup.force_encoding('BINARY')
          nm = name.b
          crc = Zlib.crc32(data)
          off = out.bytesize
          out << [0x04034b50, 20, 0, 0, 0, 0x21, crc, data.bytesize, data.bytesize, nm.bytesize, 0].pack('VvvvvvVVVvv') << nm << data
          central << [0x02014b50, 20, 20, 0, 0, 0, 0x21, crc, data.bytesize, data.bytesize, nm.bytesize, 0, 0, 0, 0, 0, off]
                     .pack('VvvvvvvVVVvvvvvVV') << nm
        end
        out << central
        out << [0x06054b50, 0, 0, files.size, files.size, central.bytesize, out.bytesize - central.bytesize, 0].pack('VvvvvVVv')
        out
      end

      def build(sheets)
        zip(parts(sheets))
      end
    end
  end
end
