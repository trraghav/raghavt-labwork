# Copyright 2026 Raghavendra Rao, https://raghavt.blog
# SPDX-License-Identifier: Apache-2.0
# Demo script, not for production. Use at your own risk.
#
# Makes the three PDFs again: uv run --with reportlab python make-pdfs.py
import re
from pathlib import Path
from reportlab.lib.pagesizes import A4
from reportlab.lib.styles import ParagraphStyle
from reportlab.lib.colors import HexColor
from reportlab.platypus import SimpleDocTemplate, Paragraph, Spacer, HRFlowable

OUT = Path(__file__).parent / "pdf"
title = ParagraphStyle("t", fontName="Helvetica-Bold", fontSize=19, leading=24)
sub = ParagraphStyle("s", fontName="Helvetica", fontSize=10, leading=14, textColor=HexColor("#666666"))
head = ParagraphStyle("h", fontName="Helvetica-Bold", fontSize=13, leading=17, spaceBefore=13, spaceAfter=3, textColor=HexColor("#B4500A"))
body = ParagraphStyle("b", fontName="Helvetica", fontSize=10, leading=16)

SAME = [
    ("Red light", ["The red light means: time to clean the machine."]),
    ("Error codes", ["Error E1: the machine is too hot. Let it cool down.",
                     "Error E4: the water tank is empty. Fill it up.",
                     "Error E7: the bean container is empty. Add beans.",
                     "Error E9: the drip tray is full. Empty it."]),
    ("Leaks", ["If the machine leaks, empty the water tank and switch the machine off.",
               "Then contact the shop."]),
]
OLD = [("Cleaning", ["Once a month, rinse the machine with a mix of water and vinegar."])] + SAME
# one line, so that the tablet steps and the warning stay in one chunk
NEW = [("Cleaning", ["Clean with a cleaning tablet: put it in the tank, run it empty, rinse. Never use vinegar, it damages the seals."])] + SAME
TIPS = [("Descaling", ["To remove limescale, fill the tank with lemon juice and water.",
                       "Wait 40 minutes, then run the machine."])]

def make(name, heading, line, sections):
    flow = [Paragraph(heading, title), Paragraph(line, sub), Spacer(1, 6), HRFlowable(width="100%", color=HexColor("#CCCCCC"))]
    for h, lines in sections:
        flow.append(Paragraph(h, head))
        flow += [Paragraph(l, body) for l in lines]
    SimpleDocTemplate(str(OUT / name), pagesize=A4, leftMargin=56, rightMargin=30, topMargin=56, bottomMargin=36,
                      title=heading, author="Coffee machine shop (invented)", invariant=1).build(flow)
    # leave out the optional file ID: it looks like a token to secret scanners
    pdf = (OUT / name).read_bytes()
    (OUT / name).write_bytes(re.sub(rb"/ID \s*\[<\w+><\w+>\]\s*(% ReportLab[^\n]*\n)?", b"", pdf))

make("mini-manual-old.pdf", "Mini coffee machine manual", "Version 1", OLD)
make("mini-manual-new.pdf", "Mini coffee machine manual", "Version 2", NEW)
make("descaling-tips.pdf", "Descaling tips", "Mini coffee machine", TIPS)
