/**
 * ********************************************************************************
 * Copyright Ortus Solutions, Corp
 * www.ortussolutions.com
 * ********************************************************************************
 * I am the Lucee coverage provider for the lucee-coverage line recorder
 * (https://github.com/xdecock/lucee-coverage), an alternative to FusionReactor on Lucee.
 * The recorder counts the statements Lucee runs; I ask it for the lines of each compiled
 * page. All query-building and path filtering lives in my {@link CoverageGenerator} base class.
 *
 * Requirements: the recorder is loaded in the server, either as the jar started with
 * {@code -javaagent:lucee-coverage-agent.jar} or as the OSGi bundle configured as Lucee's execution log,
 * and the pages are compiled after that, so a page compiled before has no metrics.
 * The agent takes an optional filter, {@code -javaagent:lucee-coverage-agent.jar=include=/path/to/src,exclude=/path/to/vendor},
 * so that only the code under test is instrumented. Without the analysis below, the lines come from
 * {@code Coverage.fileHits( path ).lines}: use lucee-coverage 2.0.0 or later.
 *
 * I also report branch coverage (which arm of every if, else if, switch, loop and catch ran, and of the and, or, ternary and
 * elvis operators when the agent is started with {@code =expressions}) by asking the lucee-coverage analysis, the CFML
 * component {@code Coverage.cfc} of lucee-coverage: map its {@code cfml} folder as {@code /luceecoverage} (for example
 * {@code this.mappings[ "/luceecoverage" ] = "/path/to/lucee-coverage/cfml"} in your Application.cfc). Without that mapping you get
 * line coverage only, and the reports say so. What the analysis could not measure is kept in {@link #getBranchesNotMeasured()}.
 *
 * Select me with the coverage option {@code generator}: "testbox.system.coverage.data.CoverageGeneratorLuceeCoverage".
 */
component extends="CoverageGenerator" accessors=true {

	/**
	 * Constructor
	 */
	function init(){
		super.init();
		variables.stoppedForReport = false;
		variables.sawInstrumented  = false;
		variables.warnedRefusals   = {};
		variables.analyser         = "";
		variables.capabilities     = {};
		variables.notMeasured      = {};
		variables.partial          = {};
		variables.refused          = {};
		return this;
	}

	string function getProviderName(){
		return "lucee-coverage";
	}

	/**
	 * Whether we run on Lucee and the recorder is loaded.
	 *
	 * @return true if the recorder is available, false if not
	 */
	boolean function isProviderAvailable(){
		if ( !server.keyExists( "lucee" ) ) {
			return false;
		}

		try {
			variables.recorder = createObject( "java", "io.github.xdecock.luceecoverage.Coverage" );
		} catch ( any e ) {
			return false;
		}

		variables.templateCompiler = new TemplateCompiler_Lucee();
		variables.PageSourceImpl   = createObject( "java", "lucee.runtime.PageSourceImpl" );
		return true;
	}

	/**
	 * Branch coverage comes from the lucee-coverage analysis, found through the luceecoverage mapping.
	 *
	 * @return true if that analysis is there and can measure branches
	 */
	boolean function supportsBranchCoverage(){
		return isObject( variables.analyser ) && ( variables.capabilities.branches ?: false );
	}

	/**
	 * The lines of a file from the lucee-coverage analysis: line number (an int, as the base class reads them) -> hits.
	 * A page that does not compile has no lines here, and is reported as not measured.
	 */
	private struct function analysedLines( required string filePath ){
		var result = createObject( "java", "java.util.LinkedHashMap" ).init();
		try {
			var lines = variables.analyser.lines( arguments.filePath );
		} catch ( "lucee.coverage.page" e ) {
			return refusedLines( arguments.filePath );
		}
		for ( var line in structKeyArray( lines ).sort( "numeric" ) ) {
			result[ javacast( "int", line ) ] = javacast( "int", lines[ line ] );
		}
		if ( !structIsEmpty( result ) ) {
			variables.sawInstrumented = true;
		}
		variables.notMeasured[ arguments.filePath ] = variables.analyser.getBranchesNotMeasured(
			arguments.filePath
		);
		if ( variables.capabilities.partialLines ?: false ) {
			var partial = variables.analyser.partialLines( arguments.filePath );
			if ( arrayLen( partial ) ) {
				variables.partial[ arguments.filePath ] = partial;
			}
		}
		return result;
	}

	/**
	 * The analysis has no lines for a page: it refuses one outside of the folder it was given (Lucee lists a linked folder by
	 * its real path), and some builds refuse every page of a folder right under the root. A page the engine loads all the same
	 * gets the lines of the recorder, and no branch figures. Otherwise the file is reported as not measured, with the reason of
	 * the analysis.
	 */
	private struct function refusedLines( required string filePath ){
		var reasons = fileNotMeasured( arguments.filePath );
		var lines   = createObject( "java", "java.util.LinkedHashMap" ).init();
		// The figures of a source that changed since it ran are not to be replaced
		if ( reasons[ 1 ].reason != "stale-source" ) {
			lines = loadedLines( arguments.filePath );
		}
		if ( !structIsEmpty( lines ) ) {
			variables.refused[ arguments.filePath ] = true;
			reasons                                 = [ { "line" : 1, "reason" : "analysis-refused" } ];
		}
		variables.notMeasured[ arguments.filePath ] = reasons;
		return lines;
	}

	/**
	 * Load a page and ask the recorder for its lines. None for a page that does not compile: compileAndLoad() reports why.
	 */
	private struct function loadedLines( required string filePath ){
		var jFile = createObject( "java", "java.io.File" ).init( arguments.filePath );
		var pc    = getPageContext();
		try {
			variables.PageSourceImpl
				.best( pc.getPageSources( variables.templateCompiler.makePathRelative( arguments.filePath ) ) )
				.loadPage( pc, false );
		} catch ( any e ) {
			return {};
		}

		return recordedLines( jFile.getCanonicalPath() );
	}

	/**
	 * Asked for a file that still has no lines after it was compiled. It has nothing to cover when the analysis says so (an
	 * interface, an empty component), and it is left out of the figures when the analysis could not read it, or its source
	 * changed. A page that records nothing although it has statements keeps counting as never run.
	 */
	boolean function hasExecutableCode( required string filePath ){
		if ( !isObject( variables.analyser ) ) {
			// The analysis tells these apart by itself, the recorder alone does not
			if ( declaresOnly( arguments.filePath ) ) {
				return false;
			}
			var hits = recorderHits(
				createObject( "java", "java.io.File" ).init( arguments.filePath ).getCanonicalPath()
			);
			return !( isStruct( hits ) && structKeyExists( hits, "lines" ) && ( hits.instrumented ?: false ) );
		}
		for ( var entry in variables.notMeasured[ arguments.filePath ] ?: [] ) {
			if ( listFindNoCase( "not-instrumented,analysis-failed,compile-error", entry.reason ) ) {
				return true;
			}
		}
		return false;
	}

	/**
	 * Is this an interface, or a component with nothing in it but functions that do nothing? The recorder cannot tell: it
	 * answers for them as it does for a page compiled before it was started, with nothing instrumented. So the source is
	 * read. A source this does not recognise counts as never run.
	 */
	private boolean function declaresOnly( required string filePath ){
		if ( !fileExists( arguments.filePath ) ) {
			return false;
		}
		// The CFML compiler would read a tag or a tag comment written as such in a string
		var tagStart = chr( 60 );
		var lineFeed = chr( 10 );
		var comments = tagStart & "!-{3}.*?-{3}>|/\*.*?\*/|//[^#lineFeed#]*";
		// Without its comments and strings, found in one pass so that neither is read inside the other
		var source   = reReplace(
			fileRead( arguments.filePath ),
			comments & "|""[^""]*""|'[^']*'",
			" ",
			"all"
		).trim();

		if ( reFindNoCase( "^(interface\b|#tagStart#cfinterface\b)", source ) ) {
			return true;
		}
		if ( reFindNoCase( "^#tagStart#cfcomponent\b[^>]*>\s*#tagStart#/cfcomponent>$", source ) ) {
			return true;
		}
		if ( !reFindNoCase( "^((abstract|final)\s+)?component\b[^{}]*\{.*\}$", source ) ) {
			return false;
		}

		// What is left of the body once the functions that do nothing are gone
		var body = reReplace( source, "^[^{}]*\{|\}$", "", "all" );
		body     = reReplaceNoCase(
			body,
			"((public|private|remote|package|static|final|abstract)\s+)*([\w.\[\]]+\s+)?function\s+\w+\s*\([^(){}]*\)[^{};()]*(\{\s*\}|;)",
			"",
			"all"
		);
		return !len( trim( body ) );
	}

	/**
	 * Clear what was recorded and start recording.
	 */
	CoverageGenerator function beginCapture(){
		variables.recorder.start();
		return this;
	}

	/**
	 * Stop recording unless asked to leave it on. Once a report was built, leaving it on starts a new recording.
	 *
	 * @leaveLineProfilingOn Set to true to leave recording on
	 */
	CoverageGenerator function endCapture( leaveLineProfilingOn = false ){
		if ( !leaveLineProfilingOn ) {
			variables.recorder.stop();
		} else if ( variables.stoppedForReport ) {
			// The report stopped the recording, and the recorder can only start again from nothing
			variables.recorder.start();
			variables.stoppedForReport = false;
		}
		return this;
	}

	/**
	 * Stop recording first, so that loading the pages below is not recorded, then build the data.
	 */
	query function generateData(
		required string pathToCapture,
		any whitelist = "",
		any blacklist = ""
	){
		variables.recorder.stop();
		variables.stoppedForReport = true;
		variables.sawInstrumented  = false;
		variables.warnedRefusals   = {};

		variables.capabilities = {};
		variables.analyser     = createAnalyser( arguments.pathToCapture );
		variables.notMeasured  = {};
		variables.partial      = {};
		variables.refused      = {};

		var data = super.generateData( argumentCollection = arguments );

		// A bundle that is not the execution log answers like this for every file: all of them would show as never run
		if ( data.recordCount && !variables.sawInstrumented ) {
			warn(
				"lucee-coverage measured none of the #data.recordCount# files. Is its bundle configured as Lucee's execution log, and do the agent's include and exclude cover #arguments.pathToCapture#?"
			);
		}
		return data;
	}

	/**
	 * What could not be measured, by file path: an array of { line, reason } (see the lucee-coverage contract, getBranchesNotMeasured()).
	 * Filled while the data is generated, empty when the lucee-coverage analysis is not in use.
	 */
	struct function getBranchesNotMeasured(){
		return variables.notMeasured ?: {};
	}

	/**
	 * The lines where only some of the statements ran, by file path, from the lucee-coverage analysis (an agent that predates
	 * partialLines() has none). Filled while the data is generated.
	 */
	struct function getPartialLines(){
		return variables.partial ?: {};
	}

	/**
	 * Where the branch figures come from: the analysis that ran and the engine it ran on, from the lucee-coverage capabilities().
	 * Without that analysis there are line figures only, and it says why.
	 */
	struct function getAnalysisInfo(){
		var info = {
			"provider"          : "lucee-coverage",
			"analysis"          : "none",
			"lucee"             : server.lucee.version,
			"version"           : "",
			"branches"          : false,
			"expressions"       : false,
			"expressionsReason" : variables.analyserFailure ?: "analysis-not-mapped",
			"limits"            : []
		};
		if ( isObject( variables.analyser ) ) {
			var caps               = variables.capabilities;
			info.branches          = true;
			info.analysis          = caps.analysis ?: "cfml";
			info.lucee             = caps.lucee ?: info.lucee;
			info.version           = caps.version ?: "";
			info.expressions       = caps.expressions ?: false;
			info.expressionsReason = caps.expressionsReason ?: "";
			info.limits            = caps.limits ?: [];
			info.offsetUnit        = caps.offsetUnit ?: "utf16";
			// What the report may say about the figures: each key only when the analysis states it
			for (
				var key in [
					"exactCounts",
					"pseudoConstructorLogged",
					"partialLines",
					"spans",
					"recorder"
				]
			) {
				if ( structKeyExists( caps, key ) ) {
					info[ key ] = caps[ key ];
				}
			}
			info.quirks = caps.quirks ?: [];
		}
		return info;
	}

	/**
	 * The lucee-coverage analysis (luceecoverage.Coverage), when its CFML is reachable through the "luceecoverage" mapping: it answers
	 * lines(), branches() and getBranchesNotMeasured() for one file, expressions included. An empty string when it is not there: this provider then
	 * has line figures only.
	 *
	 * The page is found through a virtual path of the captured folder, the one the code was run through (a path that went through
	 * another mapping would be another page class, with no hits).
	 *
	 * @pathToCapture the folder TestBox captures
	 */
	private any function createAnalyser( required string pathToCapture ){
		variables.analyserFailure = "analysis-not-mapped";
		if ( !fileExists( expandPath( "/luceecoverage/Coverage.cfc" ) ) ) {
			return "";
		}
		try {
			var folder = reReplace(
				replace( arguments.pathToCapture, "\", "/", "all" ),
				"/+$",
				""
			);
			var virtual  = variables.templateCompiler.makePathRelative( folder & "/x.cfm" );
			// "/testbox/system/x.cfm" -> "/testbox/system"
			var mapping  = reReplace( virtual, "/[^/]+$", "" );
			var sources  = sourceFolder( folder );
			var analyser = createObject( "component", "luceecoverage.Coverage" ).init(
				root    = sources.root,
				mapping = mapping,
				source  = sources.source
			);
			var caps = analyser.capabilities();
			if ( !caps.branches ) {
				variables.analyserFailure = len( caps.expressionsReason ?: "" ) ? caps.expressionsReason : "analysis-cannot-measure";
				return "";
			}
			variables.capabilities = caps;
			return analyser;
		} catch ( any e ) {
			variables.analyserFailure = "the lucee-coverage analysis failed: " & e.message;
			return "";
		}
	}

	/**
	 * The captured folder as the analysis wants it: its parent and its name, with symbolic links resolved first, since the
	 * analysis resolves the files it is asked about.
	 */
	private struct function sourceFolder( required string folder ){
		var file = createObject( "java", "java.io.File" ).init( arguments.folder ).getCanonicalFile();
		return {
			"root"   : replace( file.getParent(), "\", "/", "all" ) & "/",
			"source" : file.getName()
		};
	}

	/**
	 * Return per-line coverage for a single file, keyed by 1-based line number: every
	 * executable line of the compiled page, 0 for one that never ran.
	 *
	 * @filePath the absolute path to the file to gather coverage for
	 *
	 * @return struct of lineNum -> count
	 */
	struct function getLineMetricsMap( required string filePath ){
		if ( isObject( variables.analyser ) ) {
			return analysedLines( arguments.filePath );
		}
		return loadedLines( arguments.filePath );
	}

	/**
	 * The lines of a loaded page from the recorder itself: line number (an int) -> hits, the engine's own rule for a line.
	 * The recorder answers them in {@code fileHits( path ).lines} (plain data, the page lookup is inside it). A recorder that
	 * has no such key, or no fileHits() at all, is too old: it gives no lines.
	 *
	 * @canonicalPath the canonical absolute path of the file
	 */
	private struct function recordedLines( required string canonicalPath ){
		var result = createObject( "java", "java.util.LinkedHashMap" ).init();
		var hits   = recorderHits( arguments.canonicalPath );
		if ( isStruct( hits ) && structKeyExists( hits, "lines" ) ) {
			if ( hits.instrumented ?: false ) {
				variables.sawInstrumented = true;
			}
			var lines = hits.lines;
			for ( var line in structKeyArray( lines ).sort( "numeric" ) ) {
				result[ javacast( "int", line ) ] = javacast( "int", lines[ line ] );
			}
		}
		return result;
	}

	/**
	 * What the recorder holds for a file, an empty string when it cannot say.
	 */
	private any function recorderHits( required string canonicalPath ){
		try {
			return variables.recorder.fileHits( arguments.canonicalPath );
		} catch ( any e ) {
			// The file will count as never run, so say why
			if ( !structKeyExists( variables.warnedRefusals, arguments.canonicalPath ) ) {
				variables.warnedRefusals[ arguments.canonicalPath ] = true;
				warn( "lucee-coverage gives no figures for #arguments.canonicalPath#: #e.message#" );
			}
			return "";
		}
	}

	/**
	 * Why a file the analysis has no lines for is left out: what the analysis says (a changed source is "stale-source"), or
	 * "page-unavailable" for an agent that says nothing. Line 1 stands for the whole file, as in the contract.
	 *
	 * @filePath the absolute path of the file
	 */
	private array function fileNotMeasured( required string filePath ){
		try {
			var reasons = variables.analyser.getBranchesNotMeasured( arguments.filePath );
			if ( arrayLen( reasons ) ) {
				return reasons;
			}
		} catch ( any e ) {
			// An analysis that cannot answer for this file gives the generic reason below
		}
		return [ { "line" : 1, "reason" : "page-unavailable" } ];
	}

	/**
	 * Which arms of the decisions of a file ran, from the lucee-coverage analysis (statements, and expressions when the agent counts
	 * them). Without that analysis there are no branch figures, only lines.
	 *
	 * @filePath the absolute path to the file to gather branch coverage for
	 *
	 * @return array of decisions, see CoverageGenerator.getBranchDecisions()
	 */
	array function getBranchDecisions( required string filePath ){
		return isObject( variables.analyser ) && !structKeyExists( variables.refused, arguments.filePath )
		 ? variables.analyser.branches( arguments.filePath )
		 : [];
	}

	/**
	 * Something that makes the figures wrong or partial.
	 */
	private void function warn( required string message ){
		writeLog(
			text = arguments.message,
			type = "warning",
			file = "testbox"
		);
	}

	/**
	 * Load the page, so that a file that never ran still reports its executable lines.
	 * A file that does not compile is reported through "coverage.failureToCompile".
	 *
	 * @filePath the absolute path to the file to compile and load
	 */
	void function compileAndLoad( required string filePath ){
		try {
			variables.templateCompiler.compileAndLoad( arguments.filePath );
		} catch ( any e ) {
			throwCompileFailure( arguments.filePath, e );
		}
	}

}
