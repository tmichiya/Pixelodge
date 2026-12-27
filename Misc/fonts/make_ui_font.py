"""Creates assets/fonts/PixelodgeUIJP-Regular.woff2 out of Noto Sans JP.

The kana are made narrower, and the height of the lines is close to the one of Roboto, so that
the rows of the interface keep their size. All of the other characters keep their shape.

pip install fonttools brotli
python make_ui_font.py "NotoSansJP[wght].ttf" PixelodgeUIJP-Regular.woff2
The source is in https://github.com/google/fonts/tree/main/ofl/notosansjp
"""

import sys

from fontTools.pens.recordingPen import DecomposingRecordingPen
from fontTools.pens.transformPen import TransformPen
from fontTools.pens.ttGlyphPen import TTGlyphPen
from fontTools.subset import Options, Subsetter
from fontTools.ttLib import TTFont
from fontTools.varLib.instancer import instantiateVariableFont

KANA_WIDTH = 0.8
ASCENT = 940
DESCENT = 240
FAMILY = "Pixelodge UI JP"
KANA = [*range(0x3041, 0x3100), *range(0x31F0, 0x3200)]


def get_kana_glyphs(font):
    cmap = font.getBestCmap()
    glyphs = {cmap[char] for char in KANA if char in cmap}
    # Kana that are followed by a combining mark are replaced by a single glyph.
    for lookup in font["GSUB"].table.LookupList.Lookup:
        for subtable in lookup.SubTable:
            subtable = getattr(subtable, "ExtSubTable", subtable)
            for first, ligatures in getattr(subtable, "ligatures", {}).items():
                if first in glyphs:
                    glyphs.update(ligature.LigGlyph for ligature in ligatures)
    return glyphs


def make_narrower(font, glyphs):
    glyph_set = font.getGlyphSet()
    outlines = {}
    for name in glyphs:
        pen = DecomposingRecordingPen(glyph_set)
        glyph_set[name].draw(pen)
        outlines[name] = pen
    for name, outline in outlines.items():
        pen = TTGlyphPen(None)
        outline.replay(TransformPen(pen, (KANA_WIDTH, 0, 0, 1, 0, 0)))
        glyph = pen.glyph()
        font["glyf"][name] = glyph
        glyph.recalcBounds(font["glyf"])
        width = round(font["hmtx"][name][0] * KANA_WIDTH)
        font["hmtx"][name] = (width, getattr(glyph, "xMin", 0))


def move_anchors(font, glyphs):
    """Combining marks have to stay at the same place of the kana."""

    def move(names, anchors):
        for name, anchor in zip(names, anchors):
            if name in glyphs and anchor:
                anchor.XCoordinate = round(anchor.XCoordinate * KANA_WIDTH)

    for lookup in font["GPOS"].table.LookupList.Lookup:
        for table in lookup.SubTable:
            table = getattr(table, "ExtSubTable", table)
            if table.LookupType != 4:
                continue
            move(table.MarkCoverage.glyphs, [m.MarkAnchor for m in table.MarkArray.MarkRecord])
            for i in range(table.ClassCount):
                records = table.BaseArray.BaseRecord
                move(table.BaseCoverage.glyphs, [record.BaseAnchor[i] for record in records])


def scale_kerning(font, glyphs):
    for lookup in font["GPOS"].table.LookupList.Lookup:
        for table in lookup.SubTable:
            table = getattr(table, "ExtSubTable", table)
            if table.LookupType != 2 or table.Format != 1:
                continue
            for name, pairs in zip(table.Coverage.glyphs, table.PairSet):
                for pair in pairs.PairValueRecord:
                    if name in glyphs and pair.Value1 and hasattr(pair.Value1, "XAdvance"):
                        pair.Value1.XAdvance = round(pair.Value1.XAdvance * KANA_WIDTH)


def rename(font):
    names = font["name"]
    version = str(names.getName(5, 3, 1, 0x409))
    keep = {0, 8, 9, 10, 11, 13, 14}
    names.names = [n for n in names.names if n.nameID in keep and n.langID == 0x409]
    postscript_name = FAMILY.replace(" ", "") + "-Regular"
    values = {
        1: FAMILY,
        2: "Regular",
        3: f"1.0;{postscript_name}",
        4: FAMILY,
        5: f"Version 1.0; narrower kana, based on Noto Sans JP {version}",
        6: postscript_name,
    }
    for name_id, value in values.items():
        names.setName(value, name_id, 3, 1, 0x409)


def main(source, target):
    font = instantiateVariableFont(TTFont(source), {"wght": 400}, overlap=1)
    # Only what is needed for horizontal text.
    options = Options(layout_features=["ccmp", "liga", "locl", "kern", "mark"])
    options.drop_tables += ["vhea", "vmtx", "BASE", "STAT"]
    options.name_IDs = ["*"]
    options.notdef_outline = True
    subsetter = Subsetter(options)
    subsetter.populate(unicodes=font.getBestCmap().keys())
    subsetter.subset(font)
    glyphs = get_kana_glyphs(font)
    make_narrower(font, glyphs)
    move_anchors(font, glyphs)
    scale_kerning(font, glyphs)
    rename(font)
    font["hhea"].ascent = font["OS/2"].sTypoAscender = font["OS/2"].usWinAscent = ASCENT
    font["hhea"].descent = font["OS/2"].sTypoDescender = -DESCENT
    font["OS/2"].usWinDescent = DESCENT
    font["hhea"].lineGap = font["OS/2"].sTypoLineGap = 0
    font["OS/2"].usWeightClass = 400
    font.flavor = "woff2"
    font.save(target)


main(*sys.argv[1:])
