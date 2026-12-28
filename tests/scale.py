#!/usr/bin/env python3
"""Scale tests for the brain-mesh tooling: a synthetic vault of any size, and the time and memory each command takes.

    python3 tests/scale.py make <folder> --sources N [--cards-per-source C] [--concepts K] [--seed S] [--equations E] [--crops F]
    python3 tests/scale.py measure <folder> [--commands "health,check,discover,routes --readiness,build"] [--mesh <mesh.py>] [--limit-gb G]
    python3 tests/scale.py budget <folder> [--mesh <mesh.py>] [--limit-gb G]

Why it exists: a vault of a few hundred papers holds tens of thousands of cards, and a miner that compares every pair of
them can take minutes and gigabytes where the demo vault takes a second. The synthetic vault is built so that its
statistics resemble a real one (long-tailed concept frequencies, a paper's cards sharing its topic, the usual mix of
evidence types, values and conditions on observations), not the same card copied many times, which would make
pair-counting miners look far worse than they are. Standard library only.
"""
import argparse, math, os, random, re, resource, shutil, subprocess, sys, time

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
MESH = os.path.join(ROOT, "tools", "mesh.py")

# Budgets for the 400-source vault `tests/scale.sh` makes (about 43,000 evidence cards), in seconds and GB of peak
# memory. Where they come from: the 2.0.1 work measured, on a two-core machine shared with other jobs, health 49 s and
# 0.60 GB, check 86 s and 0.68 GB, discover 152 s and 1.05 GB, routes --readiness 58 s and 1.24 GB (before 2.0.1
# discover and routes --readiness ran out of memory at the 3 GB limit). Each budget is about three times that time and
# twice that memory, so a slower runner passes and a return to holding every pair of cards fails.
BUDGETS = {
    "health": (150, 1.2),
    "check": (260, 1.4),
    "discover": (450, 2.1),
    "routes --readiness": (180, 2.5),
    # 2.2.0: the working vault (a quarter of this size) must answer each in under 30 seconds; at four times its size,
    # 120 seconds. gaps --ranked runs the routes, the grid and beyond's pointers in one list.
    "gaps": (120, 1.5),
    "gaps --ranked": (120, 2.5),
    # 2.3.0, Part N: reading commands over the lines recorded at reading time
    "tests": (60, 1.5),
    "pool binding-capacity": (60, 1.5),
    "spaces map": (60, 1.5),
    "spaces geometry": (60, 1.5),
    "spaces measured": (60, 1.5),   # 2.3.1
    "spaces measured --unmeasured": (60, 1.5),
}
LIMIT_GB = 3.0  # every child runs under this address-space limit, so a runaway command fails instead of taking the machine

# The demo vault's subject, an imprinted polymer film, gives the vocabulary; modifier words (MODIFIERS) make K distinct concepts.
VOCAB = {
    "variable": ["binding-capacity", "film-thickness", "swelling-ratio", "equilibration-time", "temperature", "analyte-concentration",
                 "cure-time", "spin-speed", "water-uptake", "selectivity-factor", "rebinding-rate", "cavity-density", "porosity", "ph"],
    "entity": ["imprinted-polymer-film", "analyte", "monomer", "cross-linker", "template", "substrate", "porogen", "initiator", "film-batch"],
    "technique": ["batch-rebinding-assay", "quartz-crystal-microbalance", "ellipsometry", "uv-detection", "spin-coating", "infrared-spectroscopy", "microscopy"],
    "concept": ["swelling", "cavity-distortion", "template-leaching", "non-specific-binding", "network-relaxation", "solvent-uptake", "imprinting-effect"],
}
UNITS = {"binding-capacity": "1", "film-thickness": "nm", "swelling-ratio": "1", "equilibration-time": "min", "temperature": "degC", "analyte-concentration": "mM",
         "cure-time": "h", "spin-speed": "rpm", "water-uptake": "percent", "selectivity-factor": "1", "rebinding-rate": "1/min", "cavity-density": "1", "porosity": "percent", "ph": "1"}
CATEGORICAL = ["solvent", "film-composition", "detection-mode"]  # categorical variables whose values are entity concepts (solvent = water)
SOLVENTS = ["water", "acetonitrile", "methanol", "ethanol", "toluene", "chloroform", "acetone", "buffer"]
TYPES = [("observation", 27), ("cited", 19), ("claim", 17), ("method", 17), ("oddity", 6), ("limitation", 6), ("model", 2), ("definition", 2), ("assumption", 2), ("question", 2)]
STATUS = {"observation": "measured", "cited": "cited", "claim": "inferred", "method": "reported", "oddity": "reported", "limitation": "reported",
          "model": "derived", "definition": "reported", "assumption": "asserted", "question": "reported"}
MODIFIERS = ["surface", "bulk", "early", "residual", "apparent", "intrinsic", "local", "peak", "mean", "initial", "final", "lateral", "dry", "wet",
             "outer", "inner", "thermal", "optical", "acoustic", "kinetic", "static", "dynamic", "primary", "secondary", "nominal", "effective",
             "upper", "lower", "fast", "slow", "aged", "fresh", "annealed", "porous", "dense", "thin", "graded", "layered", "doped", "native"]  # distinct words, so no two names look alike
SURNAMES = ["Smith", "Jones", "Garcia", "Chen", "Lee", "Patel", "Novak", "Okafor", "Silva", "Kowalski", "Haddad", "Larsen", "Moreau", "Tanaka", "Rossi", "Weber"]
WORDS = ("the film was held at each condition and the response recorded after equilibration with three replicate films per condition "
         "binding was measured by rebinding and compared across solvents and temperatures while thickness was followed by ellipsometry "
         "an unexpected rise was seen in one batch and the authors offer no explanation for it beyond a possible change in cavity shape").split()


def zipf_weights(n, s=1.05):
    """Weights falling as a power of rank: a few concepts are everywhere, most appear in a handful of cards."""
    return [1.0 / (r + 1) ** s for r in range(n)]


class Vocabulary:
    def __init__(self, k, rng):
        """K concepts with kinds in roughly a real vault's proportions, each with a rank that sets how often cards name it."""
        self.rng, self.cards = rng, []
        kinds = ["variable"] * 35 + ["entity"] * 30 + ["technique"] * 15 + ["concept"] * 20
        made, mods = {"temperature"} | set(CATEGORICAL) | set(SOLVENTS), [None] + MODIFIERS
        for i in range(k):
            kind = kinds[(i * 37) % len(kinds)]
            base = VOCAB[kind][i % len(VOCAB[kind])]
            mod = mods[(i // len(VOCAB[kind])) % len(mods)]
            slug = base if mod is None else f"{mod}-{base}"
            if slug in made: slug = f"{slug}-{i}"
            made.add(slug)
            self.cards.append({"slug": slug, "kind": kind, "base": base, "unit": UNITS.get(base, "1") if kind == "variable" else None})
        self.cards.insert(1, {"slug": "temperature", "kind": "variable", "base": "temperature", "unit": "degC"})
        for j, cv in enumerate(CATEGORICAL):  # the categorical conditions, near the top of the ranks, and their values
            self.cards.insert(2 + 3 * j, {"slug": cv, "kind": "variable", "base": cv, "unit": "categorical"})
        for sv in SOLVENTS:
            self.cards.append({"slug": sv, "kind": "entity", "base": sv, "unit": None, "value_of": True})
        self.rank = [c for c in self.cards if not c.get("value_of") and c["slug"] not in CATEGORICAL and c["slug"] != "temperature"]
        self.w = zipf_weights(len(self.rank))
        self.vars = [c for c in self.rank if c["kind"] == "variable"]
        self.vw = zipf_weights(len(self.vars), 0.9)
        self.techs = [c for c in self.rank if c["kind"] == "technique"]

    def draw(self, k, pool=None, w=None):
        pool = pool or self.rank
        w = w or (self.w if pool is self.rank else zipf_weights(len(pool)))
        out = []
        while len(out) < k:
            c = self.rng.choices(pool, w)[0]
            if c not in out: out.append(c)
        return out


def L(slug): return f"[[{slug}]]"


def write(path, text):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w", encoding="utf-8", newline="\n") as f: f.write(text)


DEFWORDS = ("adsorption affinity anneal aperture bead bilayer boundary brittle capillary cascade chain cluster coating cohesion contour "
            "crystal curvature defect density diffusion domain droplet elastic electrode emission enthalpy entropy fibre flux fringe "
            "gradient grain hardness humidity hysteresis interface ion lattice ligand lobe matrix membrane mesh micelle modulus "
            "nucleus oxide packing particle phase pinhole plateau polarity pore pressure profile quench radius ratio relaxation "
            "residue resin ridge roughness scaffold scattering segment shear shell sieve slope solute strain stress sublayer "
            "tension texture threshold torsion tracer transition valence viscosity void wavelength wetting yield").split()


def concept_card(c, rng):
    title = c["slug"].replace("-", " ").capitalize()
    codes = [f"- id:: {c['slug']}", f"- kind:: {c['kind']}"] + ([f"- unit:: {c['unit']}"] if c["unit"] else [])
    if c.get("value_of"): codes.append("- broader:: [[solvent]]")
    return (f"---\ntype: concept\naliases: [\"{title}\"]\nupdated: 2026-11-20\n---\n# {title}\n\n**Definition.** A synthetic {c['kind']} made by the scale tests, "
            f"about {' '.join(rng.sample(DEFWORDS, 8))}.\n\n## Where it appears\n<!--AUTO:START-->\n<!--AUTO:END-->\n\n## Codes\n" + "\n".join(codes) + "\n")


def make(folder, n_src, per, k, seed):
    rng = random.Random(seed)
    if os.path.exists(folder): sys.exit(f"scale: {folder} exists; give a new folder.")
    subprocess.run([sys.executable, MESH, "init", folder, "Scale test", "Synthetic vault for the scale tests (imprinted polymer films)"], check=True, stdout=subprocess.DEVNULL,
                   env=dict(os.environ, BRAIN_MESH_NO_VERSION_CHECK="1"))
    V = Vocabulary(k, rng)
    for c in V.cards: write(os.path.join(folder, "concepts", c["slug"] + ".md"), concept_card(c, rng))
    nref = max(20, n_src * 12)
    refs = [{"id": f"R{i + 1:04d}", "au": rng.choice(SURNAMES), "year": rng.randint(1985, 2024), "cited": []} for i in range(nref)]
    rw = zipf_weights(nref, 0.8)
    levels = {}  # (variable, condition set) -> a base value, so that cards of different sources report comparable numbers
    obs_all, ev_all = [], []
    for s in range(1, n_src + 1):
        P = f"P{s:03d}"
        au = rng.sample(SURNAMES, 2); year = rng.randint(1995, 2026)
        topic = V.draw(25)  # what this paper is about: most of its cards name these
        tvars = [c for c in topic if c["kind"] == "variable"] or V.draw(2, V.vars, V.vw)
        tvars += V.draw(2, V.vars, V.vw)
        n = max(4, int(rng.gauss(per, per * 0.3)))
        npara = max(4, n // 12)
        paras = [" ".join(rng.choice(WORDS) for _ in range(40)) for _ in range(npara)]
        my_refs = sorted({id(r): r for r in rng.choices(refs, rw, k=min(30, 8 + n // 8))}.values(), key=lambda r: r["id"])
        for j, r in enumerate(my_refs, 1): r["cited"].append((P, j, f"b{rng.randint(1, npara):04d}"))
        slug = f"{P}-{au[0].lower()}-{year}-synthetic-film-study-{s}"
        sdir = os.path.join(folder, "sources", slug)
        text = [f"# {P} anchored text (synthetic)", "", "Generated by tests/scale.py.", "", "## Page 1", ""] + [f"{p} ^b{i + 1:04d}\n" for i, p in enumerate(paras)]
        write(os.path.join(sdir, f"{P}_text.md"), "\n".join(text))
        types = rng.choices([t for t, _w in TYPES], [w for _t, w in TYPES], k=n)
        types[0] = "method"
        if "claim" not in types: types[-1] = "claim"
        cards, methods, obs, used = [], [], [], set()
        solv = rng.sample(SOLVENTS, 2)
        for i, ty in enumerate(types, 1):
            cid = f"{P}-{i:03d}"
            pi = rng.randrange(npara); para = paras[pi].split(); st = rng.randrange(0, len(para) - 8)
            loc = " ".join(para[st:st + 7])
            ncon = max(2, min(9, int(rng.gauss(4.5, 1.5))))
            cons = [c for c in rng.sample(topic, min(len(topic), ncon)) if rng.random() < 0.7] + V.draw(1 + (rng.random() < 0.4))
            cons = list({c["slug"]: c for c in cons}.values())
            codes, prose_extra = [f"- id:: {cid}"], ""
            if ty == "observation":
                conds = []
                if rng.random() < 0.95:
                    conds.append(("temperature", f"{rng.choice([25, 35, 45])} degC") if rng.random() < 0.5 else ("solvent", L(rng.choice(solv))))
                    if rng.random() < 0.6: conds.append(("solvent", L(rng.choice(solv))) if conds[0][0] != "solvent" else ("temperature", f"{rng.choice([25, 45])} degC"))
                    if rng.random() < 0.3:
                        cv = rng.choice(tvars)
                        if cv["unit"] != "categorical" and cv["slug"] not in ("temperature",): conds.append((cv["slug"], f"{rng.choice([1, 2, 5])} {cv['unit']}"))
                conds = list(dict(conds).items())
                for v_, x_ in conds: codes.append(f"- when:: [[{v_}]] = {x_}")
                if rng.random() < 0.75:
                    y = rng.choice(tvars)
                    if y["unit"] == "categorical": y = V.draw(1, V.vars, V.vw)[0]
                    if y["unit"] == "categorical": y = next(c for c in V.vars if c["unit"] != "categorical")
                    key = (y["slug"], tuple(sorted(conds)))
                    base = levels.setdefault(key, round(rng.uniform(1, 50), 1))
                    val = round(base * rng.uniform(0.85, 1.15), 2); u = round(abs(val) * rng.uniform(0.03, 0.12), 2)
                    while (key, val) in used: val = round(val + 0.01, 2)  # one source never states the same value twice: check would call it a duplicate
                    used.add((key, val))
                    codes.insert(1, f"- value:: [[{y['slug']}]] = {val:g} ± {u:g} {y['unit'] if y['unit'] != '1' else ''}".rstrip() + f" (sd, n = {rng.choice([3, 4, 5])})")
                    prose_extra = f" The [[{y['slug']}]] was {val:g} ± {u:g}."
                    cons = [c for c in cons if c["slug"] != y["slug"]]
                    obs.append(cid)
                if methods: codes.append(f"- obtained_by:: [[{rng.choice(methods)}]]")
                else: codes.append("- missing:: method — the synthetic paper names none")
                for v_, _x in conds: cons = [c for c in cons if c["slug"] != v_]
            elif ty == "method":
                tech = V.draw(1, V.techs)[0]
                if tech not in cons: cons.append(tech)
                methods.append(cid)
            elif ty in ("claim", "model"):
                if obs: codes.append("- based_on:: " + ", ".join(L(x) for x in rng.sample(obs, min(len(obs), 2))))
                else: codes.append("- missing:: basis — the synthetic paper gives none before this card")
                if ty == "model": codes.append("- equation:: q = a T + b (eq. 1)")
            elif ty == "cited":
                r = rng.choice(my_refs)
                codes.append(f"- ref:: {r['au']} {r['year']}")
                codes.append(f"- cites:: [[{r['id']}]] — the background statement")
            elif ty == "oddity" and rng.random() < 0.5:
                codes.append(f"- when:: [[temperature]] = {rng.choice([25, 35, 45])} degC")
            cons = [c for c in cons if c["slug"] not in CATEGORICAL and c["slug"] != "temperature"]
            if cons: codes.append("- concepts:: " + ", ".join(L(c["slug"]) for c in cons))
            codes += [f"- anchor:: [[{P}_text#^b{pi + 1:04d}]]", f"- loc:: \"{loc}\""]
            names = [c["slug"] for c in cons][:4]
            title = f"{ty.capitalize()} {i} of {P} on " + ", ".join(x.replace("-", " ") for x in names[:3]) if names else f"{ty.capitalize()} {i} of {P}"
            prose = f"A synthetic {ty} about " + ", ".join(L(x) for x in [c["slug"] for c in cons]) + "." + prose_extra if cons else f"A synthetic {ty}." + prose_extra
            for line in codes:
                if line.startswith("- when::"):
                    v_ = re.search(r"\[\[([^\]]+)\]\]", line).group(1)
                    if f"[[{v_}]]" not in prose: prose += f" Held at a set [[{v_}]]."
                    mo = re.search(r"= \[\[([^\]]+)\]\]", line)
                    if mo and f"[[{mo.group(1)}]]" not in prose: prose += f" In [[{mo.group(1)}]]."
            # 2.3.0, Part N: the lines recorded at reading time and the optional ones, by the card's number alone, so the draws above and below are unchanged
            if any(l_.startswith("- value::") for l_ in codes) and i % 4: codes.insert(1, f"- n:: {3 + i % 4} films")
            if ty == "method" and i % 2: codes.insert(1, f"- panel:: {1 + i % 5} analytes — chosen by size")
            if ty == "model": codes[1:1] = ["- parameter:: slope — fitted", f"- parameter:: time to equilibrium — assumed = {30 + i % 60} min", f"- test_kind:: {('same data', 'cross-validated', 'independent data')[i % 3]} — synthetic"]
            if ty == "assumption": codes.insert(1, "- tested:: not in this paper")
            if ty == "observation": codes[1:1] = [f"- measured_in:: {('material', 'response')[i % 2]} — a synthetic quantity"] + (["- space_map:: medium -> response — correlates; r = 0.5; over 12 films; a synthetic relation"] if i % 3 == 0 else []) + (["- space_geometry:: response — dimension = 2; estimator rank; over 12 films"] if i % 17 == 0 else [])
            card = (f"---\ntype: {ty}\nstatus: {STATUS[ty]}\nupdated: 2026-11-20\n---\n# {title}\n\n{prose}\n\n"
                    f"**Source:** {au[0]} & {au[1]} {year}, p. 1 · [[{P}.pdf#page=1|open page]]\n\n## Codes\n" + "\n".join(codes) + "\n")
            fn = f"{cid}-synthetic-{ty}.md"
            write(os.path.join(sdir, fn), card); cards.append((cid, ty))
        ev_all += cards; obs_all += [(P, x) for x in obs]
        claim = next(c for c, t in cards if t == "claim")
        write(os.path.join(sdir, f"{P}-claims.md"), f"---\ntype: claims\nstatus: drafted\nupdated: 2026-11-20\n---\n# {P} claims: a synthetic main claim\n\n**Main claim.** A synthetic claim ([[{claim}]]).\n\n"
              f"<!--AUTO:START-->\n<!--AUTO:END-->\n\n## Codes\n- id:: {P}-claims\n- main_claim:: A synthetic claim — [[{claim}]] states it; no finding yet\n")
        cov = "\n".join(f"- coverage:: {u} | full | synthetic" for u in ("Abstract", "Methods", "Results", "Discussion")) + "\n- coverage:: Supplementary material | none | none published"
        design = rng.choice(["experiment", "experiment", "experiment", "observational", "computational-model", "review"])
        write(os.path.join(sdir, slug + ".md"),
              f"---\ntype: source\nstatus: integrated\nupdated: 2026-11-20\n---\n# {au[0]} & {au[1]} ({year}) Synthetic film study {s}\n\n**Citation.** {au[0]}, {au[1]}. *Synthetic Journal* {s} ({year}). · [[{P}_text|anchored text]]\n\n"
              f"**What they did.** Synthetic.\n\n**What they found.** Synthetic.\n\n**Weaknesses.** Synthetic.\n\n**Extraction.** Every section extracted.\n\n## Cards from this source\n<!--AUTO:START-->\n<!--AUTO:END-->\n\n## Codes\n"
              f"- id:: {P}\n- kind:: paper\n- authors:: {au[0]} A; {au[1]} B\n- year:: {year}\n- venue:: Synthetic Journal {s}\n- doi:: 10.0000/synthetic.{seed}.{s}\n"
              f"- question:: How does the imprinted film respond to its conditions in study {s}?\n- design:: {design} — synthetic films measured under set conditions\n"
              f"- sample:: imprinted polymer films, {rng.choice([3, 4, 6, 12])} per condition\n- framework:: molecular imprinting\n{cov}\n- pass:: 2026-11-20 | full | {len(cards)} cards | verified {len(cards)} of {len(cards)}\n")
    for r in refs:
        if not r["cited"]: continue
        cb = "\n".join(f"- cited_by:: [[{p}]] ref {j} — {b}" for p, j, b in r["cited"])
        write(os.path.join(folder, "references", f"{r['id']}-{r['au'].lower()}-{r['year']}-synthetic-work.md"),
              f"---\ntype: reference\nstatus: not-held\nupdated: 2026-11-20\n---\n# {r['au']} ({r['year']}) A synthetic cited work {r['id']}\n\n## Codes\n- id:: {r['id']}\n- authors:: {r['au']}, A.\n- year:: {r['year']}\n"
              f"- title:: A synthetic cited work {r['id']}\n- kind:: article\n{cb}\n")
    # synthesis: a few findings, tensions and gaps, as a vault that is being worked has
    for i in range(1, max(2, n_src // 5) + 1):
        sup = rng.sample(obs_all, min(len(obs_all), 4))
        write(os.path.join(folder, "findings", f"K{i:03d}-synthetic-finding.md"),
              f"---\ntype: finding\nstatus: tentative\nupdated: 2026-11-20\n---\n# Synthetic finding {i} at 25 degC\n\n**In brief.** A synthetic finding made by the scale tests from four observations of different synthetic films; it says nothing about real films.\n\n## Codes\n- id:: K{i:03d}\n"
              f"- support:: {', '.join(L(x) for _p, x in sup)}\n- against::\n- when:: [[temperature]] = 25 degC\n- concepts:: {', '.join(L(c['slug']) for c in V.draw(3))}\n")
    for i in range(1, max(1, n_src // 10) + 1):
        a, b = rng.sample(ev_all, 2)
        write(os.path.join(folder, "tensions", f"X{i:03d}-synthetic-tension.md"),
              f"---\ntype: tension\nstatus: open\nupdated: 2026-11-20\n---\n# Synthetic tension {i}\n\n**The disagreement.** A synthetic tension made by the scale tests between two cards of different synthetic sources; it says nothing about real films.\n\n## Codes\n- id:: X{i:03d}\n"
              f"- sides:: [[{a[0]}]], [[{b[0]}]]\n- concepts:: {', '.join(L(c['slug']) for c in V.draw(3))}\n")
        write(os.path.join(folder, "gaps", f"G{i:03d}-synthetic-gap.md"),
              f"---\ntype: gap\nstatus: open\nupdated: 2026-11-20\n---\n# Synthetic gap {i}\n\n**Unknown.** A synthetic gap made by the scale tests from one card of a synthetic source; it says nothing about real films.\n\n## Codes\n- id:: G{i:03d}\n- kind:: unmeasured\n"
              f"- from:: [[{a[0]}]]\n- concepts:: {', '.join(L(c['slug']) for c in V.draw(3))}\n")
    print(f"Made {folder}: {n_src} sources, {len(ev_all)} evidence cards, {len(V.cards)} concepts, {sum(1 for r in refs if r['cited'])} cited works. Build it with `python3 tools/mesh.py build` inside it.")


def run_one(folder, cmd, limit_gb, timeout=3600):
    """Run one mesh.py command in a child under an address-space limit; returns (status, seconds, peak GB, output).
    The peak comes from getrusage of the children of a small wrapper process, so each command is measured alone."""
    wrapper = ("import resource, subprocess, sys, time\n"
               f"lim = int({limit_gb} * 1024 ** 3)\n"
               "pre = lambda: resource.setrlimit(resource.RLIMIT_AS, (lim, lim))\n"
               "t = time.time(); p = subprocess.run([sys.executable, 'tools/mesh.py'] + sys.argv[1:], stdout=subprocess.PIPE, stderr=subprocess.STDOUT, preexec_fn=pre)\n"
               "dt = time.time() - t; r = resource.getrusage(resource.RUSAGE_CHILDREN)\n"
               "sys.stdout.buffer.write(p.stdout); print(f'\\n@@SCALE {p.returncode} {dt:.2f} {r.ru_maxrss}')\n")
    env = dict(os.environ, BRAIN_MESH_NO_VERSION_CHECK="1", PYTHONUTF8="1")
    p = subprocess.run([sys.executable, "-c", wrapper] + cmd.split(), cwd=folder, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, env=env, timeout=timeout)
    out = p.stdout.decode("utf-8", "replace")
    mo = re.search(r"@@SCALE (-?\d+) ([\d.]+) (\d+)\s*$", out)
    if not mo: return p.returncode, 0.0, 0.0, out
    kb = int(mo.group(3)); gb = kb / 1024 ** 2 if sys.platform != "darwin" else kb / 1024 ** 3
    return int(mo.group(1)), float(mo.group(2)), gb, out[:mo.start()]


def crashed(st, out):
    """Why a command did not finish, or None. check exits 1 when it finds errors, which is a finished run."""
    if "MemoryError" in out: return f"ran out of memory under the {LIMIT_GB:g} GB limit"
    if "Traceback (most recent call last)" in out: return "stopped with an error: " + out.strip().splitlines()[-1][:120]
    if st not in (0, 1): return "killed (no exit status of its own), probably by the memory limit" if not out.strip() else f"exit status {st}"
    return None


def install(folder, mesh):
    if mesh and os.path.abspath(mesh) != os.path.abspath(os.path.join(folder, "tools", "mesh.py")): shutil.copy(mesh, os.path.join(folder, "tools", "mesh.py"))


def measure(folder, commands, mesh, limit_gb, quiet=False):
    install(folder, mesh)
    rows = []
    for cmd in commands:
        st, dt, gb, out = run_one(folder, cmd, limit_gb)
        miners = re.findall(r"^## ([a-z]+): .*\((\d+)\)\s*$", out, re.M) if cmd.split()[0] == "discover" else []
        rows.append((cmd, st, dt, gb, miners, out))
    if not quiet:
        print(f"{'command':<22} {'exit':>4} {'seconds':>8} {'peak GB':>8}")
        for cmd, st, dt, gb, miners, out in rows:
            print(f"{cmd:<22} {st:>4} {dt:>8.1f} {gb:>8.2f}")
            if crashed(st, out): print("    " + crashed(st, out))
            if miners: print("    signals: " + ", ".join(f"{m} {n}" for m, n in miners) + f"; total {sum(int(n) for _m, n in miners)}")
    return rows


def add_media(folder, equations, crops, seed):
    """Give a synthetic vault equations and figure crops (2.3.15): an equation line on `equations` cards, the model
    cards first, with some LaTeX shared by several cards and a symbol line on a few; and `crops` crop files, each
    anchored by one to three observation cards of its source. They are what the Equations and Figures sections of
    the concept cards are built from, so a build can be timed with them: about 270 equations and 1,200 crops on 600
    concepts is the size of the vault this was written for."""
    rnd = random.Random(seed + 7)
    cards = sorted(f for f in (os.path.join(dp, x) for dp, _dn, fn in os.walk(os.path.join(folder, "sources")) for x in fn) if re.fullmatch(r"P\d{3}-\d{3}-.*\.md", os.path.basename(f)))
    typ = {f: re.search(r"^type: (\S+)", open(f, encoding="utf-8").read(), re.M).group(1) for f in cards}
    others = [f for f in cards if typ[f] in ("claim", "method", "definition")]; rnd.shuffle(others)
    forms = [r"q_{%d} = \frac{q_{max} K c}{1 + K c}", r"Q_{%d}(T) = Q_0 - k\,(T - T_0)", r"S_{%d} = S_0 e^{-t/\tau} + \sum_{i} w_i x_i", r"h_{%d} = h_0 (1 + \alpha T)"]
    eq_cards = ([f for f in cards if typ[f] == "model"] + others)[:equations]
    for n, f in enumerate(eq_cards):
        t = open(f, encoding="utf-8").read(); tex = forms[n % 4] % (n % 60)
        t = t.replace("\n## Codes\n", f"\n$${tex}$$\n\n## Codes\n- equation:: {tex} (eq. {n % 9 + 1})\n", 1)
        if n % 12 == 0: t = t.rstrip("\n") + "\n- symbol:: K = none — a constant of the fit, which no concept holds\n"
        open(f, "w", encoding="utf-8").write(t)
    bysrc = {}
    for f in cards:
        if typ[f] == "observation": bysrc.setdefault(os.path.basename(f)[:4], []).append(f)
    pids = sorted(bysrc)
    for made in range(crops if pids else 0):
        pid = pids[made % len(pids)]; fig = made // len(pids) + 1; panel = "abcd"[made % 4]
        with open(os.path.join(os.path.dirname(bysrc[pid][0]), f"{pid}-F{fig}{panel}.webp"), "wb") as h: h.write(b"x")
        for f in rnd.sample(bysrc[pid], min(len(bysrc[pid]), 1 + made % 3)):
            t = open(f, encoding="utf-8").read()
            if re.search(r"^- anchor:: ", t, re.M): t = re.sub(r"^(- anchor:: .*)$", lambda mo: mo.group(1) + f", F{fig}{panel}", t, count=1, flags=re.M)
            else: t = t.replace("\n## Codes\n", f"\n## Codes\n- anchor:: F{fig}{panel}, p1\n", 1)
            open(f, "w", encoding="utf-8").write(t)
    print(f"Added: an equation on {len(eq_cards)} cards, {crops if pids else 0} figure crops.")


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = ap.add_subparsers(dest="cmd", required=True)
    mk = sub.add_parser("make"); mk.add_argument("folder"); mk.add_argument("--sources", type=int, required=True)
    mk.add_argument("--cards-per-source", type=int, default=110); mk.add_argument("--concepts", type=int); mk.add_argument("--seed", type=int, default=1)
    mk.add_argument("--equations", type=int, default=0); mk.add_argument("--crops", type=int, default=0)
    me = sub.add_parser("measure"); me.add_argument("folder"); me.add_argument("--commands", default="health,check,discover,routes --readiness,build")
    bu = sub.add_parser("budget"); bu.add_argument("folder")
    for p in (me, bu): p.add_argument("--mesh", default=MESH); p.add_argument("--limit-gb", type=float, default=LIMIT_GB)
    a = ap.parse_args()
    if a.cmd == "make":
        k = a.concepts or int(round(600 * math.sqrt(a.sources / 100)))  # the vocabulary grows slowly: about 600 at 100 sources, 1,200 at 400
        make(os.path.abspath(a.folder), a.sources, a.cards_per_source, max(40, k), a.seed)
        if a.equations or a.crops: add_media(os.path.abspath(a.folder), a.equations, a.crops, a.seed)
    elif a.cmd == "measure":
        measure(a.folder, [c.strip() for c in a.commands.split(",") if c.strip()], a.mesh, a.limit_gb)
    else:
        rows, over = measure(a.folder, list(BUDGETS), a.mesh, a.limit_gb), []
        for cmd, st, dt, gb, _m, out_ in rows:
            s_, g_ = BUDGETS[cmd]
            if crashed(st, out_) or dt > s_ or gb > g_: over.append(f"{cmd}: exit {st}, {dt:.0f} s (budget {s_}), {gb:.2f} GB (budget {g_})")
        if over: print("Over budget:\n  " + "\n  ".join(over)); sys.exit(1)
        print("Every command is within its budget.")


if __name__ == "__main__":
    main()
