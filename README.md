# LogExpSketch

Reference implementation and experiments for
[**LogExpSketch: Preserving the Algebra of Data Sketches under Quantization**](https://doi.org/10.1145/3862868.3871204)
by Mateusz Pełechaty and Jakub Lemiesz (KDD 2027). This fork of the
[original repository](https://github.com/Shozye/KDD2027-LogExpSketch)
follows the camera-ready paper.

LogExpSketch estimates the total weight of distinct elements in a stream.
It stores each register as an integer on a logarithmic grid and shifts
the grid as the stream grows. Sketches can be combined to estimate
unions, intersections, differences, weighted Jaccard similarity and
expressions involving several sets.

The [implementation](src/weighted_cardinality_estimation/) includes the
[C++ core](src/weighted_cardinality_estimation/log_exp_sketch.cpp),
[Python interface](src/weighted_cardinality_estimation/logexpsketch.py)
and baseline sketches. See [`benchmark/`](benchmark/) for experiments
and [`figures/`](figures/) for plotting scripts.

## Build and test

You need Python 3.12 or newer with development headers, a C++17 compiler
and Make. On macOS, install the Xcode command line tools. On Linux, the
following packages provide the build tools for the system Python.

```bash
sudo apt install python3-dev python3-venv g++ make  # Debian or Ubuntu
sudo dnf install python3-devel gcc-c++ make        # Fedora or RHEL
```

Run these commands from the repository root.

```bash
make install
make test
make figures
source .venv/bin/activate
```

`make install` creates `.venv`, builds the C++ extension and installs
the experiment dependencies. `make test` runs seven checks covering the
estimators, tie correction and multiway queries. Neither the tests nor
the three paper figures require external datasets. The Python commands
below assume the virtual environment is active.

To use just the library in an existing Python environment, run
`python -m pip install .`. To include plotting support, run
`python -m pip install ".[experiments]"`.

## Using the sketch

Use the same register count, seed, random number generator and grid for
sketches that will be compared or merged. Give each element the same
weight wherever it appears. Repeating an element with that weight
leaves the sketch unchanged.

```python
from weighted_cardinality_estimation import LogExpSketch

a = LogExpSketch(1024, seed=0, b=10, delta=1e-8)
b = LogExpSketch(1024, seed=0, b=10, delta=1e-8)
a.add("flow-17", 3.5)
b.add("flow-17", 3.5)
b.add("flow-99", 1.0)

print(a.estimate())            # Total weight of distinct elements in A
print(a.jaccard_corrected(b)) # Weighted Jaccard similarity, corrected for ties
a.merge(b)                     # Replace A with the union sketch
print(a.estimate())            # Estimated union weight
```

For the shifted grid in Section 6, use `delta=1e-8` as above. The
constructor sets `ln(k) = ln(m*(m-1)/delta) / (2**b - 1)` and enables
shifting by default. Some experiments use the equivalent range from
[`benchmark/les_grid.py`](benchmark/les_grid.py). The separate
`k_guideline` helper imposes a minimum ratio of 1.05. The low-level
`v_max_guideline` helper includes an extra safety margin by default.
Either can give a coarser grid than the one in Section 6.

## Reproducing the paper

### Figures

`make figures` writes one PDF and one PNG preview per figure to
`figures/out/`. To choose another directory, use
`make figures OUT="my plots"`. To generate a single figure, run the
corresponding command below.

| Figure | Content | Command |
|---|---|---|
| 1 | Fisher information loss | `python figures/make_figures.py --only fisher` |
| 2 | Register histograms before and after shifting | `python figures/make_appendix_figures.py --only shift_hist` |
| 3 | Accuracy with and without shifting from $10^{-48}$ to $10^{48}$ | `python figures/make_figures.py --only shifted` |

### Tables

Table 1 summarizes the sketch configurations. For Tables 3(b), 4 and 5,
[download the four datasets](#datasets) first. All other tables use
synthetic inputs. Each command writes its results to `results/`.
The [archived runs](paper_results/) stay in `paper_results/` so you can
compare them with your own runs.

| Table | Experiment | Command |
|---|---|---|
| 2 | Accuracy and update time | `python benchmark/budget_table.py --budget 4096 --n 1000000 --trials 1000 --lambda 1e6` |
| 2 | Median query time | `python benchmark/budget_latency.py --budget 4096 --n 1000000 --lambda 1e6` |
| 3(a) | Two sets with controlled overlap | `python benchmark/set_operation_scenarios.py` |
| 3(b) | Multiway queries on real streams | `python benchmark/real_multiway_formulas.py` |
| 4 | Two-set queries by register width | `python benchmark/real_set_operations.py --widths 6 8 10 12` |
| 4 | Multiway queries by register width | `python benchmark/real_multiway_formulas.py --widths 6 8 10 12` |
| 5 | Cardinality on real streams | `python benchmark/real_streams.py` |
| 6 | Turnover on three synthetic sets | `python benchmark/multiway_expression.py` |
| 7 | Intersection and membership in exactly one set | `python benchmark/multiway_scaling.py --cost-p-max 0` |

**Table 2.** Select FES (64 and 32 bits), QSketch (8 bits) and
LogExpSketch (6 and 10 bits). Use the accuracy results at $\Lambda=10^6$
and `upd_ns` from [`budget-table.json`](paper_results/budget-table.json).
The query times come from a separate run, recorded as `median_us` in
[`budget-latency.json`](paper_results/budget-latency.json). We measured
timings on one Apple M4 Pro core. The archived update times differ from
the printed values by up to 1 ns after rounding. Timings depend on the
machine and system load.

**Table 3.** Panel (a) uses the `balanced` and `rare difference` scenarios.
In panel (b), `turnover`, `transient` and `core` denote turnover across
three slices, membership in exactly one of six slices and membership in
all nine slices, respectively. To repeat the comparison with four times
as many registers in Section 6, run
`python benchmark/real_multiway_formulas.py --m 4096 --tag=-m4096`.

**Table 4.** For each width and query, divide the LogExpSketch RSE by
the FES [f64] RSE on each dataset. Take the largest of the four ratios
before rounding to two decimal places. Compute each RSE as the square
root of the mean squared relative error across trials.

- In [`set-operations-real-widths.json`](paper_results/set-operations-real-widths.json),
  use `inter`, `diff` and `jacc` under `LES(b=6,vmax)` (substitute the
  desired width) and `f64`. The intersection results are available in
  the JSON file even though the printed LaTeX rows omit that column.
- In [`multiway-real-formulas-widths.json`](paper_results/multiway-real-formulas-widths.json),
  use `errors` and `errors_f64` for each query and width, for example
  `turnover/b=6`.

**Table 7.** The script evaluates every set count from 2 to 8. The paper
shows the even counts. The output labels `every` and `unique` refer to
the intersection and membership in exactly one set. The command above
skips the separate query timing experiment. For the 10-bit comparison
after Table 7, run the following command.

```bash
python benchmark/multiway_scaling.py --b 10 --rho 0.02 --p-min 8 --p-max 8 --trials 500 --cost-p-max 0 --tag=-b10
```

### Memory budget

Tables 2 and 5 allocate 4096 bytes per stored sketch. The budget includes
the registers, scalar values such as the shared offset, and an 8-byte
master seed. The two permutations, random number generator state and
swap list are reusable workspace for updates. Sketches of the same size
can share this workspace, so it is excluded from the budget. See
Appendix B.1 and [`benchmark/budget_accounting.py`](benchmark/budget_accounting.py).

## Datasets

Download the original archives into `data/` and leave them compressed.

```bash
mkdir -p data
curl -fL https://www.csie.ntu.edu.tw/~cjlin/libsvmtools/datasets/binary/real-sim.bz2 \
  -o data/real-sim.bz2
curl -fL https://www.csie.ntu.edu.tw/~cjlin/libsvmtools/datasets/binary/rcv1_train.binary.bz2 \
  -o data/rcv1_train.binary.bz2
curl -fL https://www.csie.ntu.edu.tw/~cjlin/libsvmtools/datasets/binary/news20.binary.bz2 \
  -o data/news20.binary.bz2
curl -fL https://downloads.skewed.de/mirror/konect.cc/files/download.tsv.libimseti.tar.bz2 \
  -o data/libimseti.tar.bz2
```

The [LIBSVM datasets](https://www.csie.ntu.edu.tw/~cjlin/libsvmtools/datasets/binary.html)
use word identifiers weighted by their total TF–IDF mass in the corpus.
In [Libimseti](https://downloads.skewed.de/mirror/konect.cc/files/),
each rated profile is weighted by the sum of the ratings it received.

For two-set queries, the scripts split documents by class label and
Libimseti raters by even or odd ID. The difference column reports the
larger of the two weighted differences. For multiway queries, the scripts
partition documents in file order and raters in increasing ID order into
consecutive slices. Weights always refer to the full dataset.

The scripts cache derived data in `data/*.pkl`. Delete these caches if
you replace the input archives. Git ignores the datasets and caches.

## Additional experiments

`make figures-extra` generates the five additional plots from the earlier
experiment suite. `make bench` compares sketches across memory budgets.
The original `make figures-appendix` target remains available for the
histogram and scale experiments. Some script comments refer to the
earlier paper numbering. The tables above use the camera-ready numbering.

| Experiment | Command |
|---|---|
| Update order | `python benchmark/update_order.py` |
| Additional two-set scenarios on real streams | `python benchmark/real_set_operations.py` |
| Synthetic two-set queries across widths | `python benchmark/set_operations.py` |
| Synthetic three-set query across widths | `python benchmark/multiway_width.py` |
| Multiway scaling on real streams | `python benchmark/real_multiway_scaling.py` |
| Query time as the number of sets grows | `python benchmark/multiway_scaling.py --cost-only --cost-p-max 18 --tag=-timing` |
| Query latency and convergence across scales | `python benchmark/estimate_latency.py` |

## How to cite

Please cite the [paper](https://doi.org/10.1145/3862868.3871204) if you
use this implementation or its results. The same reference is available
in [`CITATION.cff`](CITATION.cff).

```bibtex
@inproceedings{logexpsketch2027,
  author    = {Pełechaty, Mateusz and Lemiesz, Jakub},
  title     = {{LogExpSketch}: Preserving the Algebra of Data Sketches under Quantization},
  booktitle = {Proceedings of the 33rd ACM SIGKDD Conference on Knowledge Discovery and Data Mining V.1 (KDD '27)},
  year      = {2027},
  publisher = {ACM},
  doi       = {10.1145/3862868.3871204}
}
```

## Authors and contact

- [Mateusz Pełechaty](mailto:mateusz.pelechaty@gmail.com)
- [Jakub Lemiesz](mailto:jakub.lemiesz@pwr.edu.pl)

Faculty of Information and Communication Technology, Wrocław University
of Science and Technology, Wrocław, Poland.

## License

The reference implementation is available under the [MIT License](LICENSE).
Third-party code in `lib/` retains its own terms. MurmurHash3 and xoshiro
are in the public domain. [compact_vector](lib/compact_vector/LICENSE)
uses the MIT License. pcg_random offers a choice of
[Apache 2.0](lib/pcg_random/LICENSE-APACHE.txt) or
[MIT](lib/pcg_random/LICENSE-MIT.txt).
