import faulthandler, sys, runpy
import shapely
from shapely.geometry.base import BaseGeometry as B
# con polígonos enormes GEOS a veces se atasca por precisión: se repite la operación en una rejilla de 1 mm
def seguro(n):
    f = getattr(shapely, n); o = getattr(B, n)
    def g(self, other, grid_size=None):
        try: return o(self, other, grid_size)
        except shapely.errors.GEOSException:
            try: return f(self, other, grid_size=.001)
            except shapely.errors.GEOSException: return f(self.buffer(0), other.buffer(0), grid_size=.005)
    setattr(B, n, g)
for n in ('intersection', 'difference', 'union'): seguro(n)
faulthandler.dump_traceback_later(20, repeat=True, file=open(sys.argv.pop(1),'w'))
sys.path.insert(0,'/tmp/claude-0/s/230363906054/scratchpad/tubo'); sys.argv=sys.argv[1:]
runpy.run_path(sys.argv[0], run_name='__main__')
