# usage: python export.py <repo> <weights> <out.onnx>
import sys, torch, hashlib
from common import *
repo, w, out = sys.argv[1:4]
A = load_port(repo)
m, r = build_model(A, w)
print("load_state_dict strict=True:", r)
print("n_bins", A.calculate_n_bins()); print("torch", torch.__version__, "params", sum(p.numel() for p in m.parameters()))
x = torch.randn(1, 300, A.calculate_n_bins(), 1)
torch.onnx.export(m, (x,), out, input_names=["features"], output_names=["activations"],
  dynamic_axes={"features": {0: "batch", 1: "frames"}, "activations": {0: "batch", 1: "frames"}},
  opset_version=17, dynamo=False)
print("sha256", hashlib.sha256(open(out, "rb").read()).hexdigest())
import onnx
mo = onnx.load(out); onnx.checker.check_model(mo)
print("inputs", [(i.name, [d.dim_param or d.dim_value for d in i.type.tensor_type.shape.dim]) for i in mo.graph.input])
print("outputs", [(i.name, [d.dim_param or d.dim_value for d in i.type.tensor_type.shape.dim]) for i in mo.graph.output])
print("ops", sorted({n.op_type for n in mo.graph.node}))
