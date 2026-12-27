/**
 * ********************************************************************************
 * Copyright Ortus Solutions, Corp
 * www.ortussolutions.com
 * ********************************************************************************
 * I turn a query of coverage data into stats
 */
component accessors="true" {

	/**
	 * Specify a struct of options for the code coverage report.
	 * Most importantly, the outputDir where we can find the .json report file.
	 */
	property name="reportOptions" type="struct";

	/**
	 * Full path to the .json report file.
	 */
	property name="CoverageReportFile" type="string";

	public component function init( struct reportOptions = {} ){
		setReportOptions( setDefaultOptions( arguments.reportOptions ) );
		setCoverageReportFile( getReportOptions().outputDir & "coverageReport.json" );
		return this;
	}

	/**
	 * Set up the coverage report - wipes any old coverage report.json file.
	 *
	 * You'll want to run this from a testbox "Batch Runner" -
	 * i.e. a testbox runner which fires _separate requests_ to execute all Testbox specs sequentially.
	 *
	 * This helps avoid out-of-memory errors with especially large code bases and/or test bundles.
	 */
	public function beginCoverageReport(){
		/**
		 * Ensure the coverage report is wiped clean.
		 */
		if ( fileExists( getCoverageReportFile() ) ) {
			fileDelete( getCoverageReportFile() );
		}
	}

	/**
	 * Finish collecting coverage stats: after the last batch ({@code cleanAfter}), delete the saved data of the run.
	 * The folder of the data goes too when nothing else is in it.
	 */
	public function endCoverageReport(){
		if ( !isLastBatch() ) {
			return;
		}

		beginCoverageReport();

		var outputDir = getReportOptions().outputDir;
		if ( len( outputDir ) && directoryExists( outputDir ) && !arrayLen( directoryList( outputDir ) ) ) {
			directoryDelete( outputDir );
		}
	}

	/**
	 * Whether this is the last batch of a batched run, whose data is deleted rather than saved
	 */
	private boolean function isLastBatch(){
		return getReportOptions().isBatched && getReportOptions().cleanAfter;
	}

	/**
	 * Begin processing coverage data IF batching enabled.
	 *
	 * @coverageQuery The result from CoverageGenerator's generateData() method.
	 *
	 * @return an aggregated, FULL report of all test coverage data accumulated to this point.
	 */
	public any function processCoverageReport( required any coverageQuery ){
		return !getReportOptions().isBatched
		 ? arguments.coverageQuery
		 : aggregateCoverageData( arguments.coverageQuery );
	}

	/**
	 * TESTBOX multi-step coverage report.
	 *
	 * Each test run coverage report is saved to a JSON file at conclusion.
	 * That JSON file is merged into the existing
	 *
	 * @coverageQuery The result from CoverageGenerator's generateData() method.
	 *
	 * @return an aggregated, FULL report of all test coverage data accumulated to this point.
	 */
	private function aggregateCoverageData( required any coverageQuery ){
		if ( !fileExists( getCoverageReportFile() ) ) {
			/**
			 * If no previous coverage data exists, we simply export the current coverage query to a struct
			 * and save as json for future test runs to consume.
			 */
			writeJSONReport( arguments.coverageQuery );
			return arguments.coverageQuery;
		}

		var totalCoverage = queryNew(
			"filePath,relativeFilePath,filePathHash,numLines,numCoveredLines,numExecutableLines,percCoverage,lineData,compileError,numBranches,numCoveredBranches,branchData",
			"varchar,varchar,varchar,integer,integer,integer,decimal,object,varchar,integer,integer,object"
		);
		var previousCoverage = readCoverageFromReportFile();
		var previousRows     = {};
		for ( var i = 1; i <= previousCoverage.recordCount; i++ ) {
			previousRows[ previousCoverage.relativeFilePath[ i ] ] = i;
		}

		var currentFiles = {};
		for ( var row in arguments.coverageQuery ) {
			currentFiles[ row.relativeFilePath ] = true;
			if ( structKeyExists( previousRows, row.relativeFilePath ) ) {
				mergeRow( queryGetRow( previousCoverage, previousRows[ row.relativeFilePath ] ), row );
			}
			addRow( totalCoverage, row );
		}

		// The files this batch did not measure (another whitelist, for example), unless they are gone since
		for ( var previousRow in previousCoverage ) {
			if (
				!structKeyExists( currentFiles, previousRow.relativeFilePath ) && fileExists(
					previousRow.filePath
				)
			) {
				addRow( totalCoverage, previousRow );
			}
		}

		/**
		 * After combining the previous coverage report with the current coverage query data,
		 * we save it as JSON to aggregate with the next test run.
		 */
		writeJSONReport( totalCoverage );

		return totalCoverage;
	}

	/**
	 * Add the lines and branches of an earlier batch to the row of the current one, and count them again
	 *
	 * @previous The row of the file in the earlier batches
	 * @current  The row of the file in the current batch, which is changed
	 */
	private void function mergeRow( required struct previous, required struct current ){
		var lineData = mergeLineData( arguments.previous.lineData, arguments.current.lineData );

		arguments.current.lineData        = lineData;
		arguments.current.numCoveredLines = 0;
		for ( var line in lineData ) {
			if ( lineData[ line ] > 0 ) {
				arguments.current.numCoveredLines++;
			}
		}
		// Without any line data, the provider's count of the lines it could not measure stands
		if ( structCount( lineData ) ) {
			arguments.current.numExecutableLines = structCount( lineData );
		}

		if ( len( arguments.current.compileError ?: "" ) ) {
			arguments.current.percCoverage = 0;
		} else if ( arguments.current.numExecutableLines > 0 ) {
			arguments.current.percCoverage = arguments.current.numCoveredLines / arguments.current.numExecutableLines;
		} else {
			arguments.current.percCoverage = 1;
		}

		var branchData                       = mergeBranchData( branchDataOf( arguments.previous ), branchDataOf( arguments.current ) );
		arguments.current.branchData         = branchData;
		arguments.current.numBranches        = 0;
		arguments.current.numCoveredBranches = 0;
		for ( var branchLine in branchData ) {
			arguments.current.numBranches += branchData[ branchLine ].total;
			arguments.current.numCoveredBranches += branchData[ branchLine ].covered;
		}
	}

	/**
	 * The lines of both batches in line order, each with the sum of its hits
	 */
	private struct function mergeLineData( required any previous, required any current ){
		var hits = {};
		for ( var lineData in [ arguments.previous, arguments.current ] ) {
			for ( var line in lineData ) {
				var lineNumber = val( line );
				// Not the elvis operator: Adobe takes a 0 for empty
				if ( !structKeyExists( hits, lineNumber ) ) {
					hits[ lineNumber ] = 0;
				}
				hits[ lineNumber ] += val( lineData[ line ] );
			}
		}

		var lineNumbers = structKeyArray( hits );
		arraySort( lineNumbers, "numeric" );

		var merged = structNew( "ordered" );
		for ( var lineNumber in lineNumbers ) {
			merged[ lineNumber ] = hits[ lineNumber ];
		}
		return merged;
	}

	/**
	 * The branch data of a row, an empty struct when it has none
	 */
	private struct function branchDataOf( required struct row ){
		return structKeyExists( arguments.row, "branchData" ) && isStruct( arguments.row.branchData ) ? arguments.row.branchData : {};
	}

	/**
	 * The branches of two batches of one file, by line: the decisions of the latest batch, each arm with the sum of its hits, as
	 * for the lines. A line only the earlier batch had is kept.
	 */
	private struct function mergeBranchData( required struct previous, required struct current ){
		var result = duplicate( arguments.current );
		for ( var line in arguments.previous ) {
			var before = arguments.previous[ line ];
			if ( !structKeyExists( result, line ) ) {
				result[ line ] = before;
				continue;
			}
			var entry  = result[ line ];
			// The arrays are assigned back: Adobe passes them to functions by value
			entry.arms = sumHits( before.arms, entry.arms );
			for ( var d = 1; d <= min( arrayLen( before.decisions ), arrayLen( entry.decisions ) ); d++ ) {
				var decision  = entry.decisions[ d ];
				decision.arms = sumHits( before.decisions[ d ].arms, decision.arms );
				// -1 is a provider that cannot tell
				if ( before.decisions[ d ].reached > 0 ) {
					decision.reached = max( decision.reached, 0 ) + before.decisions[ d ].reached;
				}
				decision.spans       = sumHits( before.decisions[ d ].spans ?: [], decision.spans ?: [] );
				entry.decisions[ d ] = decision;
			}
			entry.covered = 0;
			for ( var arm in entry.arms ) {
				if ( arm.hits > 0 ) {
					entry.covered++;
				}
			}
		}
		return result;
	}

	/**
	 * The arms (or spans) of the latest batch, each with the earlier hits added
	 */
	private array function sumHits( required array previous, required array current ){
		var result = duplicate( arguments.current );
		for ( var i = 1; i <= min( arrayLen( arguments.previous ), arrayLen( result ) ); i++ ) {
			result[ i ].hits += arguments.previous[ i ].hits;
		}
		return result;
	}

	/**
	 * Add a row cell by cell. Because Lucee rots. See LDEV-4269.
	 */
	private void function addRow( required query coverage, required struct row ){
		// A provider of its own may not report branches: its cells would be empty strings, which are not branch data
		if ( listFindNoCase( arguments.coverage.columnList, "branchData" ) ) {
			if ( !structKeyExists( arguments.row, "branchData" ) || !isStruct( arguments.row.branchData ) ) {
				arguments.row.branchData = {};
			}
			for ( var countColumn in [ "numBranches", "numCoveredBranches" ] ) {
				if ( !structKeyExists( arguments.row, countColumn ) || !isNumeric( arguments.row[ countColumn ] ) ) {
					arguments.row[ countColumn ] = 0;
				}
			}
		}
		queryAddRow( arguments.coverage, 1 );
		for ( var column in arguments.row ) {
			arguments.coverage[ column ][ arguments.coverage.recordCount ] = arguments.row[ column ];
		}
	}

	/**
	 * Read test coverage report from .json file and return as a struct.
	 *
	 * @return a struct where `key` is the filePath and the value is each row from the coverage data query.
	 */
	private Query function readCoverageFromReportFile(){
		return deserializeJSON( fileRead( getCoverageReportFile() ), false );
	}

	private void function writeJSONReport( required Query coverageQuery ){
		// The last batch is not saved: were its reports to fail, a retry would otherwise add its hits twice
		if ( isLastBatch() ) {
			return;
		}
		// The folder does not exist on a first run. One argument only: Adobe 2023 takes no more.
		if ( len( getReportOptions().outputDir ) && !directoryExists( getReportOptions().outputDir ) ) {
			directoryCreate( getReportOptions().outputDir );
		}
		fileWrite( getCoverageReportFile(), serializeJSON( arguments.coverageQuery, false, false ) );
	}

	/**
	 * Set sane defaults for coverage report options.
	 *
	 * @opts The options to validate and extend/default.
	 */
	private struct function setDefaultOptions( struct opts = {} ){
		if ( !structKeyExists( opts, "outputDir" ) || isNull( opts.outputDir ) ) {
			opts.outputDir = "";
		}
		if ( !structKeyExists( opts, "isBatched" ) || isNull( opts.isBatched ) ) {
			opts.isBatched = false;
		}
		if ( !structKeyExists( opts, "cleanAfter" ) || isNull( opts.cleanAfter ) ) {
			opts.cleanAfter = false;
		}
		return opts;
	}

}
