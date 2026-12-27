/**
 * ********************************************************************************
 * Copyright Ortus Solutions, Corp
 * www.ortussolutions.com
 * ********************************************************************************
 * I am the ABSTRACT base class for collecting code coverage data for a directory
 * of files and generating a query of data that can be consumed by the different
 * reporting interfaces.
 *
 * Concrete providers subclass me and implement:
 *   - isProviderAvailable() : whether this engine can capture coverage
 *   - beginCapture()/endCapture() : start/stop + reset capture
 *   - getLineMetricsMap()   : per-line hit counts for a single file
 *   - compileAndLoad()      : force-load a file so the engine records metrics
 *
 * Everything a provider needs to tell us is a plain struct keyed by 1-based line
 * number -> run count. That keeps the query-building identical for every provider.
 */
component accessors=true {

	/**
	 * Constructor
	 */
	function init(){
		variables.CR   = chr( 13 );
		variables.LF   = chr( 10 );
		variables.CRLF = CR & LF;

		// for file globbing
		variables.pathPatternMatcher = new testbox.system.modules.globber.models.PathPatternMatcher();

		return this;
	}

	/**
	 * Configure the main data collection class.
	 *
	 * @return true if enabled, false if disabled
	 */
	boolean function configure(){
		return isProviderAvailable();
	}

	/**
	 * The name of what measured the run, shown by the reports. Empty to show none.
	 */
	string function getProviderName(){
		return "";
	}

	/**
	 * Implement me: is this provider able to capture coverage on the current engine?
	 *
	 * @return true if available, false if not
	 */
	boolean function isProviderAvailable(){
		return false;
	}

	/**
	 * Implement me: reset the system for a new test.  Turns on line coverage and
	 * resets in-memory statistics.
	 */
	CoverageGenerator function beginCapture(){
		return this;
	}

	/**
	 * Implement me: end the capture of data.  Clears up memory and optionally turns
	 * off line profiling.
	 *
	 * @leaveLineProfilingOn Set to true to leave line profiling enabled on the server
	 */
	CoverageGenerator function endCapture( leaveLineProfilingOn = false ){
		return this;
	}

	/**
	 * Implement me: return per-line coverage for a single file.
	 *
	 * The returned struct must be keyed by 1-based line number, where each value is
	 * the NUMBER of times that line ran (0 or more).
	 *
	 * @filePath the absolute path to the file to gather coverage for
	 *
	 * @return struct of lineNum -> count
	 */
	struct function getLineMetricsMap( required string filePath ){
		return {};
	}

	/**
	 * Implement me (optional): force a file to be compiled and loaded so the engine
	 * records coverage metrics for it even though it never ran.  A no-op by default.
	 *
	 * @filePath the absolute path to the file to compile and load
	 */
	void function compileAndLoad( required string filePath ){
		// default no-op
	}

	/**
	 * Log and throw when the engine cannot compile a file during coverage capture.
	 *
	 * @filePath the absolute path of the file that failed to compile
	 * @error    the native error raised by the engine's compiler
	 */
	void function throwCompileFailure( required string filePath, required any error ){
		var message = "Error getting TestBox Code Coverage for file: [#arguments.filePath#] -- #arguments.error.message#";

		writeLog(
			type = "error",
			text = message,
			file = "testbox.log"
		);

		throw( type = "coverage.failureToCompile", message = message );
	}

	/**
	 * Implement me (optional): does this file contain ANY executable code?
	 *
	 * A file with no executable code at all (for example a template or class that holds
	 * nothing but comments) can never be "covered", so it must NOT be counted against
	 * itself or it reports a misleading 0% coverage. Providers that CAN tell the
	 * difference between "this file has no executable lines" and "we simply could not
	 * capture metrics for this file" override me and return false for such files, which
	 * leaves the file with zero executable lines and therefore a 100% coverage figure.
	 *
	 * I am only ever consulted for a file that produced NO metrics even after
	 * {@link #compileAndLoad()}, so a provider must be able to answer reliably at that
	 * point. Providers that cannot make the distinction return true (the default), which
	 * preserves the legacy behavior of counting every line of an un-instrumented file
	 * against it.
	 *
	 * @filePath the absolute path to the file to inspect
	 *
	 * @return true if the file has at least one executable line, false if it has none
	 */
	boolean function hasExecutableCode( required string filePath ){
		return true;
	}

	/**
	 * Implement me (optional): can this provider tell which branches of a file ran?
	 *
	 * Providers that answer true must also implement {@link #getBranchDecisions()}. The
	 * default is false: the coverage data then carries no branch figures and the reports
	 * show line coverage only.
	 *
	 * @return true if branch coverage is available, false if not
	 */
	boolean function supportsBranchCoverage(){
		return false;
	}

	/**
	 * Implement me (optional): return the decisions of a single file and how often each of
	 * their arms ran. I am only called when {@link #supportsBranchCoverage()} is true.
	 *
	 * A decision is an if, a switch, a loop or a catch. Each one is a struct of
	 * <ul>
	 *   <li><code>kind</code>: "if", "switch", "loop" or "catch"</li>
	 *   <li><code>line</code>: the 1-based line of the decision</li>
	 *   <li><code>arms</code>: an array of <code>{ label, hits, measurable }</code>. An arm that is not
	 *       measurable (an empty arm, for one) is left out of the figures.</li>
	 * </ul>
	 *
	 * @filePath the absolute path to the file to gather branch coverage for
	 *
	 * @return array of decisions
	 */
	array function getBranchDecisions( required string filePath ){
		return [];
	}

	/**
	 * What a provider could not measure, by file path: an array of { line, reason } for each file that has something. The reports
	 * show it, so that a line left out is not mistaken for a line that ran. Providers that know what they leave out override me.
	 *
	 * @return struct of filePath -> array of { line, reason }
	 */
	struct function getBranchesNotMeasured(){
		return {};
	}

	/**
	 * The lines where only some of the statements ran, by file path: an array of { line, statements, notRun } for each file that has some.
	 * A line that holds more than one statement (a one-line closure whose body never ran) counts as covered when its first statement ran;
	 * this says that part of it did not. Providers that can tell override me.
	 *
	 * @return struct of filePath -> array of { line, statements, notRun }
	 */
	struct function getPartialLines(){
		return {};
	}

	/**
	 * How the branches were analysed, for the reports to show where a figure comes from (a bug report that says "branch analysis:
	 * java, Lucee 8.0.0.310" explains why the figures differ). Keys when known: provider, analysis, lucee, version, expressions,
	 * expressionsReason, limits, offsetUnit ("utf16", or "codepoint" for a provider whose span columns count code points). An empty struct when the provider has nothing to say.
	 *
	 * @return struct
	 */
	struct function getAnalysisInfo(){
		return {};
	}

	/**
	 * Group the arms of the decisions of a file by the line of their decision.
	 *
	 * The result is an ordered struct keyed by line number, each value a struct of
	 * <code>total</code> (measurable arms), <code>covered</code> (arms that ran) and
	 * <code>arms</code>, an array of <code>{ kind, label, hits }</code> in source order, and
	 * <code>decisions</code>, the same arms kept apart per decision: <code>{ kind, reached, arms : [ { label, hits } ], spans }</code>
	 * (<code>reached</code> is -1 when the provider cannot tell). <code>spans</code> are the parts of the source a decision inside
	 * an expression tells about, each <code>{ from : { line, column }, to : { line, column }, hits }</code> (1-based columns, the end
	 * exclusive): how often that operand or result was evaluated. The code browser underlines them.
	 * Reports read their branch figures from here.
	 *
	 * @decisions the decisions of a file, see {@link #getBranchDecisions()}
	 */
	struct function groupBranchesByLine( required array decisions ){
		var branchData = structNew( "ordered" );

		for ( var decision in arguments.decisions ) {
			var line    = toString( decision.line );
			var current = {};

			for ( var arm in decision.arms ) {
				if ( !arm.measurable ) {
					continue;
				}
				if ( !structKeyExists( branchData, line ) ) {
					branchData[ line ] = { total : 0, covered : 0, arms : [], decisions : [] };
				}
				var entry = branchData[ line ];
				// One record per decision, so a line with several of them (a ternary inside an if) keeps them apart
				if ( structIsEmpty( current ) ) {
					current = {
						kind    : decision.kind,
						reached : structKeyExists( decision, "reached" ) ? decision.reached : -1,
						arms    : [],
						spans   : decision.spans ?: []
					};
					arrayAppend( entry.decisions, current );
				}
				arrayAppend( current.arms, { label : arm.label, hits : arm.hits } );
				entry.total++;
				if ( arm.hits > 0 ) {
					entry.covered++;
				}
				arrayAppend( entry.arms, { kind : decision.kind, label : arm.label, hits : arm.hits } );
			}
		}

		return branchData;
	}

	/**
	 *
	 * @pathToCapture The full path to a folder of code.  Searched recursively
	 * @whitelist     Comma-delimited list or array of file paths to include
	 * @blacklist     Comma-delimited list or array of file paths to exclude
	 *
	 * @return query of data
	 */
	query function generateData(
		required string pathToCapture,
		any whitelist = "",
		any blacklist = ""
	){
		// Convert lists to an array.
		if ( isSimpleValue( arguments.whitelist ) ) {
			arguments.whitelist = arguments.whitelist.listToArray();
		}
		if ( isSimpleValue( arguments.blacklist ) ) {
			arguments.blacklist = arguments.blacklist.listToArray();
		}

		// Get a recursive list of all CFM and CFC files in  project root.
		var fileList = directoryList(
			arguments.pathToCapture,
			true,
			"path",
			"*.cf?|*.bx?|*.bx"
		);

		// start data structure
		var qryData = queryNew(
			"filePath,relativeFilePath,filePathHash,numLines,numCoveredLines,numExecutableLines,percCoverage,lineData,compileError,numBranches,numCoveredBranches,branchData",
			"varchar,varchar,varchar,integer,integer,integer,decimal,object,varchar,integer,integer,object"
		);

		var branchesAvailable = supportsBranchCoverage();

		for ( var theFile in fileList ) {
			theFile = theFile.replace( "\", "/", "all" );

			var relativeFilePath = replaceNoCase( theFile, arguments.pathToCapture, "" );

			// Skip this file if it doesn't match our patterns
			// Pass a path relative to our root folder
			if (
				!isPathAllowed(
					relativeFilePath,
					arguments.whitelist,
					arguments.blacklist
				)
			) {
				continue;
			}

			var fileContents = fileRead( theFile );
			// Replace Windows CRLF with CR
			fileContents     = replaceNoCase( fileContents, CRLF, CR, "all" );
			// Replace lone LF with CR
			fileContents     = replaceNoCase( fileContents, LF, CR, "all" );
			// Break on CR, keeping empty lines
			var fileLines    = fileContents.listToArray( CR, true );

			// new file: theFile
			var strFiledata = {
				filePath           : theFile,
				relativeFilePath   : relativeFilePath,
				numLines           : arrayLen( fileLines ),
				numCoveredLines    : 0,
				numExecutableLines : 0,
				percCoverage       : 0,
				filePathHash       : hash( theFile ),
				// The error message when the file could not be compiled, empty otherwise
				compileError       : "",
				// Branch figures, 0 when the provider cannot tell
				numBranches        : 0,
				numCoveredBranches : 0
			};
			// Add this to query later
			var lineData = createObject( "java", "java.util.LinkedHashMap" ).init();

			var lineMetricMap = getLineMetricsMap( theFile );
			var noDataForFile = false;
			// If we don't have any metrics for this file, attempt to force the file to
			// load, then check again. If it STILL has nothing, ask the provider whether
			// the file is simply not executable: if it is executable we count every line
			// against us as a fallback, otherwise the file reports 100%.
			if ( !structCount( lineMetricMap ) ) {
				try {
					// Force the engine to compile and load the file even though it was never run.
					compileAndLoad( theFile );
					// Check for metrics again
					lineMetricMap = getLineMetricsMap( theFile );

					if ( isNull( lineMetricMap ) || !structCount( lineMetricMap ) ) {
						lineMetricMap = structNew();
						// The file still has no metrics after a forced compile. If the provider
						// can tell us the file simply has NO executable code (e.g. a template
						// that holds nothing but a comment) then we leave the file with zero
						// executable lines so it reports 100% instead of a bogus 0%.
						noDataForFile = hasExecutableCode( theFile );
					}
				} catch ( "coverage.failureToCompile" e ) {
					// Can't compile it, so we can't know its executable lines: count them all
					// against the file (0%) and keep the error for the report.
					lineMetricMap            = structNew();
					noDataForFile            = true;
					strFiledata.compileError = e.message;
				}
			}
			var currentLineNum  = 0;
			var previousLineRan = 0;
			// Hoist the "do we have any metrics for this file" test out of the per-line
			// loop. structCount() on the provider's map is a dynamic call; asking it
			// once per source line (per file) is needless overhead on large captures.
			var hasMetrics      = structCount( lineMetricMap ) > 0;

			for ( var line in fileLines ) {
				currentLineNum++;
				// One int conversion per line, reused by the existence check and the read.
				var lineNumber = javacast( "int", currentLineNum );
				if ( hasMetrics && structKeyExists( lineMetricMap, lineNumber ) ) {
					var covered  = lineMetricMap[ lineNumber ];
					var previous = previousLineRan;

					// Let the provider apply engine-specific bug-for-bug workarounds
					// (e.g. FR's flaky closing-`}` / closing-CF-tag detection). The base
					// does no normalization; providers override normalizeLineCovered().
					covered = normalizeLineCovered(
						line,
						covered,
						theFile,
						currentLineNum,
						previous
					);

					// A null return means the provider wants to EXCLUDE this line
					// entirely (not counted as executable).
					if ( isNull( covered ) ) {
						continue;
					}

					lineData[ currentLineNum ] = covered;

					strFiledata.numExecutableLines++;
					if ( covered ) {
						strFiledata.numCoveredLines++;
					}
					var previousLineRan = covered;
				} else if ( noDataForFile ) {
					// As a hack, if there is no data for this file, just count every line against us.
					strFiledata.numExecutableLines++;
				}
			}

			// Branch coverage, when the provider has it. A file that did not compile has no branches to report.
			var branchData = structNew( "ordered" );
			if ( branchesAvailable && !noDataForFile && !len( strFiledata.compileError ) ) {
				branchData = groupBranchesByLine( getBranchDecisions( theFile ) );
				for ( var branchLine in branchData ) {
					strFiledata.numBranches += branchData[ branchLine ].total;
					strFiledata.numCoveredBranches += branchData[ branchLine ].covered;
					// The reports attach branches to lines, so a line that holds a decision is one of the lines
					if ( !structKeyExists( lineData, javacast( "int", branchLine ) ) ) {
						var ran                                   = branchData[ branchLine ].covered > 0 ? 1 : 0;
						lineData[ javacast( "int", branchLine ) ] = ran;
						strFiledata.numExecutableLines++;
						strFiledata.numCoveredLines += ran;
					}
				}
			}

			if ( len( strFiledata.compileError ) ) {
				// A file we could not compile is never covered, even when it has no lines to count
				strFiledata.percCoverage = 0;
			} else if ( strFiledata.numExecutableLines ) {
				strFiledata.percCoverage = strFiledata.numCoveredLines / strFiledata.numExecutableLines;
			} else {
				// If there's no executable lines in the file, show it as 100% even though we can't divide by zero
				strFiledata.percCoverage = 1;
			}
			queryAddRow( qryData, strFiledata );
			qryData[ "lineData" ][ qryData.recordCount ]   = lineData;
			qryData[ "branchData" ][ qryData.recordCount ] = branchData;
		}

		// Return the data
		return qryData;
	}

	/**
	 * Provider hook: normalize a single line's covered state to work around
	 * engine-specific reporting bugs (e.g. FusionReactor on CF engines has flaky
	 * closing-tag/brace/paren detection). The base applies NO normalization — it
	 * returns the covered value unchanged. Providers override this to apply their
	 * own bug-for-bug workarounds.
	 * <p>
	 * Providers may indicate that a line should be EXCLUDED entirely from coverage
	 * (not counted as executable) by returning {@code null}.
	 *
	 * @line            the raw source text of the current line
	 * @covered         the covered value (0/1) already pulled from the provider's metrics
	 * @theFile         the absolute path of the file being processed
	 * @lineNum         the 1-based line number
	 * @previousLineRan whether the previous line was counted as covered (0/1)
	 *
	 * @return the (possibly adjusted) covered value, or null to exclude the line
	 */
	function normalizeLineCovered(
		line,
		covered,
		theFile,
		lineNum,
		previousLineRan
	){
		return covered;
	}

	/**
	 * Determines if a path is valid given the whitelist and black list.  White and black lists
	 * use standard file globbing patterns.
	 *
	 * @path      The relative path to check.
	 * @whitelist paths to allow
	 * @blacklist paths to exclude
	 */
	function isPathAllowed(
		required string path,
		required array whitelist,
		required array blacklist
	){
		// Check whitelist
		if (
			arrayLen( arguments.whitelist ) && !pathPatternMatcher.matchPatterns(
				arguments.whitelist,
				arguments.path
			)
		) {
			return false;
		}
		// Check blacklist
		if (
			arrayLen( arguments.blacklist ) && pathPatternMatcher.matchPatterns(
				arguments.blacklist,
				arguments.path
			)
		) {
			return false;
		}

		// We passed all the checks
		return true;
	}

}
