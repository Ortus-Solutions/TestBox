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
 * so that only the code under test is instrumented. The lines come from {@code Coverage.fileHits( path ).lines}: use
 * lucee-coverage 2.0.0 or later.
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
	 * Asked for a file that still has no lines after it was compiled. It has nothing to cover only when the recorder
	 * instrumented its page and found no line in it (an interface, an empty component). Anything else counts as never run.
	 */
	boolean function hasExecutableCode( required string filePath ){
		if ( declaresOnly( arguments.filePath ) ) {
			return false;
		}
		var hits = recorderHits(
			createObject( "java", "java.io.File" ).init( arguments.filePath ).getCanonicalPath()
		);
		return !( isStruct( hits ) && structKeyExists( hits, "lines" ) && ( hits.instrumented ?: false ) );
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
	 * Return per-line coverage for a single file, keyed by 1-based line number: every
	 * executable line of the compiled page, 0 for one that never ran.
	 *
	 * @filePath the absolute path to the file to gather coverage for
	 *
	 * @return struct of lineNum -> count
	 */
	struct function getLineMetricsMap( required string filePath ){
		var jFile = createObject( "java", "java.io.File" ).init( arguments.filePath );
		var pc    = getPageContext();
		try {
			variables.PageSourceImpl
				.best( pc.getPageSources( variables.templateCompiler.makePathRelative( arguments.filePath ) ) )
				.loadPage( pc, false );
		} catch ( any e ) {
			// A page that does not compile has no metrics: compileAndLoad() reports why
			return {};
		}

		return recordedLines( jFile.getCanonicalPath() );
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
