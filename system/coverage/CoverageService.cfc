/**
 * ********************************************************************************
 * Copyright Ortus Solutions, Corp
 * www.ortussolutions.com
 * ********************************************************************************
 *
 * I handle capturing line coverage data. I can accept the following options:
 *
 * enabled - Boolean to turn coverage on or off
 * sonarQube.XMLOutputPath Absolute XML file path to write XML sunarQube file
 * cobertura.XMLOutputPath Absolute XML file path to write the Cobertura XML file
 * lcov.outputPath Absolute file path to write the LCOV file
 * browser.outputDir Absolute directory path to create html code coverage browser
 * pathToCapture Absolute path to root folder to capture coverage. Typically your web root
 * whitelist A comma-delimited list of file globbing paths relative to your pathToCapture of the ONLY files to match.  When emtpy, everything is matched by default
 * blacklist A comma-delimited list of file globbing paths relative to your pathToCapture of files to ignore
 * generator Optional class path of a CoverageGenerator to use instead of the auto-detected one (BoxLang profiler, then FusionReactor, then the lucee-coverage recorder on Lucee when it is loaded), e.g. testbox.system.coverage.data.CoverageGeneratorLuceeCoverage
 * isBatched Boolean, for a run split over several requests: with a batchId, each one reports the coverage of all the batches so far
 * batchId An ID shared by the batches of one run, and new for each run. Without it, nothing is merged
 * cleanAfter Boolean, set it on the last batch of a run to delete the run's saved data once its reports are written
 *
 */
component accessors="true" {

	/**
	 * Coverage Enabled or not
	 */
	property name="coverageEnabled" type="boolean";

	/**
	 * Struct of coverage options
	 */
	property name="coverageOptions" type="struct";

	/**
	 * The CoverageGenerator object reference
	 */
	property name="coverageGenerator" type="any";

	/**
	 * Bootstrap the Code Coverage service and decide if we'll be enabled or not
	 *
	 * @coverageOptions struct of options to initialize with
	 */
	function init( coverageOptions = {} ){
		// Default options
		variables.coverageOptions = setDefaultOptions( arguments.coverageOptions );
		variables.coverageEnabled = variables.coverageOptions.enabled;

		// If disabled in config, go no further
		if ( getCoverageEnabled() ) {
			variables.coverageGenerator = loadCoverageGenerator();
			variables.coverageEnabled   = coverageGenerator.configure();
			variables.coverageReporter  = loadCoverageReporter();
		}

		return this;
	}

	/**
	 * Reset system for a new test.  Turns on line coverage and resets in-memory statistics
	 */
	CoverageService function beginCapture(){
		if ( getCoverageEnabled() ) {
			coverageGenerator.beginCapture();
		}

		return this;
	}

	/**
	 * End the capture of data.  Clears up memory and optionally turns off line profiling
	 *
	 * @leaveLineProfilingOn Set to true to leave line profiling enabled on the server
	 */
	CoverageService function endCapture( leaveLineProfilingOn = false ){
		if ( getCoverageEnabled() ) {
			coverageGenerator.endCapture( leaveLineProfilingOn );
		}

		return this;
	}

	/**
	 * Process Code Coverage if enabled and set results inside the TestResult object
	 *
	 * @results.hint The instance of the TestBox TestResult object to build a report on
	 * @testbox.hint The TestBox core object
	 */
	CoverageService function processCoverage(
		required testbox.system.TestResult results,
		required testbox.system.TestBox testbox
	){
		if ( getCoverageEnabled() ) {
			// Prepare coverage data
			var qryCoverageData = generateCoverageData( getCoverageOptions() );

			// What the provider could not measure and how it analysed the branches, for the reports to show
			var analysis = {
				"info"        : structKeyExists( variables.coverageGenerator, "getAnalysisInfo" ) ? variables.coverageGenerator.getAnalysisInfo() : {},
				"notMeasured" : structKeyExists( variables.coverageGenerator, "getBranchesNotMeasured" ) ? variables.coverageGenerator.getBranchesNotMeasured() : {},
				"partial"     : structKeyExists( variables.coverageGenerator, "getPartialLines" ) ? variables.coverageGenerator.getPartialLines() : {}
			};

			if ( getCoverageOptions().isBatched ) {
				qryCoverageData = variables.coverageReporter.processCoverageReport( qryCoverageData, analysis );
			}

			// The files with no figures to show a percentage of, such as one that changed after it was measured
			analysis[ "unmeasured" ] = unmeasuredFiles( qryCoverageData, analysis.notMeasured );

			// The files are written after the merge, so that a batched run reports every batch so far
			// SonarQube Integration
			var sonarQubeResults = processSonarQube( qryCoverageData, getCoverageOptions() );

			// Cobertura Integration
			var coberturaResults = processCobertura( qryCoverageData, getCoverageOptions() );

			// LCOV Integration
			var lcovResults = processLcov( qryCoverageData, getCoverageOptions() );

			// Generate Stats
			var stats = processStats( qryCoverageData, analysis.unmeasured );

			// Generate code browser
			var browserResults = processCodeBrowser(
				qryCoverageData,
				stats,
				getCoverageOptions(),
				analysis
			);

			results.setCoverageEnabled( true );
			results.setCoverageData( {
				"provider"         : structKeyExists( variables.coverageGenerator, "getProviderName" ) ? variables.coverageGenerator.getProviderName() : "",
				"qryData"          : qryCoverageData,
				"stats"            : stats,
				"sonarQubeResults" : sonarQubeResults,
				"coberturaResults" : coberturaResults,
				"lcovResults"      : lcovResults,
				"browserResults"   : browserResults,
				"analysis"         : analysis
			} );

			// Last, so that the data of a run survives a report that failed and the batch can be retried
			if ( getCoverageOptions().isBatched ) {
				variables.coverageReporter.endCoverageReport();
			}
		}

		return this;
	}

	/**
	 * Render HTML representation of statistics
	 */
	function renderStats( required struct coverageData, boolean fullPage = true ){
		var stats         = coverageData.stats;
		var pathToCapture = getCoverageOptions().pathToCapture;

		var codeBrowser = new browser.CodeBrowser( getCoverageOptions().coverageTresholds );

		savecontent variable="local.statsHTML" {
			include "/testbox/system/coverage/stats/coverageStats.cfm";
		}

		return local.statsHTML;
	}

	/**
	 * Default user option struct and do some validation
	 *
	 * @opts The options to default and check
	 */
	private function setDefaultOptions( struct opts = {} ){
		if ( !structKeyExists( opts, "enabled" ) || isNull( opts.enabled ) ) {
			opts.enabled = false;
		}

		if ( !structKeyExists( opts, "sonarQube" ) || isNull( opts.sonarQube ) ) {
			opts.sonarQube = {};
		}
		if ( !structKeyExists( opts.sonarQube, "XMLOutputPath" ) || isNull( opts.sonarQube.XMLOutputPath ) ) {
			opts.sonarQube.XMLOutputPath = "";
		}

		if ( !structKeyExists( opts, "cobertura" ) || isNull( opts.cobertura ) ) {
			opts.cobertura = {};
		}
		if ( !structKeyExists( opts.cobertura, "XMLOutputPath" ) || isNull( opts.cobertura.XMLOutputPath ) ) {
			opts.cobertura.XMLOutputPath = "";
		}

		if ( !structKeyExists( opts, "lcov" ) || isNull( opts.lcov ) ) {
			opts.lcov = {};
		}
		if ( !structKeyExists( opts.lcov, "outputPath" ) || isNull( opts.lcov.outputPath ) ) {
			opts.lcov.outputPath = "";
		}

		if ( !structKeyExists( opts, "browser" ) || isNull( opts.browser ) ) {
			opts.browser = {};
		}
		if ( !structKeyExists( opts.browser, "outputDir" ) || isNull( opts.browser.outputDir ) ) {
			opts.browser.outputDir = "";
		}

		// Clean up the browser output dir if it is set
		if ( len( opts.browser.outputDir ) ) {
			// Expand the output dir if it looks like it needs it
			if (
				!directoryExists( opts.browser.outputDir ) && directoryExists(
					expandPath( opts.browser.outputDir )
				)
			) {
				opts.browser.outputDir = expandPath( opts.browser.outputDir );
			}

			opts.browser.outputDir = normalizeSlashes( opts.browser.outputDir );

			if ( !opts.browser.outputDir.endsWith( "/" ) ) {
				opts.browser.outputDir = opts.browser.outputDir & "/";
			}
		}

		// coverageThresholds is the correctly spelled name, coverageTresholds is kept for existing configs
		if ( structKeyExists( opts, "coverageThresholds" ) && !isNull( opts.coverageThresholds ) ) {
			opts.coverageTresholds = opts.coverageThresholds;
		}
		if ( !structKeyExists( opts, "coverageTresholds" ) || isNull( opts.coverageTresholds ) ) {
			opts.coverageTresholds = {};
		}
		if ( !structKeyExists( opts.coverageTresholds, "good" ) || isNull( opts.coverageTresholds.good ) ) {
			opts.coverageTresholds.good = 85;
		}
		if ( !structKeyExists( opts.coverageTresholds, "bad" ) || isNull( opts.coverageTresholds.bad ) ) {
			opts.coverageTresholds.bad = 50;
		}
		opts.coverageThresholds = opts.coverageTresholds;

		if ( !structKeyExists( opts, "pathToCapture" ) || isNull( opts.pathToCapture ) ) {
			opts.pathToCapture = "";
		}
		if ( !structKeyExists( opts, "whitelist" ) || isNull( opts.whitelist ) ) {
			opts.whitelist = "";
		}
		if ( !structKeyExists( opts, "blacklist" ) || isNull( opts.blacklist ) ) {
			opts.blacklist = "";
		}
		if ( !structKeyExists( opts, "generator" ) || isNull( opts.generator ) ) {
			opts.generator = "";
		}
		if ( !structKeyExists( opts, "isBatched" ) || isNull( opts.isBatched ) ) {
			opts.isBatched = false;
		}
		if ( !structKeyExists( opts, "batchId" ) || isNull( opts.batchId ) ) {
			opts.batchId = "";
		}
		if ( !structKeyExists( opts, "cleanAfter" ) || isNull( opts.cleanAfter ) ) {
			opts.cleanAfter = false;
		}

		// If no path provided to capture
		if ( !len( opts.pathToCapture ) ) {
			// Look for a /root mapping which is a common ColdBox convention
			var appMetadata = getApplicationMetadata();
			if ( structKeyExists( appMetadata, "mappings" ) && !isNull( appMetadata.mappings ) ) {
				var mappings = appMetadata.mappings;
			} else {
				var mappings = {};
			}
			if ( mappings.keyExists( "/root" ) ) {
				opts.pathToCapture = expandPath( "/root" );
				// And default to entire web root
			} else {
				opts.pathToCapture = expandPath( "/" );
			}
		} else if ( !directoryExists( opts.pathToCapture ) && directoryExists( expandPath( opts.pathToCapture ) ) ) {
			opts.pathToCapture = expandPath( opts.pathToCapture );
		}

		opts.pathToCapture = normalizeSlashes( opts.pathToCapture );

		if ( !opts.pathToCapture.endsWith( "/" ) ) {
			opts.pathToCapture = opts.pathToCapture & "/";
		}

		// Bypass validation if not enabled
		if ( !opts.enabled ) {
			return opts;
		}

		if ( !directoryExists( opts.pathToCapture ) ) {
			throw(
				message = "Coverage option [pathToCapture] does not point to a real and absolute directory path.",
				detail  = opts.pathToCapture
			);
		}

		return opts;
	}

	/**
	 * Build coverage data via the active CoverageGenerator provider
	 */
	private function generateCoverageData( required struct opts ){
		return coverageGenerator.generateData(
			opts.pathToCapture,
			opts.whitelist,
			opts.blacklist
		);
	}

	/**
	 * Write out SonarQube generic coverage XML file
	 */
	private function processSonarQube( required query qryCoverageData, required struct opts ){
		if ( len( opts.sonarQube.XMLOutputPath ) ) {
			// Create XML generator
			var sonarQube = new sonarQube.SonarQube();
			// Prettify output
			sonarQube.setFormatXML( true );

			// Generate XML (writes file and returns string
			sonarQube.generateXML( qryCoverageData, opts.sonarQube.XMLOutputPath );
			return opts.sonarQube.XMLOutputPath;
		}
		return "";
	}


	/**
	 * Write out the Cobertura XML file
	 */
	private function processCobertura( required query qryCoverageData, required struct opts ){
		if ( len( opts.cobertura.XMLOutputPath ) ) {
			var cobertura = new cobertura.Cobertura();
			cobertura.setSourceRoot( opts.pathToCapture );

			cobertura.generateXML( qryCoverageData, opts.cobertura.XMLOutputPath );
			return opts.cobertura.XMLOutputPath;
		}
		return "";
	}

	/**
	 * Write out the LCOV file
	 */
	private function processLcov( required query qryCoverageData, required struct opts ){
		if ( len( opts.lcov.outputPath ) ) {
			var lcov = new lcov.Lcov();

			lcov.generate( qryCoverageData, opts.lcov.outputPath );
			return opts.lcov.outputPath;
		}
		return "";
	}

	/**
	 * Generate statistics from the coverage data
	 */
	private struct function unmeasuredFiles( required query qryCoverageData, required struct notMeasured ){
		var found = {};
		for ( var row in arguments.qryCoverageData ) {
			if ( row.numExecutableLines > 0 || !structKeyExists( arguments.notMeasured, row.filePath ) ) {
				continue;
			}
			for ( var entry in arguments.notMeasured[ row.filePath ] ) {
				if ( listFindNoCase( "stale-source,page-unavailable", entry.reason ) ) {
					found[ row.filePath ] = true;
				}
			}
		}
		return found;
	}

	/**
	 * Build the stats of the run
	 */
	private function processStats( required query qryCoverageData, struct unmeasured = {} ){
		var coverageStats = new stats.CoverageStats();
		return coverageStats.generateStats( qryCoverageData, arguments.unmeasured );
	}

	/**
	 * Generate code browser
	 */
	private function processCodeBrowser(
		qryCoverageData,
		stats,
		opts,
		struct analysis = {}
	){
		// Only generate browser if there's a generation path specified
		if ( len( opts.browser.outputDir ) ) {
			var codeBrowser = new browser.CodeBrowser( opts.coverageTresholds );
			codeBrowser.generateBrowser(
				qryCoverageData,
				stats,
				opts.browser.outputDir,
				arguments.analysis
			);
			return opts.browser.outputDir;
		}
		return "";
	}

	/*
	 * Turns all slashes in a path to forward slashes except for \\ in a Windows UNC network share
	 * Also changes double slashes to a single slash
	 */
	function normalizeSlashes( string path ){
		if ( path.left( 2 ) == "\\" ) {
			path = "\\" & path.replace( "\", "/", "all" ).right( len( path ) - 2 );
			return path.replace( "//", "/", "all" );
		} else {
			return path.replace( "\", "/", "all" ).replace( "//", "/", "all" );
		}
	}


	/**
	 * Acquire a CoverageGenerator component which does the hard work.
	 *
	 * Auto-detects the engine provider: BoxLang when {@code server} exposes the
	 * "boxlang" key AND its code-profiling provider reports available (profiler
	 * service reachable + {@code codeProfilerEnabled} config on), then
	 * FusionReactor, then the lucee-coverage recorder on Lucee when it is loaded.
	 * Without any of them the FusionReactor provider is returned, and turns coverage off. The {@code generator} option names a CoverageGenerator
	 * class path and skips the detection.
	 */
	private component function loadCoverageGenerator(){
		if ( len( getCoverageOptions().generator ) ) {
			return createObject( "component", getCoverageOptions().generator ).init( getCoverageOptions() );
		}

		if ( server.keyExists( "boxlang" ) ) {
			var boxLangGenerator = new data.CoverageGeneratorBoxLang();
			if ( boxLangGenerator.isProviderAvailable() ) {
				return boxLangGenerator;
			}
		}

		// On Lucee, FusionReactor keeps priority. The lucee-coverage recorder is the fallback when FusionReactor is not there.
		if ( server.keyExists( "lucee" ) ) {
			try {
				var fusionReactorGenerator = new data.CoverageGeneratorFusionReactor();
				if ( fusionReactorGenerator.isProviderAvailable() ) {
					return fusionReactorGenerator;
				}
			} catch ( any e ) {
				// A FusionReactor that cannot be probed is no FusionReactor: try the recorder
			}

			var luceeCoverageGenerator = new data.CoverageGeneratorLuceeCoverage();
			if ( luceeCoverageGenerator.isProviderAvailable() ) {
				return luceeCoverageGenerator;
			}
		}

		return new data.CoverageGeneratorFusionReactor();
	}

	/**
	 * Build the CoverageReporter which merges the batches of a batched run. Without a batchId it merges and saves nothing.
	 *
	 * Its data goes to the temp directory, in a folder per pathToCapture and batchId: it has to outlive the request, and
	 * the code browser deletes its output folder. The batchId can come from a URL, so only its hash is part of the path.
	 */
	private component function loadCoverageReporter(){
		var opts    = getCoverageOptions();
		var dataDir = getTempDirectory() & "/testbox-coverage/" & hash( opts.pathToCapture & "|" & opts.batchId ) & "/";

		return new CoverageReporter( {
			outputDir  : normalizeSlashes( dataDir ),
			isBatched  : opts.isBatched && len( opts.batchId ) > 0,
			cleanAfter : opts.cleanAfter
		} );
	}

}
