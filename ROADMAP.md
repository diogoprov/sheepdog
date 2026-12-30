# Roadmap for sheepdog and crywolf, 2027

This roadmap covers January to December 2027. It states what we intend
to do and what we do not intend to do in
[sheepdog](https://github.com/diogoprov/sheepdog) and
[crywolf](https://github.com/diogoprov/crywolf). It describes
intentions, not commitments: priorities may change with user reports,
CRAN requests and the time available to a small team. Released changes
are listed in the `NEWS.md` of each package.

## Direction

The two packages cover consecutive steps in the analysis of passive
acoustic monitoring data:

- **sheepdog** handles measurement: sampling clips for review, recording
  verdicts, calibrating classifier scores and preparing detection
  histories.
- **crywolf** handles the ecological process: occupancy models that
  account for false positives, with checks of their calibration.

They remain independent packages. sheepdog can be used without crywolf,
and crywolf accepts data from other sources. The documented export
format of
[`export_occupancy_data()`](https://provetelab.org/sheepdog/reference/export_occupancy_data.md)
connects them. The long-term aim is to carry the uncertainty of
classifier scores through to occupancy estimates.

## Priorities

### 1. Stable releases

*First half of 2027*

- Release sheepdog 3.5.0 with the features now in the development
  version: window-level performance measures, audits of clip inclusion,
  corrected weights when review rounds are combined, clips cut from
  annotations, and detection histories in multi-day occasions.
- Complete the CRAN submission of crywolf, then release the changes in
  its development version.
- Change the default of `sustained` in
  [`threshold_bootstrap()`](https://provetelab.org/sheepdog/reference/threshold_bootstrap.md)
  to `FALSE` in the minor version after 3.5.0, as the function already
  announces.

### 2. Documentation and project practices

*First half of 2027*

- Publish an architecture overview of each package and of the data
  exchanged between them.
- Document governance, maintainer roles and continuity of maintenance.
- Publish a security policy and add static code analysis to continuous
  integration.
- Work towards the OpenSSF Best Practices passing badge, then assess the
  silver level.
- Update the Portuguese versions of the main sheepdog articles.

### 3. Classifier support in sheepdog

*Throughout 2027*

- Check compatibility with the output of BirdNET-Analyzer 3.0 against
  real files, including the species codes of taxa other than birds.
- Maintain the readers for Perch, OpenSoundscape and Arbimon pattern
  matching.
- Consider other formats when users can provide real example files and
  the meaning of the scores is documented.

### 4. Review and calibration workflow in sheepdog

*Second half of 2027*

- Add calibration to the local review app, starting with the models
  fitted by ‘lme4’.
- Evaluate a sampling mode that selects clips with ambiguous scores for
  classifier retraining. Such clips would be kept out of calibration and
  of false-positive estimation.
- Study how to divide a limited review effort between random and
  directed sampling.

### 5. Occupancy models in crywolf

*Throughout 2027*

- Evaluate the functions still marked as experimental, including
  `fp_occu_mc()`, `fp_occu_ms_dyn()` and `fp_review_priority()`, and
  decide which can join the stable interface.
- Continue research on an occupancy model that uses continuous
  classifier scores, without a user-chosen threshold. It will enter
  crywolf only if it passes validation with simulated and field data. A
  negative result is possible.

### 6. External review

*No date set*

- Prepare sheepdog for the rOpenSci review of statistical software.
  crywolf would follow after a longer period with a stable interface.

## Not planned for 2027

- **Merging the packages**, or making either one require the other.
- **Training classifiers.** sheepdog prepares training clips, but
  training stays in BirdNET-Analyzer and similar tools.
- **Hosting recordings or running an online service.** The review app
  runs locally and reads files from the user’s computer.
- **Modelling confusion between species** in crywolf, where a call of
  one species is labelled as another. This requires its own verification
  design and remains a research question.
- **A joint species distribution model with latent factors** in crywolf.
  `fp_state_draws()` passes occupancy states to packages built for that
  purpose.
- **Estimates of animal abundance from call counts.** The Royle-Nichols
  model in crywolf uses latent abundance to describe variation in
  detection; its output should not be read as a count of animals.
- **Breaking changes to the stable interfaces.** If one becomes
  unavoidable, it will come with a major version and migration guidance.

## How to influence this roadmap

Open an issue in
[sheepdog](https://github.com/diogoprov/sheepdog/issues) or
[crywolf](https://github.com/diogoprov/crywolf/issues). Reports based on
real study designs are especially useful. For larger contributions,
please open an issue before writing code; the contributing guide of each
package explains the process.

We will review this document at least once a year and after each major
release.

*Last reviewed: 30 December 2026*
