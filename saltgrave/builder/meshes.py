from . import mesh_heads, mesh_body
from .mesh_core import unwrap
REG={"head_ylva":mesh_heads.ylva,"head_rower":mesh_heads.rower,"head_shieldman":mesh_heads.shieldman,"head_hallvard":mesh_heads.hallvard,**mesh_body.registry()}
def sections(i): return [unwrap(s) for s in REG[i]()]
