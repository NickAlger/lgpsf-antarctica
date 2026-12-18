"""Configuration banner on every saved figure.

The Makefile exports LGA_STAMP (e.g. "OLD CONFIGURATION ..." for CONFIG=isaac2015); a generator
calls stamp.install() once after importing matplotlib, and every Figure.savefig afterwards puts
the text in red across the top of the figure (once per figure).  LGA_STAMP unset or empty: no-op.
LGA_STAMP_EXTRA is appended on a second line (the spectral figure's estimator caveat).
"""
import os
from matplotlib.figure import Figure


def text():
    t = os.environ.get("LGA_STAMP", "").strip()
    x = os.environ.get("LGA_STAMP_EXTRA", "").strip()
    return "\n".join(s for s in (t, x) if s)


def install():
    t = text()
    if not t or getattr(Figure.savefig, "_lga_stamped", False):
        return
    orig = Figure.savefig

    def savefig(self, *args, **kw):
        if not getattr(self, "_lga_stamp", False):
            # grow the figure by the banner's height and keep every existing artist where it
            # was in inches, so the banner covers no title
            w, h = self.get_size_inches()
            dh = 0.2 * (t.count("\n") + 1) + 0.1
            s = h / (h + dh)
            self.set_size_inches(w, h + dh)
            for ax in self.axes:
                p = ax.get_position()
                ax.set_position([p.x0, p.y0 * s, p.width, p.height * s])
            for tx in self.texts:
                x, y = tx.get_position()
                tx.set_position((x, y * s))
            if self._suptitle is not None:
                x, y = self._suptitle.get_position()
                self._suptitle.set_position((x, y * s))
            self.text(0.5, 1 - 0.05 / (h + dh), t, color="red", fontsize=9, fontweight="bold",
                      ha="center", va="top", bbox=dict(facecolor="white", edgecolor="red", pad=2))
            self._lga_stamp = True
        return orig(self, *args, **kw)

    savefig._lga_stamped = True
    Figure.savefig = savefig
