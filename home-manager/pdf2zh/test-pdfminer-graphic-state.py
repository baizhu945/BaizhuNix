"""Exercise pdf2zh's Form XObject and color handling without translation."""

from io import BytesIO

import pikepdf
from pdfminer.pdfdevice import PDFDevice
from pdfminer.pdfinterp import PDFResourceManager
from pdfminer.pdfpage import PDFPage
from pdf2zh.pdfinterp import PDFPageInterpreterEx


def test_form_color_state():
    pdf_bytes = BytesIO()
    with pikepdf.Pdf.new() as pdf:
        page = pdf.add_blank_page()
        form = pdf.make_stream(
            b"0.2 0.4 0.6 SCN 0.6 0.4 0.2 scn "
            b"/DeviceGray CS /DeviceGray cs 0.7 SCN 0.8 scn",
            Type=pikepdf.Name.XObject,
            Subtype=pikepdf.Name.Form,
            BBox=pikepdf.Array([0, 0, 20, 20]),
            Matrix=pikepdf.Array([1, 0, 0, 1, 10, 15]),
        )
        page.Resources = pikepdf.Dictionary(XObject=pikepdf.Dictionary(Fm=form))
        page.Contents = pdf.make_stream(
            b"q /DeviceRGB CS /DeviceRGB cs 0.1 0.2 0.3 SC 0.3 0.2 0.1 sc "
            b"/Fm Do 0.2 0.3 0.4 SC 0.4 0.3 0.2 sc Q 0.5 SC 0.6 sc"
        )
        pdf.save(pdf_bytes)

    pdf_bytes.seek(0)
    page = next(PDFPage.get_pages(pdf_bytes))
    rsrcmgr = PDFResourceManager()
    device = PDFDevice(rsrcmgr)
    obj_patch = {}
    interpreter = PDFPageInterpreterEx(rsrcmgr, device, obj_patch)
    ops = interpreter.render_contents(page.resources, page.contents)

    (form_ops,) = obj_patch.values()
    assert "0.200000 0.400000 0.600000 SCN" in form_ops, form_ops
    assert "0.600000 0.400000 0.200000 scn" in form_ops, form_ops
    assert "0.700000 SCN" in form_ops and "0.800000 scn" in form_ops, form_ops
    assert "0.200000 0.300000 0.400000 SC" in ops, ops
    assert "0.400000 0.300000 0.200000 sc" in ops, ops
    assert interpreter.graphicstate.scs.name == interpreter.graphicstate.ncs.name == "DeviceGray"
    assert interpreter.graphicstate.scolor == 0.5 and interpreter.graphicstate.ncolor == 0.6
    assert device.ctm == interpreter.ctm


if __name__ == "__main__":
    test_form_color_state()
