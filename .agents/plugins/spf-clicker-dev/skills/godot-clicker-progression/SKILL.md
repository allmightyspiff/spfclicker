---
name: godot-clicker-progression
description: >-
  Use this skill when designing or modifying clicker economy math, big-number formatting,
  bulk-buy calculations, multiplier/synergy pipelines, prestige/ascension resets, offline
  earnings, or versioned JSON save migrations in SPF Clicker.
---

# Clicker & Incremental Progression Systems

Build mathematically sound, data-driven progression systems for **SPF Clicker** that stay clean, deterministic, and easy to unit-test headlessly.

## 1. Big-Number Representation & Formatting

- Standard 64-bit `int` works up to ~$9.22 \times 10^{18}$, which late-game clicker upgrades easily surpass.
- Use **`float` (IEEE-754 double precision in Godot 4, accurate up to ~$10^{308}$)** or a dedicated `BigNumber` `RefCounted` helper (mantissa + exponent) for currency, costs, and CPS once progression passes billions/trillions.
- **Compact Formatter**:
  - Format values `< 1,000` cleanly as integers.
  - Format `>= 1,000` with compact suffixes (`K`, `M`, `B`, `T`, `Qa`, `Qi`, `Sx`, `Sp`, `Oc`, `No`, `Dc`, then scientific `eN` beyond) keeping 2 decimal places (e.g., `1.25M`, `42.80B`) so mobile portrait HUD labels never overflow.

## 2. Geometric Cost Curves & Closed-Form Bulk Buying

For generator/upgrade $i$ with base cost $c_0$, growth rate $r > 1$ (e.g. $r = 1.12$ to $1.15$), and owned count $k$:

- **Single Cost**:
  $$C(k) = \operatorname{round}\left(c_0 \cdot r^k\right)$$
- **Bulk Cost for $n$ units (`1x`, `10x`, `100x`)** using closed-form geometric series (O(1), never loop 100 times):
  $$C_{\text{bulk}}(k, n) = c_0 \cdot r^k \cdot \frac{r^n - 1}{r - 1}$$
- **Max Affordable (`Max`)** given currency $M$:
  $$n_{\max} = \left\lfloor \log_r \left(1 + \frac{M \cdot (r - 1)}{c_0 \cdot r^k}\right) \right\rfloor$$
  Guard edge cases (`M < C(k)` returns `0`, `r <= 1.0` falls back to linear division, clamp final purchase verification against floating-point rounding).

## 3. Multiplier & Synergy Pipelines

Keep base click/CPS separate from multiplicative layers so tooltips and balance stay transparent:

- **Effective Click Power**: `(base_click + flat_click_bonuses) * click_multipliers + cps_to_click_synergy * total_cps`
- **Effective CPS**: `sum(generator.count * generator.base_cps * generator.tier_multiplier) * global_multiplier * prestige_multiplier`
- Define upgrades, milestones (e.g., `2x` at owned `25`, `50`, `100`), and unlock thresholds in data-driven JSON (`res://data/upgrades.json`, `res://data/milestones.json`) or typed `Resource` files.

## 4. Prestige / Ascension & Offline Earnings

- **Prestige Reset**:
  - Convert lifetime run earnings into prestige currency (e.g., *Dark Matter* / *Quantum Cores*) via a diminishing-returns curve such as `floor(pow(run_earnings / threshold, 0.5))`.
  - Reset transient run state (`score`, generators, run milestones) while preserving persistent state (`prestige_currency`, permanent perks, settings, lifetime stats).
- **Offline Earnings**:
  - Store `last_saved_unix: int = int(Time.get_unix_time_from_system())` on save.
  - On load/resume, compute `elapsed = clampi(now - last_saved_unix, 0, MAX_OFFLINE_SECONDS)` (e.g., 8–24 hours cap), award `elapsed * get_total_cps() * offline_efficiency`, and surface a clean sci-fi "Welcome Back" summary modal when `elapsed >= 60`.

## 5. Versioned Save Schema & Migrations

- Keep `"version": <int>` in `user://savegame.json` and route older versions through sequential migrators (`_migrate_v1_to_v2`, `_migrate_v2_to_v3`) before applying state.
- Add headless unit tests (`tests/test_progression.gd`) verifying cost formulas, bulk-buy rounding, prestige resets, offline clamping, and backward-compatible save loading.
