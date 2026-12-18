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
 * so that only the code under test is instrumented. Tested with lucee-coverage 1.1.1 (use 1.1.1 or later on Lucee 7, 1.1.0 cannot read some of its page classes).
 *
 * Select me with the coverage option {@code generator}: "testbox.system.coverage.data.CoverageGeneratorLuceeCoverage".
 */
component extends="CoverageGenerator" accessors=true {

	/**
	 * Constructor
	 */
	function init(){
		super.init();
		return this;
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
	 * Clear what was recorded and start recording.
	 */
	CoverageGenerator function beginCapture(){
		variables.recorder.start();
		return this;
	}

	/**
	 * Stop recording unless asked to leave it on.
	 *
	 * @leaveLineProfilingOn Set to true to leave recording on
	 */
	CoverageGenerator function endCapture( leaveLineProfilingOn = false ){
		if ( !leaveLineProfilingOn ) {
			variables.recorder.stop();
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
		return super.generateData( argumentCollection = arguments );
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
		var page  = "";
		try {
			page = variables.PageSourceImpl
				.best( pc.getPageSources( variables.templateCompiler.makePathRelative( arguments.filePath ) ) )
				.loadPage( pc, false );
		} catch ( any e ) {
			// A page that does not compile has no metrics: compileAndLoad() reports why
			return {};
		}

		var result = createObject( "java", "java.util.LinkedHashMap" ).init();
		for (
			var entry in variables.recorder
				.lineHits(
					page.getClass(),
					jFile.getCanonicalPath(),
					javacast( "int", getScriptOffsetShift() )
				)
				.entrySet()
		) {
			result[ javacast( "int", entry.getKey() ) ] = javacast( "int", entry.getValue() );
		}
		return result;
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

	/**
	 * Lucee 5 and 6.0/6.1 count the offsets of a script component 10 characters too
	 * far (the length of an internal script tag wrapper); 6.2 and later are exact.
	 */
	private numeric function getScriptOffsetShift(){
		var version = server.lucee.version.listToArray( "." );
		var major   = val( version[ 1 ] );
		var minor   = arrayLen( version ) > 1 ? val( version[ 2 ] ) : 0;
		return ( major < 6 || ( major == 6 && minor < 2 ) ) ? 10 : 0;
	}

}
