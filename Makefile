VENV = .venv
PY = $(VENV)/bin/python
PIP = $(VENV)/bin/pip

.PHONY: install test bench figures figures-extra figures-appendix clean

$(VENV):
	python3 -m venv $(VENV)
	$(PIP) install --upgrade pip

# cmake/ninja come from PyPI wheels so no system install is needed;
# the PATH prefix makes pip's build use them.
install: $(VENV)
	$(PIP) install cmake ninja
	PATH="$(CURDIR)/$(VENV)/bin:$$PATH" $(PIP) install -e ".[experiments]"

# Regression test: RSE of every gated configuration must stay within
# 1.5x of its theoretical value (non-zero exit code on failure).
test:
	$(PY) benchmark/query_reducibility.py
	$(PY) benchmark/compare_memory_budget.py --budgets 1024 4096 --trials 100 --check
	$(PY) benchmark/periodicity_check.py --trials 200
	$(PY) benchmark/tie_correction_check.py --trials 300
	$(PY) benchmark/multiway_reconstruction_check.py --trials 400
	$(PY) benchmark/multiway_expression.py --trials 100 --check --tag=-gate
	$(PY) benchmark/multiway_scaling.py --p-min 4 --p-max 6 --rho 0.10 \
	  --trials 100 --cost-p-max 0 --check --tag=-gate

# Additional comparison across memory budgets.
bench:
	$(PY) benchmark/compare_memory_budget.py --trials 200

# Camera-ready Figures 1, 2 and 3. Override OUT to change the destination.
OUT ?= figures/out
figures:
	$(PY) figures/make_figures.py --only fisher,shifted --out "$(OUT)"
	$(PY) figures/make_appendix_figures.py --only shift_hist --out "$(OUT)"

figures-extra:
	$(PY) figures/make_figures.py --only memory,throughput --out "$(OUT)"
	$(PY) figures/make_appendix_figures.py --only scale_sweep,qsketch_hist,delta_check --out "$(OUT)"

# Keep the original target for users of the earlier experiment suite.
figures-appendix:
	$(PY) figures/make_appendix_figures.py --out "$(OUT)"

clean:
	rm -rf $(VENV) build dist *.egg-info
