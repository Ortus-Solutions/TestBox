# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

* * *

## [Unreleased]

### Added

- The new coverage option `generator` is the class path of the `CoverageGenerator` to use, instead of the one TestBox detects. It lets a project plug in its own coverage provider, which is built with the coverage options. The reports name what measured the run through the provider's `getProviderName()`.
- A coverage provider for Lucee that reads the [lucee-coverage](https://github.com/xdecock/lucee-coverage) line recorder (`CoverageGeneratorLuceeCoverage`), loaded as a `-javaagent` or as an OSGi bundle, an alternative to FusionReactor. It needs lucee-coverage 2.0.0 or later. It is detected on Lucee when the recorder is loaded and FusionReactor is not, or selected with the `generator` option.
- Branch coverage. A coverage provider can now say which branch of every `if`/`else if`/`else`, `switch`, loop and `catch` ran, through the new `supportsBranchCoverage()` and `getBranchDecisions()` hooks of `CoverageGenerator`. The coverage query gets the `numBranches`, `numCoveredBranches` and `branchData` columns, and the stats get `hasBranchCoverage`, `totalBranches`, `totalCoveredBranches` and `percBranchCoverage`. Providers without the hooks keep reporting line coverage only.
- Branch figures in the reports, whenever the provider has them: Cobertura (`branch-rate`, `branches-covered`/`branches-valid` and a `condition-coverage` with its conditions on every line that holds a decision), LCOV (`BRDA`, `BRF` and `BRH`), SonarQube (`branchesToCover` and `coveredBranches`), the HTML coverage card, the text, console and min text reporters, and the JSON result.
- The lucee-coverage provider reports branch coverage by asking the lucee-coverage analysis (`Coverage.cfc`, its `cfml` folder mapped as `/luceecoverage`): statement branches and, with the agent started as `=expressions`, the arms of `&&`, `||`, ternary and elvis operators, with the parts of the source each one evaluated. Without that mapping it reports lines only, and says so.
- With `isBatched`, the branch figures, the left out files and the partly run lines are merged across batches too; the last two are kept in a `coverageAnalysis.json` beside `coverageReport.json`. A file with no figures at all, such as one that changed after it was measured, shows as not measured rather than as covered.
- The code browser shows the branches per project, folder and file, a covered/total badge beside each decision, and chips for the arms that never ran, or for the ones that ran when those are fewer, with a button to show every arm.
- The code browser and the stats card say how the branches were analysed ("Branch analysis: java, Lucee 8.0.0.310, lucee-coverage 1.2.3"), list the files with something the analysis could not measure, and underline the parts of an expression that ran or never ran. A provider tells it through the new `getAnalysisInfo()` and `getBranchesNotMeasured()` hooks of `CoverageGenerator`.
- The code browser marks a line where only some of the statements ran (a one-line closure whose body was never called): the line keeps its hits, gets the warning marker and "1 of 2 statements never ran". A provider tells it through the new `getPartialLines()` hook of `CoverageGenerator`; the lucee-coverage provider fills it from `partialLines()` of the lucee-coverage analysis.
- A file the lucee-coverage analysis has no lines for (a source that changed after it was measured, or a page it cannot read) is now listed as left out of the figures, as a whole file, instead of showing with no explanation.
- The code browser underlines the right text when a provider counts the columns of a span in code points (RustCFML) and not in UTF-16 units (Lucee): the provider says so with `offsetUnit` in `getAnalysisInfo()`, and a line with an emoji is no longer shifted.
- The coverage reports say how the provider counts, from what its analysis states: a note on the index page for statements it leaves out (outside functions, static blocks, constant defaults) or a recorder that cannot load, and a legend that reads "at least" when the hit counts can be low under threads. A provider that states nothing adds nothing.

### Fixed

- The coverage browser no longer fails on Lucee (6 and 7) with `No matching function [CHAR] found`: the page template uses `chr()`.
- The coverage browser no longer shows the source of another file on a page when it is generated on Lucee: the pages are rendered in parallel and the page template kept its variables in the component's `variables` scope, where the threads shared them. The template now keeps them in its own `local` scope.
- On Adobe ColdFusion, the page of a file no longer takes the colour of the total coverage instead of its own.
- Batched code coverage (`isBatched`) can now merge its batches. Before, the option never reached the merge, so the stats, code browser and report files held the last batch only. Give the batches of one run the same `batchId`, and each run a new one (new `batchId` coverage option, and URL parameter of the HTML and streaming runners). The lines of those batches are merged and their hits summed, and the SonarQube, Cobertura and LCOV files are written from the merged data. The data is kept in the server's temp directory, one set for each `pathToCapture` and `batchId`. Without a `batchId` nothing is merged or saved, as before. Set `cleanAfter` (coverage option and URL parameter) on the last batch of a run to delete the saved data of that run once its reports are written.
- The SonarQube, Cobertura and LCOV coverage files can be written on Adobe ColdFusion 2023. The writers passed `directoryCreate()` more arguments than it takes there, and the SonarQube writer was not found on case sensitive file systems.

## [7.3.1] - 2026-12-23

## [7.3.1] - 2026-12-23

### Fixed

- TESTBOX-479 Code coverage with FusionReactor on Adobe ColdFusion and Lucee no longer errors with `could not find component or class with name [data.TemplateCompiler_Lucee]`: the template compilers are now created with the correct path.

## [7.3.0] - 2026-12-16

### Added

- Code coverage can write a **Cobertura XML** report (`coverage.cobertura.XMLOutputPath`) and an **LCOV** tracefile (`coverage.lcov.outputPath`), the formats read by GitHub Actions coverage reporters, Codecov, GitLab and most code quality services. The HTML and streaming runners accept them as `coverageCoberturaXMLOutputPath` and `coverageLcovOutputPath`.
- The BoxLang CLI runner (`./run`) supports code coverage with `--coverage`, `--coverage-path`, `--coverage-whitelist`, `--coverage-blacklist`, `--coverage-browser-dir`, `--coverage-sonarqube-path`, `--coverage-cobertura-path` and `--coverage-lcov-path`. Start the run with `BOXLANG_CODEPROFILERENABLED=true`.
- The code coverage browser, the HTML reporters' coverage card and the standalone coverage report share the new TestBox look. The browser is a self contained page set (no jQuery, Bootstrap 4 or SyntaxHighlighter files, nothing copied to an `assets` folder) with a coverage ring, stacked bar and threshold chips, files grouped by folder with a roll up for each folder, text and level filters, line level hit counts, Prism highlighting by language and a next missed line shortcut (`N`).
- `coverageThresholds` (`good` default `85`, `bad` default `50`) sets the marks that color and filter the coverage reports. The old, misspelled `coverageTresholds` option still works.
- The BoxLang CI jobs run with code coverage, publish the Cobertura, LCOV and HTML coverage reports as artifacts, and add a coverage summary to the job summary and the pull request.

### Fixed

- The coverage report writers (SonarQube, Cobertura and LCOV) create the output folder when it does not exist, instead of failing the run.
- The SonarQube coverage XML (`sonarQube.XMLOutputPath`) no longer throws `Key [XMLChildren] can only be use with an Element node, but you have a [DOCUMENT] node here` on BoxLang. The generator added children to the `<coverage>` root before attaching it to the document, and BoxLang treats an unattached element as a document node. The root is now attached first.
- Code coverage no longer reports 0% for a file that has no executable code, such as a template or class that holds nothing but comments. Coverage providers can now tell "this file has no executable lines" apart from "we have no coverage data for this file" through the new `hasExecutableCode()` hook in `CoverageGenerator`; the BoxLang provider answers it from the compiled blueprint's (empty) span list. Those files now report 100% instead of a bogus 0%.

## [7.2.2] - 2026-10-16

### Fixed

- `resolveRetries()` and a handful of reporter and runner helpers no longer use the elvis operator on struct members that may be missing, which left the variable undefined on Adobe 2023 without null support (`Variable SPECRETRIES is undefined`). They use `structKeyExists()` instead.

## [7.2.1] - 2026-10-16

### Fixed

- The BoxLang runner starts a named application with session management for the run, named after the project's `Application` (`this.name`) or `TestBoxRunner`, so specs that use the application or session scopes run from the CLI. BoxLang only starts an application for an `Application.bx` next to the running script, which the runner never had.
- The reporters and the status headers no longer call `getPageContext()` outside of a web request: with the bx-web-support module installed it is defined in the BoxLang CLI runner too, where it throws.
- The HTML and Agent reports point a failure at the spec that called a ColdBox testing helper such as `assertRouteIs()`, not at `coldbox/system/testing/BaseTestCase.cfc`: frames under `/coldbox/system/testing/` are treated like TestBox internals when choosing the origin, the code snippet and Open in editor.

## [7.2.0] - 2026-10-13

### Added

- TESTBOX-471 Ask AI on failures: copy a ready-made prompt, preview it, open it in ChatGPT or Claude, or copy it as JSON for a coding agent. It is on by default with a first-use notice and is controlled by the `aiAssist`, `aiProviders`, `aiContextLines`, `aiStackFrames` and `aiPrompt` reporter options.
- TESTBOX-471 The `urlParams` reporter option sets request params such as `editor` and `aiAssist` when a report is produced from code and there is no url scope.
- TESTBOX-471 `build/vendor` rebuilds the inlined front-end libraries with one command (`box run-script assets:update`) and CI keeps them honest.
- TESTBOX-469 New `AgentReporter` (`reporter=agent`): a compact, token-efficient JSON reporter for AI agents and automation. It emits totals plus only failed/errored specs, with options `detail`, `maxFailures`, `maxMessageLength`, `includeStack`, `stackDepth`, `includeSkipped` and `includeDebug`.
- Browser testing on BoxLang with the bx-playwright module, turned on by class annotations: any spec whose class, or a class it extends, has `@browser`, `@browserProfile` or `@baseURL` gets `browse( callback, options )`, `browserAvailable()`, `ensureBrowserInstalled()`, `getBrowserSupport()`, `this.playwright()` and the browser matchers, mixed in by the runner (public methods the spec declares itself are kept, private ones with the same name are replaced). `@browser( false )` turns it off for a class whose parent turns it on. `testbox.system.BrowserSpec` is an optional base class that carries `@browser`. One browser per bundle, closed by the runner after the bundle even when an `afterAll()` throws (when a request aborts, the next run that opens a browser closes the one left behind), and the kept screenshots, trace and videos of a failed `browse()` attached to the spec. Specs skip with an install hint when bx-playwright is missing or the engine is not BoxLang. The logic lives in `testbox.system.browser.BrowserSupport`.
- Browser matchers in `testbox.system.browser.BrowserMatchers`, registered for every browser bundle and usable from any BoxLang spec with `addMatchers()`: `toHaveTitle()`, `toHaveURL()`, `toHavePath()` and `toSee()` for pages, `toHaveText()`, `toBeVisible()`, `toBeHidden()`, `toHaveCount()` and `toHaveValue()` for locators, plus their `not` forms. They delegate to the retrying bx-playwright assertions, also when negated, and fail with the bx-playwright message.
- `attach( path, type, name )` in every spec to attach files to the running spec, kept in the new `attachments` array of the spec stats for passed and failed specs. The JSON report includes them, the Simple report links them, the JUnit and ANT JUnit reports add a `<system-out>` with one `[[ATTACHMENT|path]]` line per file, and the text, console and stream outputs list them under failed specs.
- Spec retries: a `retries` argument on `it()`, `fit()` and `xit()`, a `retries` bundle annotation, a `retries` method annotation for xUnit tests, and a global `retries` runner option (BoxLang runner `--retries=N`). The spec value wins over the bundle annotation, which wins over the global option. A failing or erroring spec reruns its `beforeEach()`, body and `afterEach()` (or `setup()`, test and `teardown()`) up to N more times and records the final attempt. Skipped specs are never retried. The new `attempts` spec stat counts the runs and the text, console, Simple and stream outputs show "(passed after N attempts)".
- Run only what failed: `TestResult.getFailedTargets()` returns the bundles and spec ids that failed or errored in a run (bundles that failed outside of a spec go to `bundleErrors` and are not rerun). The Simple, Min, Dot and Doc reports show a **Run Failed** button next to **Run All**, a link built from the report itself, so web runners keep no state. The BoxLang runner writes `{reportpath}/.testbox-failed.json` on every run and `./run --failed` reruns only those; when the file is missing or lists nothing, it prints a message and runs nothing.
- The Simple, Min, Dot and Doc reports show image attachments (failure screenshots) as thumbnails that open full size, embedded in the page so they work over http and in saved reports. Images up to the new `inlineImageMaxKB` reporter option (default `2048`, `0` turns it off) are embedded, larger ones stay links. A trace attachment offers a **Copy show-trace command** button. A failed spec's screenshots are embedded once, in its failure card.
- BoxLang runner `--web-server`, `--web-server-url` and `--web-server-timeout`: start a web server command before the tests, wait until its URL answers, stop it and its child processes after the tests, and exit with code 1 when it does not answer in time. The URL becomes the default `baseURL` of browser bundles through `server.testbox.webServerURL`.

### Changed

- TESTBOX-471 The HTML reporters (`Simple`, `Min`, `Dot`, `Doc`) are rebuilt on Bootstrap 5.3, Bootstrap Icons, Alpine and Prism, with light and dark themes and the new TestBox logos. Everything is still inlined so reports run airgapped, and a page went from about 1.4 MB to about 0.45 MB.
- TESTBOX-471 The verdict is the first thing in every HTML report: a sticky green or red banner with the counts, a proportion bar and status filters, and bundle exceptions get their own alert.
- TESTBOX-471 Re-run links (run bundle, suite or spec) are plain links to the runner that carry only the requested `testBundles`, `testSuites` or `testSpecs`, so a refresh runs it again. Every other runner option falls back to its default.
- TESTBOX-471 `Dot` opens a spec's details in a drawer instead of `alert()`, `Doc` is a styled page with a bundle navigation, and the status chips of `Min` and `Dot` now filter.
- TESTBOX-471 Report templates keep only markup. Their logic moved to `system/reports/ReportHelper.cfc` and `BaseHTMLReporter.cfc`.
- `Playwright.AssertionFailed` exceptions now count as spec failures, like `TestBox.AssertionFailed`, in BDD specs and xUnit tests, keeping their message and detail. Other `Playwright.*` errors still count as errors.
- xUnit failures now also record the failure detail in the spec stats.

### Fixed

- TESTBOX-471 The bundle badge of the HTML reporters showed a negative error count (`-1 error`) when a bundle threw outside a spec, for example in `beforeAll()`. It now shows none.
- Specs that do not extend `testbox.system.BaseSpec` errored: the virtual BaseSpec missed its private state (`$specStatsHolder`), three of its methods declared a `BaseSpec` return type and `expect()` resolved `Expectation` relative to the spec. They run again.
- `ensureBrowserInstalled()` downloaded Chrome for Testing for a profile with a branded channel (`chrome`, `msedge`). It now skips the install, as the installed browser is used.
- A bundle browser that failed to close left the ledger, so no later run closed it. It now stays in the ledger and the error goes to `testbox.log`.
- The `run` script now quotes its arguments, so runner options with spaces reach the BoxLang runner intact.
- The `JUnit` and `ANTJunit` reporters failed on BoxLang without the `bx-esapi` module (`encodeForXMLAttribute()`). They now fall back to `xmlFormat()`, also on Adobe with full null support.

### Removed

- TESTBOX-471 The `url.fullPage` switch of the HTML reporters. A report is always a complete page.

## [7.1.0] - 2026-09-11

<https://testbox.ortusbooks.com/readme/release-history/whats-new-with-7.1.0>

### Added

- TESTBOX-451 BDD class `skip` annotation support for skipping entire test classes.
- TESTBOX-457 Expectation context support via `expect( value ).withContext( message )` that prepends semantic context to all failure messages including negated matchers and custom matchers.
- TESTBOX-458 Collection expectation modes: `expectAny()`, `expectSome()`, and `expectNone()` alongside existing `expectAll()` with detailed failure summaries including element index/key and pass count reporting.
- TESTBOX-459 Grouped assertions via `$assert.all()`, `assertAll()` that run multiple assertion closures and report every failure at once instead of stopping at the first.
- TESTBOX-460 New matchers: `toBeTruthy()`, `toBeFalsy()`, `toBeSameInstanceAs()`, `toHaveSize()`, `toThrowMatching()`, `toIncludeAll()`, `toIncludeAny()`, and `toIncludeNone()`.
- TESTBOX-461 Set expectations: `toBeASet()`, `toEqualSet()`, `toBeSubsetOf()`, `toBeSupersetOf()`, `toBeDisjointFrom()`, `toHaveUnion()`, `toHaveIntersection()`, `toHaveDifference()`, and `toHaveSymmetricDifference()` for working with BoxLang Set objects.
- TESTBOX-462 Range expectations: `toBeRange()`, `toContainValue()`, `toContainRange()`, `toBeInRange()`, `toBeBeforeRange()`, `toBeAfterRange()`, `toBeBounded()`, `toBeUnbounded()`, `toBeHalfBounded()`, `toBeIterable()`, `toBeAscending()`, `toBeDescending()`, `toHaveStep()`, and `toClampTo()` for BoxLang Range objects.
- TESTBOX-463 Data navigator expectations: `toHavePath()`, `toHavePathValue()`, `toHavePathType()`, `toHavePathSatisfying()`, `path()`, and `queryPath()` for navigating and asserting against nested BoxLang data structures using dot-notation, array indexes, wildcards, filters, and recursive descent.
- TESTBOX-464 New assertion BIFs: `$assert.isTruthy()`, `$assert.isFalsy()`, `$assert.includesAll()`, `$assert.includesAny()`, and `$assert.includesNone()`.

### Changed

- TESTBOX-466 The `coverageEnabled` URL parameter in the CFML test runner now defaults to `false` instead of `true`. Code coverage requires FusionReactor and is now opt-in. Pass `?coverageEnabled=true` to restore the previous behavior.

### Improvements

- TESTBOX-455 Expand the BoxLang CLI url-scope guard so it skips only when the scope truly isn't there, instead of assuming it is always absent in CLI mode.
- Improve matcher failure messages with optional contextual prefix for distinguishing chained expectations.
- Improve `expectAll()` failure messages to include pass/fail counts and per-element failure details with index/key context.
- Add the [What's New With 7.1.0](https://testbox.ortusbooks.com/readme/release-history/whats-new-with-7.1.0) release page documenting all new assertion and expectation features.

### Fixed

- TESTBOX-448 Fix MockBox `$args()` struct-order fragility and add Set/Range support to argument matching.
- TESTBOX-449 Encode HTML for bundle and spec names in the Simple reporter so markup in test names no longer breaks the report.
- TESTBOX-450 Equalize assertions now handle different types of date and date/time objects for equality, instead of blindly calling `actual.equals()`.
- TESTBOX-452 Fix `GetPageContextResponse()` error while running BoxLang in Adobe compatibility mode.
- TESTBOX-453 Fix the BoxLang CLI runner misreading its own script path as a positional bundle argument.
- TESTBOX-454 Fix `KeyNotFoundException [url]` crashing every CLI run on BoxLang 1.17+.
- TESTBOX-456 Simplify the BoxLang CLI url scope guard to a plain `param`.
- TESTBOX-465 Fix `isLucee()` returning `true` on BoxLang, which broke engine detection helpers and engine-conditional skips.
- TESTBOX-467 Support engines running with full null support enabled.
- TESTBOX-468 Fix custom matcher failure messages not routing through the expectation's internal fail method.

## [7.0.0] - 2026-03-17

- <https://testbox.ortusbooks.com/readme/release-history/whats-new-with-7.0.0>

## [6.5.0] - 2026-01-25

- <https://testbox.ortusbooks.com/readme/release-history/whats-new-with-6.5.0>

## [6.4.0] - 2025-09-18

- <https://testbox.ortusbooks.com/readme/release-history/whats-new-with-6.4.0>

## [6.3.2] - 2025-04-29

### Fixed

- Update the `run` runners so they use the calculated location paths.

## [6.3.1] - 2025-04-01

### Fixed

- Fixed a typo in BaseReporter

## [6.3.0] - 2025-02-25

- <https://testbox.ortusbooks.com/readme/release-history/whats-new-with-6.3.0>

## [6.2.1] - 2025-02-06

- <https://testbox.ortusbooks.com/readme/release-history/whats-new-with-6.2.1>

## [6.2.0] - 2025-01-31

- <https://testbox.ortusbooks.com/readme/release-history/whats-new-with-6.2.0>

## [6.1.0] - 2025-01-28

- <https://testbox.ortusbooks.com/readme/release-history/whats-new-with-6.1.0>

## [6.0.1] - 2024-12-05

## [6.0.0] - 2024-09-27

- <https://testbox.ortusbooks.com/readme/release-history/whats-new-with-6.0.0>

### New Features

- TESTBOX-391 MockBox converted to script
- TESTBOX-392 BoxLang classes support
- TESTBOX-393 New environment helpers to do skip detections or anything you see fit: isAdobe, isLucee, isBoxLang, isWindows, isMac, isLinux
- TESTBOX-394 new `test(), xtest(), ftest()` alias for more natuarl testing
- TESTBOX-397 debug() get's two new arguments: label and showUDFs
- TESTBOX-398 DisplayName on a bundle now shows up in the reports
- TESTBOX-399 xUnit new annotation for @DisplayName so it can show instead of the function name
- TESTBOX-401 BoxLang CLI mode and Runner
- TESTBOX-402 New matcher: toHaveKeyWithCase()
- TESTBOX-403 Assertions: key() and notKey() now have a CaseSensitive boolean argument

## Improvements

- TESTBOX-289 showUDFs = false option with debug()
- TESTBOX-331 TextReporter doesn't correctly support testBundles URL param
- TESTBOX-395 adding missing focused argument to spec methods
- TESTBOX-396 Generating a repeatable id for specs to track them better in future UIs

## Bugs

- TESTBOX-123 If test spec descriptor contains a comma, it can not be drilled down to run that one spec directly
- TESTBOX-338 describe handler in non-called test classes being executed

## Tasks

- TESTBOX-400 Drop Adobe 2018 support

[unreleased]: https://github.com/Ortus-Solutions/TestBox/compare/v7.3.1...HEAD
[7.3.1]: https://github.com/Ortus-Solutions/TestBox/compare/v7.3.0...v7.3.1
[7.3.0]: https://github.com/Ortus-Solutions/TestBox/compare/v7.2.2...v7.3.0
[7.2.2]: https://github.com/Ortus-Solutions/TestBox/compare/v7.2.1...v7.2.2
[7.2.1]: https://github.com/Ortus-Solutions/TestBox/compare/v7.2.0...v7.2.1
[7.2.0]: https://github.com/Ortus-Solutions/TestBox/compare/v7.1.0...v7.2.0
[7.1.0]: https://github.com/Ortus-Solutions/TestBox/compare/v7.0.0...v7.1.0
[7.0.0]: https://github.com/Ortus-Solutions/TestBox/compare/v6.5.0...v7.0.0
[6.5.0]: https://github.com/Ortus-Solutions/TestBox/compare/v6.4.0...v6.5.0
[6.4.0]: https://github.com/Ortus-Solutions/TestBox/compare/v6.3.2...v6.4.0
[6.3.2]: https://github.com/Ortus-Solutions/TestBox/compare/v6.3.1...v6.3.2
[6.3.1]: https://github.com/Ortus-Solutions/TestBox/compare/v6.3.0...v6.3.1
[6.3.0]: https://github.com/Ortus-Solutions/TestBox/compare/v6.3.0...v6.3.0
[6.2.1]: https://github.com/Ortus-Solutions/TestBox/compare/v6.2.0...v6.2.1
[6.2.0]: https://github.com/Ortus-Solutions/TestBox/compare/v6.1.0...v6.2.0
[6.1.0]: https://github.com/Ortus-Solutions/TestBox/compare/v6.0.1...v6.1.0
[6.0.1]: https://github.com/Ortus-Solutions/TestBox/compare/v6.0.0...v6.0.1
[6.0.0]: https://github.com/Ortus-Solutions/TestBox/compare/bc7774b4cc681cd8dfab08b2f3bba26a75f5601b...v6.0.0
